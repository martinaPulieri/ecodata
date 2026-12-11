category_labels <- function() c(allowed="Exact allowed value",case_variant="Possible case variant",
  whitespace_variant="Possible whitespace variant",case_whitespace_variant="Possible case and whitespace variant",
  unlisted="Unlisted value",blank="Empty value",whitespace_only="Whitespace-only value",not_assessed="Membership not assessed")

category_inventory_record <- function(r,table_label) {
  label<-category_record_label(r)
  data.frame(Table=table_label,Field=r$column$original_header,Original=json_text(r$original_value),
    Count=r$count,Percent=round(100*r$proportion,3),Classification=label,
    `Example source rows`=paste(unlist(r$example_rows),collapse=", "),
    `Membership`=unname(category_labels()[r$classification]),
    `Comparison labels`=paste(vapply(r$diagnostic_candidates,json_text,character(1)),collapse="; "),
    `Comparison counts`=paste(vapply(r$comparison_values,function(v)as.character(v$count),character(1)),collapse="; "),
    `Dictionary candidates`=paste(vapply(r$candidates,json_text,character(1)),collapse="; "),
    Explanation=if(is.null(r$reason))category_reason(r,FALSE) else r$reason,check.names=FALSE)
}

category_inventory_frame <- function(records,table_label) {
  if(!length(records))return(data.frame())
  do.call(rbind,lapply(records,function(r){
    if(is.null(r$column))r$column<-list(original_header="Selected column")
    category_inventory_record(r,table_label)
  }))
}

category_comparison_ui <- function(record) {
  values<-record$comparison_values
  if(!length(values))return(NULL)
  shiny::div(class="issue-comparison",
    shiny::span(class="issue-value-label",if(length(values)==1L)"Comparison value" else "Comparison values"),
    lapply(values,function(v)shiny::tagList(shiny::tags$pre(class="issue-original",v$value),
      shiny::span(class="issue-source",paste(v$count,if(v$count==1L)"occurrence" else "occurrences")))),
    if(identical(record$comparison_basis,"ambiguous_observed"))
      shiny::span(class="issue-source","No unique eligible comparison spelling; review the alternatives."))
}

category_summary_ui <- function(s) {
  ms<-Filter(function(m)identical(m$family,"categories"),s$mappings)
  if(!length(ms))return(shiny::p("No saved categorical assessments. See coverage and execution status."))
  shiny::tagList(shiny::p("Inventories retain exact original strings. Percentages use assessed source rows, including empty and whitespace-only cells. Open All saved records & classifications for inventories and example source rows."),
    lapply(ms,function(m){
      if(is.null(m$summary))return(shiny::p(paste(m$column$original_header,":",m$reason)))
      counts<-m$summary$counts;labels<-category_labels()
      shiny::tags$section(shiny::h4(paste0(m$column$original_header," [column ",m$column$position+1L,"]")),
        shiny::p(paste(m$evaluated_rows,"rows inventoried;",m$summary$distinct_values,"distinct original values.")),
        shiny::p(if(!is.null(m$vocabulary)&&is.null(m$dictionary))paste("Controlled vocabulary: EcoPortal",
          m$vocabulary$acronym,if(!is.null(m$vocabulary$scope))paste("—",ecoportal_scope_label(m$vocabulary$scope)),m$vocabulary$reason) else
          if(is.null(m$dictionary))"No dictionary: membership not assessed; selected consistency diagnostics are reported separately." else
          paste("Dictionary:",m$dictionary$source,"\u2014",length(m$dictionary$values),"exact allowed values.")),
        shiny::tags$table(class="table table-sm",shiny::tags$tbody(lapply(names(counts),function(key)
          shiny::tags$tr(shiny::tags$th(unname(labels[key])),shiny::tags$td(counts[[key]]))))),
        if(!is.null(m$summary$diagnostic_counts))shiny::tagList(shiny::h5("Consistency diagnostics"),
          shiny::p("Counts refer to flagged rows and may overlap. Common spellings appear as comparison values, not separate warnings. Frequency does not confirm correctness; tied spellings remain ambiguous."),
          shiny::tags$table(class="table table-sm",shiny::tags$tbody(lapply(names(m$summary$diagnostic_counts),function(key)
            shiny::tags$tr(shiny::tags$th(unname(category_diagnostic_labels()[key])),shiny::tags$td(m$summary$diagnostic_counts[[key]])))))),
        shiny::p(m$reason),
        if(!is.null(m$dictionary))shiny::tags$details(shiny::tags$summary("Saved dictionary and provenance"),
          shiny::p(paste("SHA-256:",m$dictionary$sha256)),shiny::tags$pre(paste(vapply(m$dictionary$values,json_text,character(1)),collapse="\n"))))
    }))
}
