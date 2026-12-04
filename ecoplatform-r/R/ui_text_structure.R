# Display only: escaped previews never replace the exact values stored in results.
structure_original_display <- function(value) {
  points<-utf8ToInt(enc2utf8(value))
  if(length(points)<=256L)return(json_text(value))
  paste(json_text(intToUtf8(utils::head(points,256L))),"[display truncated; full original retained in saved record]")
}

structure_location_label <- function(record) {
  if(identical(record$target$kind,"column"))return(paste("Column",record$target$column_position+1L))
  paste(if(record$target$kind=="header")"Header" else paste("Row",record$target$row_number),
    paste0("column ",record$target$column_position+1L),sep="; ")
}

structure_column_summary_ui <- function(summary,run) {
  if(is.null(run$frozen$structure_rules$snapshot$rules[["STR-08"]]))return(
    shiny::p("Column type consistency was not assessed by this saved policy."))
  counts<-summary$structure_counts
  profiles<-list()
  for(m in summary$mappings)if(identical(m$family,"structure"))for(p in m$column_profiles) {
    if(length(profiles)>=100L)break
    profiles[[length(profiles)+1L]]<-list(table=m$table_id,profile=p)
  }
  shiny::div(shiny::h4("Column type consistency"),
    shiny::p(paste(counts$evaluated_columns,"columns assessed:",counts$numeric_columns,"numeric,",
      counts$text_columns,"text,",counts$mixed_columns,"mixed,",counts$undetermined_columns,"undetermined.")),
    shiny::p("Observed representations, not declared types. Blank values are excluded; literal NA, units and censored expressions remain text. Numeric-looking identifiers retain leading zeros. Proportions use nonblank values; no group is assumed invalid."),
    shiny::tags$details(shiny::tags$summary("Column profiles and representative source values"),
      shiny::p("Up to 100 column profiles are displayed; all assessed profiles are retained in the saved result. Examples show up to three original values per group."),
      shiny::tags$table(class="table table-sm",shiny::tags$thead(shiny::tags$tr(lapply(
        c("Table","Column","Observed type","Numeric","Text","Blank","Unresolved","Numeric / text proportions","Coverage","Examples"),shiny::tags$th))),
        shiny::tags$tbody(lapply(profiles,function(item){p<-item$profile
          shiny::tags$tr(lapply(list(validation_geography_table_label(run,item$table),
            paste0("[",p$column$position+1L,"] ",structure_visible_text(p$column$original_header,64L)),
            p$classification,p$counts$numeric,p$counts$text,p$counts$blank,p$counts$unresolved,
            if(is.null(p$proportions$numeric))"Undetermined" else sprintf("%.1f%% / %.1f%%",100*p$proportions$numeric,100*p$proportions$text),
            p$coverage,structure_examples_display(p)),shiny::tags$td))}))))
  )
}

structure_summary_ui <- function(summary,run) {
  counts<-summary$structure_counts
  labels<-c(evaluated_headers="Headers assessed",evaluated_cells="Cells assessed",
    affected_headers="Affected headers",affected_cells="Affected cells",detected_findings="Findings detected",
    saved_findings="Finding details saved",omitted_findings="Finding details omitted")
  rules<-run$frozen$structure_rules$snapshot$rules
  shiny::div(shiny::h3("Text structure"),
    shiny::p("Affected header/cell counts refer to character checks. Mixed-column warnings are counted separately. One value may have several character findings. Read coverage for skipped or limited inputs; original text is unchanged."),
    structure_column_summary_ui(summary,run),
    shiny::tags$table(class="table table-sm",shiny::tags$tbody(lapply(names(labels),function(key)
      shiny::tags$tr(shiny::tags$th(labels[[key]]),shiny::tags$td(counts[[key]]))))),
    if(counts$omitted_findings>0L)shiny::div(class="alert alert-info",
      paste(counts$omitted_findings,"finding details were omitted by the output budget. Counts above include all detected findings in the assessed population.")),
    shiny::tags$details(shiny::tags$summary("Counts by structural rule"),
      shiny::tags$table(class="table table-sm",shiny::tags$tbody(lapply(names(counts$rule_counts),function(id)
        shiny::tags$tr(shiny::tags$th(paste(id,rules[[id]]$name)),shiny::tags$td(counts$rule_counts[[id]])))))))
}
