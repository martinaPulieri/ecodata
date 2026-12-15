# Read-only reporting over immutable versions. A SQLite read transaction fixes
# saved assessment evidence; unit sources are read with the saved configuration.
report_or <- function(value, fallback) if(is.null(value)||!length(value))fallback else value

report_table_name <- function(manifest, table_id) {
  if(is.null(table_id)||!length(table_id)||is.na(table_id))return("Unresolved table")
  resources<-manifest$resources
  for(i in seq_len(nrow(resources)))if(startsWith(table_id,paste0(resources$resource_id[i],":"))) {
    member<-substring(table_id,nchar(resources$resource_id[i])+2L)
    return(paste0(resources$ordinal[i],": ",resources$original_name[i],if(member!="table")paste0(" / ",member)))
  }
  table_id
}

report_ancestry <- function(repo,version_id) {
  result<-list();seen<-character();dataset<-NULL
  repeat {
    if(version_id%in%seen)stop("Dataset version ancestry contains a cycle")
    seen<-c(seen,version_id);input<-get_input(repo,version_id)
    if(is.null(dataset))dataset<-input$version$dataset_id
    if(!identical(dataset,input$version$dataset_id))stop("Dataset ancestry crosses dataset identities")
    result<-c(list(input),result)
    parent<-input$version$parent_version_id
    if(is.null(parent)||is.na(parent)||!nzchar(parent))break
    version_id<-parent
  }
  result
}

# Resource identities necessarily change on derivation. Retain scientific
# settings/field positions while excluding lifecycle and byte-identity fields.
report_method_settings <- function(x,resource_ids=character()) {
  omit<-c("version_id","resource_id","table_id","config_id","parent_config_id",
    "context_hash","source_sha256","resource_sha256","revision","actor_id","created_at")
  if(!is.list(x))return(x)
  if(!is.null(names(x))) {
    x<-x[setdiff(names(x),omit)]
    keys<-names(x)
    for(i in seq_along(resource_ids))keys<-gsub(resource_ids[i],paste0("resource-ordinal-",i),keys,fixed=TRUE)
    names(x)<-keys
  }
  lapply(x,report_method_settings,resource_ids=resource_ids)
}

# Family-level errors can legitimately have no mappings. Preserve those saved
# states, including worker-stage reasons when final scientific output is absent.
report_family_states <- function(repo,run) {
  families<-unique(c(unlist(run$request$families),if(!is.null(run$frozen$calendar_rules))"calendar"))
  result<-data.frame(family=families,status=rep(run$status,length(families)),
    reason=rep("No final mapping-level result",length(families)),stringsAsFactors=FALSE)
  for(i in seq_len(nrow(result))) {
    progress<-run$progress[run$progress$family==result$family[i],,drop=FALSE]
    if(nrow(progress)){result$status[i]<-utils::tail(progress$status,1);result$reason[i]<-utils::tail(progress$message,1)}
  }
  saved<-DBI::dbGetQuery(repo$con,paste("SELECT j.key AS family,json_extract(j.value,'$.status') AS status,",
    "json_extract(j.value,'$.error') AS error,json_extract(j.value,'$.reason') AS reason",
    "FROM validation_results r,json_each(r.payload_json,'$.families') j WHERE r.operation_id=?"),params=list(run$operation_id))
  for(i in seq_len(nrow(saved))) {
    row<-match(saved$family[i],result$family)
    if(is.na(row))next
    if(!is.na(saved$status[i]))result$status[row]<-saved$status[i]
    explanation<-if(!is.na(saved$error[i]))saved$error[i] else saved$reason[i]
    if(!is.na(explanation))result$reason[row]<-explanation
  }
  result
}

report_assessment <- function(repo,manifest,config_id=NULL,operation_id=NULL) {
  runs<-list_validation_runs(repo,manifest$version$version_id)
  if(!is.null(config_id))runs<-runs[runs$config_id==config_id,,drop=FALSE]
  if(!is.null(operation_id)) {
    if(!operation_id%in%runs$operation_id)stop("Report run does not match the selected version/configuration")
  } else if(nrow(runs))operation_id<-runs$operation_id[1]
  empty<-list(operation_id=operation_id,status="not_assessed",assessed=FALSE,
    issues=list(),issue_total=NA_integer_,coverage=data.frame(),counts=data.frame(),family_states=data.frame())
  if(is.null(operation_id))return(empty)
  run<-get_validation_run(repo,operation_id);empty$run<-run;empty$status<-run$status
  empty$family_states<-report_family_states(repo,run)
  if(!run$status%in%c("completed","completed_with_limitations"))return(empty)
  has_result<-DBI::dbGetQuery(repo$con,"SELECT operation_id FROM validation_results WHERE operation_id=?",params=list(operation_id))
  if(!nrow(has_result))return(empty)
  summary<-get_validation_summary(repo,operation_id)
  issues<-list();page<-1L
  repeat {
    batch<-query_results_issues(repo,operation_id,"all_issues",page=page,page_size=200L)
    issues<-c(issues,batch$records)
    if(page*200>=batch$total)break
    page<-page+1L
  }
  counts<-data.frame(family=character(),severity=character(),count=integer())
  if(length(issues)) {
    groups<-data.frame(family=vapply(issues,`[[`,character(1),"family"),severity=vapply(issues,`[[`,character(1),"severity"))
    counts<-stats::aggregate(rep(1L,nrow(groups)),groups,sum);names(counts)[3]<-"count"
  }
  coverage<-DBI::dbGetQuery(repo$con,paste("SELECT family,mapping_index,mapping_id,table_id,status,",
    "population_count AS population,evaluated_count AS evaluated,detail_json FROM validation_mappings",
    "WHERE operation_id=? ORDER BY family,mapping_index"),params=list(operation_id))
  if(nrow(coverage)) {
    coverage$table<-vapply(coverage$table_id,function(id)report_table_name(manifest,id),character(1))
    detail<-lapply(coverage$detail_json,decode_json)
    coverage$reason<-vapply(detail,function(x)report_or(x$reason,"See saved check evidence"),character(1))
    coverage$applicability<-vapply(detail,function(x)report_or(x$applicability,
      if(identical(x$status,"not_applicable"))"not_applicable" else "See check state"),character(1))
    coverage$unassessed<-ifelse(is.na(coverage$population),NA_real_,pmax(0,coverage$population-coverage$evaluated))
  }
  list(operation_id=operation_id,status=run$status,assessed=TRUE,run=run,
    issues=issues,issue_total=length(issues),counts=counts,coverage=coverage,
    summary=summary,manifest=manifest,family_states=empty$family_states)
}

#' Build a validation and cleaning report from saved evidence
#'
#' Only ancestors of version_id are included. Pending/failed assessments are not
#' replaced by earlier successful results. Unit associations read integrity-checked
#' sources using saved settings; no decisions or operations are submitted. RF35.
#' @param repo Open repository.
#' @param version_id Selected immutable dataset version.
#' @param config_id Exact selected configuration; defaults to its latest revision.
#' @param validation_id Optional exact run for that version/configuration.
#' @param generated_at UTC report cutoff label.
#' @return Structured report model, including complete saved issue/change evidence.
build_cleaning_report <- function(repo,version_id,config_id=NULL,validation_id=NULL,generated_at=utc_now()) {
  DBI::dbWithTransaction(repo$con,{
    ancestry<-report_ancestry(repo,version_id);selected<-utils::tail(ancestry,1)[[1]]
    if(is.null(config_id))config_id<-utils::tail(list_configurations(repo,version_id)$config_id,1)
    if(!length(config_id))stop("Save a configuration before downloading a report")
    config<-get_configuration(repo,config_id)
    if(!identical(config$version_id,version_id))stop("Report configuration does not match selected version")
    rounds<-list();changes<-list()
    for(input in ancestry) {
      audit<-input$metadata$cleaning
      # Some historical derived metadata inherited a parent's audit. Only an
      # application whose recorded source is this immediate parent is a round.
      if(is.null(audit)||!identical(audit$source_version_id,input$version$parent_version_id))next
      source<-get_input(repo,audit$source_version_id)
      round<-audit;round$version_id<-input$version$version_id
      round$source_version_number<-cleaning_version_number(repo,audit$source_version_id)
      round$version_number<-cleaning_version_number(repo,round$version_id)
      round$table<-if(identical(audit$kind,"guided"))paste(vapply(unlist(audit$source_table_ids),function(id)report_table_name(source,id),character(1)),collapse="; ") else report_table_name(source,audit$source_table_id)
      round$kind<-report_or(audit$kind,"whitespace")
      if(length(audit$changes)!=audit$change_count)stop("Cleaning audit change count is inconsistent")
      rounds[[length(rounds)+1L]]<-round
      for(change in audit$changes) {
        change$round<-audit$round;change$version_id<-round$version_id
        change$table<-if(!is.null(change$table_id))report_table_name(source,change$table_id) else round$table
        change$actor_id<-audit$actor_id;change$applied_at<-audit$applied_at
        change$rule_version<-report_or(change$rule_version,audit$rule_version);change$kind<-report_or(change$kind,round$kind)
        changes[[length(changes)+1L]]<-change
      }
    }
    current<-report_assessment(repo,selected,config_id,validation_id)
    baseline<-if(length(rounds)) {
      first<-rounds[[1]]
      report_assessment(repo,get_input(repo,first$source_version_id),first$source_config_id,first$source_validation_id)
    } else current
    comparable<-FALSE
    if(isTRUE(baseline$assessed)&&isTRUE(current$assessed)) {
      settings<-function(a)list(families=sort(unlist(a$run$request$families)),
        configuration=report_method_settings(a$run$frozen$configuration,
          vapply(a$run$frozen$resources,function(r)r$resource_id,character(1))),
        rules=a$run$frozen[grepl("rules$|catalogue$|geographic_reference$",names(a$run$frozen))])
      comparable<-identical(settings(baseline),settings(current))
      # Configuration IDs/hashes and resource IDs are intentionally excluded;
      # populations still need to agree per family/table/mapping.
      scope<-function(a) {
        c<-a$coverage
        if(!nrow(c))return(data.frame())
        c[,c("family","mapping_index","table","population","evaluated"),drop=FALSE]
      }
      comparable<-comparable&&identical(scope(baseline),scope(current))
    }
    row_keys<-vapply(changes,function(x)paste(x$table,x$row_number,sep="\r"),character(1))
    list(template_version="cleaning-report-2.0",generated_at=generated_at,
      title=report_or(selected$metadata$title,selected$resources$original_name[1]),
      version_id=version_id,version_number=cleaning_version_number(repo,version_id),
      config=config,selected=selected,ancestry=ancestry,rounds=rounds,changes=changes,
      changed_cells=length(changes),changed_rows=length(unique(row_keys)),
      baseline=baseline,current=current,comparable=comparable,
      unit_associations=report_unit_associations(repo,selected,config),
      comparison_note=if(comparable)"Same saved scientific settings and evaluated populations. Count differences are descriptive, not proof that each changed cell resolved an issue." else
        "Direct improvement is not established: an assessment is unavailable, or saved settings/check scope/evaluated populations differ. Counts, when present, are reported separately.")
  })
}
