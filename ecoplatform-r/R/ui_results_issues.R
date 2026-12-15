# Three-column presentation. Every row retains its full immutable saved record.
results_issue_text <- function(values) {
  if(is.null(values))return("")
  if(is.atomic(values))return(paste(as.character(values),collapse="; "))
  paste(vapply(seq_along(values),function(i) {
    label<-if(is.null(names(values))||!nzchar(names(values)[i]))"" else paste0(names(values)[i]," = ")
    value<-values[[i]]
    paste0(label,if(is.character(value)&&length(value)==1L)value else json_text(value))
  },character(1)),collapse="\n")
}

results_issue_name <- function(entry, run, summary) {
  r<-entry$record;status<-r$status;id<-r$rule_id
  if(identical(id,"CAT-03"))return("Controlled vocabulary not assessed")
  if(entry$family=="categories")return(category_record_label(r))
  if(entry$family=="taxonomy"){
    label<-run$frozen$taxonomy_rules$snapshot$rules[[id]]$name
    return(if(is.null(label))r$reason else label)
  }
  if(entry$family=="calendar") {
    labels<-run$frozen$calendar_rules$snapshot$classifications
    return(if(!is.null(labels[[status]]))labels[[status]] else geographic_display(status))
  }
  if(entry$family=="dates"&&entry$kind=="classification")return(switch(status,
    unrecognised="Unrecognised date format",ambiguous="Ambiguous date format",missing="Missing date",
    incomplete="Incomplete date",not_evaluated="Date not evaluated",geographic_display(status)))
  if(entry$family=="units")return(switch(r$classification,not_found="Unit not found in QUDT",
    ambiguous="Ambiguous QUDT unit",deprecated="Deprecated QUDT unit",missing="Missing unit",
    not_assessed="Unit not assessed","Unit assessment issue"))
  if(entry$family%in%c("duplicates","scientific_duplicates"))return(duplicate_outcome_label(r))
  if(entry$family=="structure") {
    label<-run$frozen$structure_rules$snapshot$rules[[id]]$name
    if(!is.null(label))return(label)
  }
  labels<-c("GEO-02"="Incomplete coordinate pair","GEO-03"="Invalid coordinate value",
    "GEO-04"="Coordinate outside valid range","LNK-02"="Missing core identifier",
    "LNK-03"="Repeated core identifier","LNK-04"="Missing table reference",
    "LNK-05"="Unresolved table reference","LNK-06"="Ambiguous table reference")
  if(!is.null(id)&&id%in%names(labels))return(unname(labels[[id]]))
  if(!is.null(id)&&!is.null(summary$geography_rule_names[[id]]))return(summary$geography_rule_names[[id]])
  if(!is.null(r$reason)&&nzchar(r$reason))return(r$reason)
  if(is.null(id))"Saved assessment issue" else paste("Validation finding",id)
}

results_issue_table <- function(records, run, summary) {
  categorical<-length(records)>0L&&all(vapply(records,function(e)identical(e$family,"categories"),logical(1)))
  taxonomy<-length(records)>0L&&all(vapply(records,function(e)identical(e$family,"taxonomy"),logical(1)))
  headers<-if(taxonomy)c("Finding","Original name","Explanation & evidence") else if(categorical)c("Finding","Flagged value and comparison","Explanation") else
    c("Error name","Value with error","Explanation")
  shiny::div(class="results-issue-scroll",shiny::tags$table(class=if(categorical)"results-issue-table results-category-table" else "results-issue-table",
    shiny::tags$caption(class="visually-hidden","Errors, warnings and assessment issues for the selected checks"),
    shiny::tags$colgroup(shiny::tags$col(class="issue-name-column"),shiny::tags$col(class="issue-value-column"),shiny::tags$col(class="issue-explanation-column")),
    shiny::tags$thead(shiny::tags$tr(lapply(headers,function(label)shiny::tags$th(scope="col",label)))),
    shiny::tags$tbody(if(!length(records))shiny::tags$tr(shiny::tags$td(colspan=3,
      "No saved issues for this view. See coverage for incomplete or unevaluated populations.")) else lapply(records,function(entry) {
      r<-entry$record;family<-entry$family
      mapping<-r[["mapping"]]
      if(!is.list(mapping))mapping<-list()
      column<-r[["column"]]
      if(!is.list(column))column<-list()
      assessment<-r[["assessment"]]
      if(!is.list(assessment))assessment<-list()
      table_id<-r[["table_id"]]
      if(is.null(table_id))table_id<-entry$table_id
      if(is.null(table_id)&&!is.null(mapping$table))table_id<-mapping$table$table_id
      table_label<-if(is.null(table_id))"" else validation_geography_table_label(run,table_id)
      location<-if(!is.null(r$row_number))paste("Row",r$row_number) else if(!is.null(r$row_numbers))paste("Rows",paste(unlist(r$row_numbers),collapse=", ")) else
        if(family=="structure"&&length(column))structure_location_label(r) else
        if(family%in%c("duplicates","scientific_duplicates"))paste("Rows",duplicate_rows_display(r)) else
        if(length(r$row_locators))paste("Rows",paste(sub(".*:row:","",unlist(r$row_locators)),collapse=", ")) else ""
      original<-results_issue_text(r$original_values)
      if(family%in%c("categories","taxonomy")&&length(r$original_values))original<-results_issue_text(unique(unlist(r$original_values,use.names=FALSE)))
      if(family=="taxonomy"){
        original<-r$original_value
        location<-paste(if(length(r$targets)&&identical(r$targets[[1]]$source_kind,"header"))"Source column(s)" else "Source cell(s)",
          paste(vapply(r$targets,function(t)if(is.null(t$row_number))as.character(t$column_position+1L) else paste0("row ",t$row_number,", column ",t$column_position+1L),character(1)),collapse="; "))
      }
      field<-if(!is.null(mapping$columns))paste(vapply(mapping$columns,function(c)c$original_header,character(1)),collapse=" · ") else
        if(!is.null(column$original_header))column$original_header else ""
      full_fields<-NULL
      if(family=="units") {
        full_fields<-unit_finding_record(r,table_label)
        original<-if(nzchar(r$expression))r$expression else '"" (missing unit expression)'
        field<-r$measurement
      } else if(family%in%c("duplicates","scientific_duplicates")) {
        original<-if(family=="scientific_duplicates")duplicate_member_values_display(r) else duplicate_original_display(r)
        field<-if(!is.null(r$comparison$name))r$comparison$name else "Compared source values"
      } else if(family=="structure"&&!is.null(r$target)) {
        original<-if(identical(r$target$kind,"column"))structure_examples_display(r$profile) else structure_original_display(r$original_values[[1]])
      }
      if(identical(r$rule_id,"CAT-03"))original<-"Not applicable (column-level assessment limitation)"
      if(!nzchar(original))original<-'"" (blank original value)'
      explanation<-if(!is.null(assessment$explanation))assessment$explanation else r$reason
      if(is.null(explanation)||!nzchar(explanation))explanation<-switch(r$status,
        unrecognised="The original value does not match the saved date patterns.",
        ambiguous="More than one saved date pattern matches. Review the saved candidate formats.",
        missing="The mapped date values are blank; no date was inferred.",
        incomplete="Some required date components are blank.",
        "Review the saved assessment and coverage for this issue.")
      reason_labels<-c(
        out_of_range="A coordinate is outside the valid range. Latitude must be between −90 and 90 degrees; longitude must be between −180 and 180 degrees.",
        incomplete_pair="One coordinate value is missing. Both latitude and longitude (or X and Y) are required to assess the pair.",
        missing_pair="Both coordinate values are blank; coordinate checks were not run.",
        invalid_numeric="A coordinate value is not a valid decimal number.",
        unsupported_format="The coordinate value uses a format that this run could not assess.",
        outer_whitespace="The coordinate text contains leading or trailing whitespace. Its original value is preserved.")
      if(explanation%in%names(reason_labels))explanation<-unname(reason_labels[[explanation]])
      severity<-if(!is.null(entry$severity))entry$severity else r$severity
      if(is.null(severity))severity<-"information"
      links<-unlist(r$candidates)
      if(!is.character(links))links<-character()
      links<-links[grepl("^https?://qudt[.]org/vocab/unit/[A-Za-z0-9_.~-]+$",links)]
      shiny::tags$tr(
        shiny::tags$td(shiny::strong(results_issue_name(entry,run,summary)),
          shiny::span(class=paste("issue-severity",if(severity%in%c("error","critical"))"results-error" else if(severity=="warning")"results-warning" else ""),
            if(identical(r$rule_id,"CAT-06"))"Review suggested" else severity),
          shiny::span(class="issue-check-name",if(family=="dates" || (family=="calendar" && identical(assessment$format_status,"mismatch")))
            "Format check" else if(family=="calendar")"Calendar check" else validation_family_label(family))),
        shiny::tags$td(if(family=="categories"&&!is.null(r$comparison_values))shiny::span(class="issue-value-label","Flagged value"),
          shiny::tags$pre(class="issue-original",original),
          shiny::p(class="issue-source",paste(Filter(nzchar,c(table_label,location,field)),collapse=" · ")),
          if(family=="categories"&&!is.null(r$affected_rows))shiny::span(class="issue-source",
            paste(r$affected_rows,if(r$affected_rows==1L)"occurrence" else "occurrences")),
          if(family=="categories")category_comparison_ui(r)),
        shiny::tags$td(shiny::p(class="issue-explanation",explanation),
          if(family=="taxonomy")shiny::tagList(shiny::p(paste(r$affected_items,"source occurrences")),
            shiny::tags$pre(class="issue-original",structure_visible_text(r$original_value)),
            if(!is.null(r$suggested_value))shiny::p(paste("Formatting suggestion:",r$suggested_value))),
          shiny::tags$details(class="issue-evidence",shiny::tags$summary("Rule & evidence"),
            if(!is.null(r$rule_id))shiny::p(paste("Rule:",r$rule_id)),
            if(!is.null(entry$mapping_id))shiny::p(paste("Mapping:",entry$mapping_id)),
            if(!is.null(entry$group_id))shiny::p(paste("Group:",entry$group_id)),
            if(!is.null(full_fields))shiny::tags$dl(lapply(names(full_fields),function(n)shiny::tagList(shiny::tags$dt(n),shiny::tags$dd(as.character(full_fields[[n]][1]))))),
            if(length(links))shiny::div("QUDT definitions: ",lapply(links,function(uri)shiny::tagList(
              shiny::a(href=sub("^http:","https:",uri),target="_blank",rel="noopener noreferrer",sub(".*/","",uri))," "))),
            shiny::tags$details(shiny::tags$summary("Complete saved record"),shiny::tags$pre(json_text(r))))))
    }))))
}
