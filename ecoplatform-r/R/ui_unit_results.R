unit_results_summary_ui <- function(s){
  counts<-s$unit_counts
  if(is.null(counts))counts<-empty_unit_counts()
  mappings<-Filter(function(m)identical(m$family,"units"),s$mappings)
  progress<-s$run$progress
  states<-progress$status[progress$family=="units"]
  state<-if(length(states))utils::tail(states,1L) else "not_started"
  incomplete<-!state%in%c("completed","not_applicable")||any(vapply(mappings,function(m)!identical(m$status,"completed"),logical(1)))
  evaluated<-sum(vapply(mappings,function(m)if(is.null(m$evaluated_rows))0 else m$evaluated_rows,numeric(1)))
  exceptions<-sum(unlist(counts[c("not_found","ambiguous","deprecated","missing","not_assessed")]))
  catalogue<-s$run$frozen$unit_catalogue
  shiny::tagList(shiny::p(paste("Automatic comparison with QUDT",catalogue$version,"using this run's saved unit-source associations. Original data is unchanged.")),
    validation_counts_table("Unit assessment (measurement-row associations)",counts),
    shiny::p(if(!state%in%c("completed","completed_with_limitations","not_applicable"))paste("QUDT assessment is",state,"- no completed assessment is available. See execution status and Check coverage.") else
      if(incomplete)"Assessment is incomplete. See findings and Check coverage for missing, stale, unreadable or limited unit sources." else
      if(!evaluated)"No applicable unit expressions were assessed. See Check coverage for the saved association scopes." else
      if(!exceptions)"No QUDT mismatches found in the assessed unit expressions." else
      "Recorded unit expressions requiring attention are shown below. Repeated occurrences are grouped; counts in the summary are affected measurement-row associations."),
    shiny::p(class="field-help","QUDT-listed does not certify scientific suitability. Custom declarations annotate a result and do not hide an unmatched expression. Suggestions never change the dataset."),
    if(!is.null(catalogue))shiny::tags$details(shiny::tags$summary("Saved QUDT provenance"),
      shiny::p(catalogue$attribution),shiny::p(paste("Catalogue SHA-256:",catalogue$catalogue_sha256)),
      shiny::a(href=catalogue$source_url,target="_blank",rel="noopener noreferrer","QUDT release")," | ",
      shiny::a(href=catalogue$license_url,target="_blank",rel="noopener noreferrer","CC BY 4.0")))
}

unit_finding_record <- function(r,table_label){
  examples<-vapply(r$examples,function(e)paste("row",e$row_number,":",paste(unlist(e$measurement_values),collapse=" | ")),character(1))
  data.frame(Table=table_label,Measurement=r$measurement,Rule=r$rule_id,Severity=r$severity,
    Classification=r$classification,Original=if(nzchar(r$expression))r$expression else "(no available unit expression)",
    Source=r$source_kind,`Affected rows`=if(is.null(r$affected_rows))"Unknown" else r$affected_rows,Rows=paste(unlist(r$row_numbers),collapse=", "),
    `Row evidence`=if(is.null(r$evidence_coverage))"All affected rows" else r$evidence_coverage,
    `Possible QUDT entries`=paste(unlist(r$candidates),collapse="; "),
    `Custom declaration`=if(is.null(r$custom_declaration))"" else r$custom_declaration,
    `Original measurement examples`=paste(examples,collapse="; "),Explanation=r$reason,check.names=FALSE)
}
