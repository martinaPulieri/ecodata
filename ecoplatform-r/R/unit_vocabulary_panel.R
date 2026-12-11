unit_vocabulary_label <- function(status)switch(status,listed="QUDT-listed",ambiguous="Ambiguous",
  not_found="Not found in QUDT",custom="Custom - user declared",missing="Unit missing / unresolved",
  not_checked="Not checked",unresolved="Left unresolved",declared_dimensionless="Explicitly dimensionless",status)

unit_vocabulary_summary_ui <- function(ns,p,review,selected="1",discrepancies=list(count=0L)){
  expressions<-review$expressions
  shiny::div(class="unit-vocabulary-panel",
    shiny::h4("QUDT vocabulary check"),
    shiny::p(class="field-help",paste("QUDT",review$catalogue$version,"\u00b7",review$coverage$rows,
      "applicable data rows checked \u00b7 original dataset unchanged")),
    if(discrepancies$count>0L)shiny::p(role="status",paste(length(discrepancies$rows),
      "data row(s) have source discrepancies across declarations. Data rows:",
      paste(utils::head(discrepancies$rows,20L),collapse=", "),
      if(length(discrepancies$rows)>20L)"(first 20 shown)" else "",
      ". Vocabulary recognition does not resolve these discrepancies.")),
    if(!length(expressions))shiny::p("No applicable rows in this declaration's scope.") else shiny::tagList(
      shiny::tags$div(class="unit-vocabulary-table",shiny::tags$table(class="table table-sm",
        shiny::tags$thead(shiny::tags$tr(lapply(c("Recorded expression","Data rows","Classification"),shiny::tags$th))),
        shiny::tags$tbody(lapply(expressions,function(r)shiny::tags$tr(
          shiny::tags$td(if(nzchar(r$expression))r$expression else "(no expression)"),shiny::tags$td(r$rows),
          shiny::tags$td(unit_vocabulary_label(r$classification))))))),
      shiny::selectInput(ns(paste0(p,"vocabulary_expression")),"Unit expression to review",
        stats::setNames(as.character(seq_along(expressions)),vapply(expressions,function(r)paste(
          if(nzchar(r$expression))r$expression else "(no expression)","\u00b7",r$rows,"rows"),character(1))),selected=selected),
      shiny::uiOutput(ns("vocabulary_details"))),
    shiny::p(class="field-help","QUDT recognition describes vocabulary coverage. It does not certify that a unit is appropriate for this measurement. Different recognised units are not automatically mistakes."),
    shiny::tags$details(shiny::tags$summary("Vocabulary source"),shiny::p(review$catalogue$attribution),
      shiny::a(href=review$catalogue$source_url,target="_blank",rel="noopener noreferrer","QUDT release")," \u00b7 ",
      shiny::a(href=review$catalogue$license_url,target="_blank",rel="noopener noreferrer","CC BY 4.0")))
}

unit_vocabulary_term_ui <- function(uri,catalogue){
  row<-qudt_unit_rows(uri,catalogue)
  if(!nrow(row))return(NULL)
  shiny::p(shiny::a(href=sub("^http:","https:",uri),target="_blank",rel="noopener noreferrer",row$label[[1]]),
    if(nzchar(row$symbol[[1]]))paste0(" (",row$symbol[[1]],")") else "",
    if(isTRUE(row$deprecated[[1]]))" - deprecated QUDT entry" else "",
    if(nzchar(row$replacement[[1]]))paste("; replacement:",row$replacement[[1]]) else "")
}
