# Display bounds affect only rendering; saved groups retain complete evidence.
duplicate_rows_display <- function(record) {
  rows<-unlist(record$row_numbers,use.names=FALSE)
  paste0(paste(utils::head(rows,100L),collapse=", "),
    if(length(rows)>100L)paste0(" [first 100 of ",length(rows)," members; all saved]") else "")
}

duplicate_original_display <- function(record) {
  if(identical(record$contract_version,"user-duplicate-group-1.0")){
    record$comparison<-list(columns=list(selected=unique(c(unlist(record$comparison$display_id_columns),unlist(record$comparison$columns)))))
    return(scientific_duplicate_original_display(record))
  }
  if(identical(record$classification,"copied_content")){
    ids<-unlist(record$record_id_columns,use.names=FALSE)
    record$comparison<-list(columns=list(content=as.list(c(ids,setdiff(seq_along(record$headers)-1L,ids)))))
    return(scientific_duplicate_original_display(record))
  }
  positions<-utils::head(seq_along(record$original_row),20L)
  paste0(paste(vapply(positions,function(i)paste0("[",i,"] ",
    structure_visible_text(record$headers[[i]],64L),"=",structure_original_display(record$original_row[[i]])),character(1)),collapse="; "),
    if(length(record$original_row)>20L)" [first 20 columns displayed; all source columns compared and saved]" else "")
}

duplicate_summary_ui <- function(summary) {
  if(!is.null(user_duplicate_settings(summary$run$frozen$configuration)))return(user_duplicate_summary_ui(summary))
  counts<-summary$duplicate_counts
  labels<-c(evaluated_rows="Rows assessed",repeated_groups="Repeated-row groups",affected_rows="Affected rows",
    additional_copies="Additional copies beyond one per group",saved_groups="Groups saved",saved_members="Group members saved",
    omitted_groups="Groups omitted from details",omitted_members="Group members omitted from details")
  shiny::div(shiny::h3("Duplicate check: exact rows and copied content"),
    shiny::p("Exact rows, copied content and scientific candidates can overlap. Do not add their affected-row counts."),
    shiny::p(paste("Copied content with different confirmed record IDs:",summary$copied_counts$copied_groups,"groups;",summary$copied_counts$affected_rows,"rows.",
      "Rows assessed for copied content:",summary$copied_counts$evaluated_rows,". Unique rows across exact and copied content:",summary$copied_counts$unique_content_rows,".",
      "Copied groups omitted from saved details:",summary$copied_counts$omitted_groups)),
    shiny::p("Every decoded source column is compared exactly within each table, including source IDs. Case, whitespace and numeric spellings remain distinct. No cross-table comparison or record removal is performed."),
    shiny::p("Affected rows include every member of each repeated group. Additional copies is a count, not a recommendation to delete records. Equal rows can represent separate observations when sampling context is absent. Blank fields are compared as exact values; they do not establish scientific identity."),
    shiny::tags$table(class="table table-sm",shiny::tags$tbody(lapply(names(labels),function(key)
      shiny::tags$tr(shiny::tags$th(labels[[key]]),shiny::tags$td(counts[[key]]))))),
    if(counts$omitted_groups>0L)shiny::div(class="alert alert-info",
      "The shared member-row budget omitted whole groups from details. Detection counts include all groups found in assessed rows. See table coverage for unreadable or partial inputs."))
}


duplicate_outcome_label <- function(record) {
  if(identical(record$classification,"user_match"))return("Matching selected values")
  if(identical(record$classification,"user_missing"))return("Missing comparison data")
  if(identical(record$rule_id,"DUP-01"))return("Exact repeated rows")
  if(identical(record$classification,"copied_content"))return("Copied content with different IDs")
  scientific_duplicate_label(record$classification)
}
