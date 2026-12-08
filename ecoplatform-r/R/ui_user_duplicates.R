user_duplicate_summary_ui <- function(summary) {
  mappings<-Filter(function(m)!is.null(m$comparison)&&m$family=="duplicates",summary$mappings)
  shiny::div(shiny::h3("User-defined duplicate comparisons"),
    shiny::p(paste("Unique rows matching at least one comparison:",summary$user_duplicate_unique_rows)),
    shiny::p("Comparisons run independently within each table. Every selected value must match literally. Entire row includes IDs. Matching selected values do not establish that whole records are duplicates. No records are changed or removed."),
    shiny::tags$table(class="table table-sm",shiny::tags$thead(shiny::tags$tr(lapply(
      c("Comparison","Columns","Rows assessed","Matching groups","Affected rows","Missing comparison data","Omitted groups"),shiny::tags$th))),
      shiny::tags$tbody(lapply(mappings,function(m)shiny::tags$tr(lapply(list(m$comparison$name,length(m$comparison$columns),m$evaluated_rows,
        m$summary$repeated_groups,m$summary$affected_rows,if(is.null(m$summary$missing_rows))0 else m$summary$missing_rows,m$summary$omitted_groups),shiny::tags$td))))))
}
