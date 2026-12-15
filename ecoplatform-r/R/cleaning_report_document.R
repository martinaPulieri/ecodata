# Every interpolated field is text, never executable Quarto/HTML/Markdown. JSON
# appendices preserve values losslessly while making hidden characters visible.
report_safe_json <- function(value, pretty=TRUE) {
  text<-as.character(jsonlite::toJSON(value,auto_unbox=TRUE,null="null",na="null",pretty=pretty,digits=NA))
  chars<-strsplit(enc2utf8(text),"",fixed=TRUE)[[1]]
  paste0(vapply(chars,function(ch) {
    code<-utf8ToInt(ch)
    if(ch%in%c("<",">","&","`","~")||code%in%c(8232L,8233L)||grepl("(*UTF)\\p{Cf}",ch,perl=TRUE)) {
      if(code<=65535L)sprintf("\\u%04x",code) else {
        code<-code-65536L;sprintf("\\u%04x\\u%04x",55296L+code%/%1024L,56320L+code%%1024L)
      }
    } else ch
  },character(1)),collapse="")
}

report_text <- function(value) {
  if(is.null(value)||!length(value))return("Unknown")
  value<-paste(value,collapse=", ");if(is.na(value))return("Unknown")
  chars<-strsplit(enc2utf8(value),"",fixed=TRUE)[[1]]
  paste0(vapply(chars,function(ch) {
    if(ch=="<")return("&lt;")
    if(ch==">")return("&gt;")
    if(ch=="&")return("&amp;")
    code<-utf8ToInt(ch)
    if(code<32L||(code>=127L&&code<=159L)||code%in%c(8232L,8233L)||grepl("(*UTF)\\p{Cf}",ch,perl=TRUE))return(sprintf("\\\\u%04x",code))
    if(ch%in%c("\\","`","*","_","{","}","[","]","!","#","|","~","^","$"))paste0("\\",ch) else ch
  },character(1)),collapse="")
}

report_markdown_table <- function(headers,rows) {
  if(!length(rows))return("No saved records for this section.")
  line<-function(values)paste0("| ",paste(vapply(values,report_text,character(1)),collapse=" | ")," |")
  paste(c(line(headers),line(rep("---",length(headers))),vapply(rows,line,character(1))),collapse="\n")
}

report_issue_counts <- function(a,severities) {
  if(!isTRUE(a$assessed))return("Not assessed")
  sum(a$counts$count[a$counts$severity%in%severities])
}

report_provenance <- function(model) {
  slim<-function(input)list(version_id=input$version$version_id,parent_version_id=input$version$parent_version_id,
    resources=input$resources[,c("ordinal","resource_id","original_name","sha256","size_bytes"),drop=FALSE])
  run_identity<-function(a) {
    if(is.null(a$run))return(NULL)
    r<-a$run;f<-r$frozen
    rules<-f[grepl("rules$|catalogue$",names(f))]
    rules<-lapply(rules,function(x)list(version=report_or(x$version,report_or(x$catalogue_version,x$catalogue_id)),
      sha256=hash_text(json_text(x))))
    list(operation_id=r$operation_id,status=r$status,request=r$request,
      frozen_hash=r$frozen_hash,config_id=f$config_id,config_hash=f$config_hash,code_hash=f$code_hash,
      rule_catalogues=rules,geographic_reference=f$geographic_reference,
      family_states=a$family_states,final_event=utils::tail(r$events,1))
  }
  list(template_version=model$template_version,generated_at=model$generated_at,
    selected_version_id=model$version_id,selected_configuration=model$config[c("config_id","revision","context_hash","created_at","actor_id")],
    ancestry=lapply(model$ancestry,slim),
    baseline=run_identity(model$baseline),current=run_identity(model$current))
}

#' Compose findings, associations, cleaning and full evidence appendices
#' @param model Snapshot returned by build_cleaning_report().
#' @return Data-only markdown, shared by HTML, Word and PDF. No code is evaluated.
cleaning_report_document <- function(model) {
  out<-list();add<-function(...)out[[length(out)+1L]]<<-paste(...,collapse="\n")
  table<-function(headers,rows)add(report_markdown_table(headers,rows))
  # Plain fenced text avoids an unbreakable syntax-highlight span around a large
  # JSON record, which Chromium otherwise moves across blank printed pages.
  json<-function(value)add(paste0("~~~~\n",report_safe_json(value,pretty=FALSE),"\n~~~~"))
  current<-model$current;baseline<-model$baseline
  add("# Validation & cleaning report")
  add(paste0("**",report_text(model$title),"**"))
  add(paste0("Selected dataset version ",model$version_number,". Generated ",report_text(model$generated_at)," (UTC)."))
  add(paste0("**Assessment state: ",report_text(validation_status_label(current$status)),".**"))
  if(!isTRUE(current$assessed))add("Revalidation has not completed with saved results for this version/configuration. Current findings, resolutions and coverage are not assessed; historical results are not substituted.") else
    add("Execution completion is not a scientific pass. Review remaining issues and unevaluated populations before further use. This report does not establish readiness for integration.")
  add("## Assessment before and after cleaning")
  add(paste0("Applied corrections: **",model$changed_cells," cells** across **",model$changed_rows," distinct rows**, in **",length(model$rounds)," cleaning rounds**."))
  table(c("Measure","Baseline","Selected version"),list(
    c("Errors and critical issues",report_issue_counts(baseline,c("critical","error")),report_issue_counts(current,c("critical","error"))),
    c("Warnings",report_issue_counts(baseline,"warning"),report_issue_counts(current,"warning")),
    c("Information / unassessed classifications",report_issue_counts(baseline,"information"),report_issue_counts(current,"information")),
    c("All saved issues",if(isTRUE(baseline$assessed))baseline$issue_total else "Not assessed",if(isTRUE(current$assessed))current$issue_total else "Not assessed")))
  add("Issue totals use the same combined evidence as Results: saved findings plus adverse date/calendar classifications, suppressing the equivalent lexical classification where calendar evidence supersedes it. Counts are not unique affected rows. A changed cell is not automatically a resolved issue.")
  families<-sort(unique(c(baseline$counts$family,current$counts$family)))
  count<-function(a,f)if(!isTRUE(a$assessed))"Not assessed" else sum(a$counts$count[a$counts$family==f])
  if(length(families))table(c("Check family","Baseline issues","Selected-version issues"),lapply(families,function(f)c(validation_family_label(f),count(baseline,f),count(current,f))))
  add(report_text(model$comparison_note))
  if(!length(model$rounds))add("No cleaning application is recorded on this version's ancestry. Baseline and current refer to the same selected assessment.")
  add("## 1. Errors and other findings")
  add("Every saved finding is listed with its source location and evidence. Baseline findings absent from the selected results are retained. Absence is not proof of resolution; review the saved coverage and comparison limitations. Row numbers are logical data rows, excluding the header, rather than physical file lines.")
  table(c("Finding","Source / affected rows / field","Original evidence (JSON)","Explanation","Current state"),report_findings(model))
  if(!isTRUE(current$assessed))add("Current findings are not assessed. Baseline evidence is historical and is not substituted for current results.")
  add("## 2. Measurement-to-unit associations")
  add("Associations use the selected saved configuration and integrity-checked source files. Each expression retains its own row scope; blanks are never filled down. Association state is separate from QUDT recognition and scientific suitability. No units are converted or harmonised.")
  table(c("Source / measurement field","Original unit (JSON)","Association source","Applicable data rows","Association state"),
    lapply(model$unit_associations,function(u)c(paste(u$table,u$field,sep=" / "),report_safe_json(u$expression,FALSE),u$source,
      if(is.null(u$rows))"Unavailable; see saved scope in Appendix E" else paste0(report_rows(u$rows)," (",length(u$rows)," rows)"),u$state)))
  if(!length(model$unit_associations))add("No measurement-to-unit associations are saved in the selected configuration.")
  add("## 3. Cleaning performed")
  table(c("Round / action","Source to output","Changed cells","Operator / applied UTC"),lapply(model$rounds,function(r)c(
    paste(r$round,switch(r$kind,dates="Dates and timestamps",controls="Invisible/control characters","Boundary whitespace"),sep=" / "),
    paste(r$source_version_number,"to",r$version_number),r$change_count,paste(r$actor_id,r$applied_at,sep=" / "))))
  add("Only saved, applied corrections are listed. Previews and unselected proposals are not treated as actions. Original files and historical assessments are preserved. Each derived round retains its own audit and rule version.")
  add("### Applied changes")
  add("Every applied correction is shown below. Appendix A retains the full audit, including locators, operator, application time and rule version. Source rows refer to each round's input version.")
  table(c("Round / cleaning type","Source / affected row / field","Original value (JSON)","Saved replacement (JSON)"),lapply(model$changes,function(x)c(
    paste(x$round,report_cleaning_label(x$kind),sep=" / "),
    paste(x$table,paste("row",x$row_number),paste0(x$original_header," [column ",x$column_position+1L,"]"),sep=" / "),
    report_safe_json(x$original_value,FALSE),report_safe_json(x$cleaned_value,FALSE))))
  add("### Affected rows by source table")
  sources<-unique(vapply(model$changes,`[[`,character(1),"table"))
  table(c("Source table","Affected data rows","Changed cells","Distinct affected rows"),lapply(sources,function(source){
    changes<-Filter(function(x)identical(x$table,source),model$changes)
    rows<-vapply(changes,function(x)as.numeric(x$row_number),numeric(1))
    c(source,report_rows(rows),length(changes),length(unique(rows)))
  }))
  add("JSON escaping makes spaces, control characters, line breaks and missing values distinguishable without changing the saved evidence. Representation changes do not imply corrected scientific meaning.")
  add("## Coverage and limitations")
  coverage_table<-function(a,label) {
    add(paste0("### ",label))
    if(nrow(a$family_states))table(c("Requested check","Execution state","Saved explanation"),
      lapply(seq_len(nrow(a$family_states)),function(i)c(validation_family_label(a$family_states$family[i]),
        a$family_states$status[i],a$family_states$reason[i])))
    if(!isTRUE(a$assessed)){add("Not assessed: no final saved assessment for this version/configuration.");return(invisible(NULL))}
    c<-a$coverage
    table(c("Check / mapping","Source table","State","Population / evaluated / unassessed","Explanation"),lapply(seq_len(nrow(c)),function(i)c(
      paste(validation_family_label(c$family[i]),report_or(c$mapping_id[i],c$mapping_index[i]),sep=" / "),c$table[i],c$status[i],
      paste(ifelse(is.na(c$population[i]),"Unknown",c$population[i]),c$evaluated[i],ifelse(is.na(c$unassessed[i]),"Unknown",c$unassessed[i]),sep=" / "),c$reason[i])))
    add("Population units depend on the mapping: rows, mapped values, relationships or comparison candidates. Populations across checks overlap and must not be added. Evaluated does not mean valid. Unknown populations remain unknown; saved quotas and technical limitations are retained in the evidence appendix.")
    families<-unique(c$family)
    all<-c("structure","dates","calendar","linkage","geography","units","categories","taxonomy","duplicates","scientific_duplicates")
    absent<-setdiff(all,families)
    if(length(absent))add(paste0("No saved mapping-level assessment for: ",paste(vapply(absent,validation_family_label,character(1)),collapse=", "),". No pass is implied; request/progress context is preserved in Appendix D."))
  }
  coverage_table(current,"Selected version")
  if(length(model$rounds))coverage_table(baseline,"Baseline")
  add("## 4. Remaining issues and follow-up")
  if(!isTRUE(current$assessed))add("Complete validation for the exact saved cleaned version/configuration before assessing remaining issues. The saved version and cleaning audit remain available if validation is queued, interrupted, cancelled or failed.") else {
    if(!length(current$issues))add("No saved issues were returned for this assessment. Consult coverage: zero issues do not establish that all data were checked.")
    add("The Errors and other findings table identifies all current issues and affected rows. Appendix B retains their complete saved records.")
    add("Review source values for errors; resolve uncertain date order using documented context; inspect duplicate candidates before acting; and supply missing prerequisites before a new validation. These are review suggestions, not automatically applied corrections.")
  }
  add("## 5. Methods and provenance")
  table(c("Item","Saved identity"),list(c("Selected version",model$version_id),c("Selected configuration",model$config$config_id),
    c("Configuration revision",model$config$revision),c("Configuration hash",model$config$context_hash),
    c("Baseline run",report_or(baseline$operation_id,"No saved assessment")),c("Current run",report_or(current$operation_id,"No saved assessment")),
    c("Report template",model$template_version),c("Evidence cutoff UTC",model$generated_at)))
  add("Source/output hashes, configuration and catalogue identities/hashes, rule versions, reference context and each round's application evidence are retained below. Exact configuration snapshots remain bound to the named saved runs in application history. Unit-source expressions are read using the selected saved configuration and integrity checks; unavailable or limited source evidence is marked explicitly. No new scientific checks, reference requests or transformations are performed to produce this report. Review decisions are not inferred from cleaning actions.")
  add("## Appendix A. Complete applied-change audit")
  if(!length(model$changes))add("No applied changes recorded.")
  for(r in model$rounds) {
    add(paste0("### Cleaning round ",r$round));json(r)
  }
  add("## Appendix B. Complete saved issues for the selected assessment")
  if(!isTRUE(current$assessed))add("Not assessed. No final scientific result is represented as current.") else {
    if(!length(current$issues))add("No saved issues.")
    for(i in seq_along(current$issues)){add(paste0("### Issue ",i));json(current$issues[[i]])}
  }
  add("## Appendix C. Saved mapping-level coverage")
  # A mapping's context repeats frozen rule catalogues and can dwarf the actual
  # assessment. Report every mapping/summary, with catalogue identities/hashes in
  # Appendix D, rather than duplicating executable policy dictionaries here.
  coverage_evidence<-function(a)if(!isTRUE(a$assessed))NULL else
    lapply(a$summary$mappings,function(m)m[setdiff(names(m),"context")])
  for(label in c("baseline","current")) {
    add(paste0("### ",if(label=="baseline")"Baseline" else "Selected version"))
    evidence<-coverage_evidence(model[[label]])
    if(!length(evidence))add("No saved mapping-level coverage.")
    for(mapping in evidence)json(mapping)
  }
  add("## Appendix D. Reproducibility manifest")
  json(report_provenance(model))
  add("## Appendix E. Complete unit-association evidence")
  if(!length(model$unit_associations))add("No saved associations.")
  for(u in model$unit_associations)json(u)
  paste(unlist(out,use.names=FALSE),collapse="\n\n")
}
