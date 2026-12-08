scientific_duplicate_label <- function(classification) switch(classification,
  matching="Matching scientific information",conflicting="Conflicting values in the same context",
  insufficient="Insufficient selected information")

scientific_spatial_precision_label <- function(record) {
  if(identical(record$contract_version,"user-duplicate-group-1.0"))return("Exact selected values")
  if(identical(record$family,"duplicates"))return(if(identical(record$rule_id,"DUP-01"))"All source columns" else "All non-ID source columns")
  if(identical(record$classification,"insufficient"))return("Insufficient essential information")
  if(is.null(record$spatial_precision))return("Not recorded (historical run)")
  if(identical(record$spatial_precision,"coordinates_datum_unknown"))return("Less precise reference: coordinates with missing datum")
  if(identical(record$spatial_precision,"coordinates"))"Locality and coordinates" else
    if(identical(record$comparison$location_precision,"country"))"Less precise: country only" else "Less precise: locality only"
}

scientific_duplicate_column_display <- function(record,positions) {
  positions<-unlist(positions,use.names=FALSE)
  paste0(paste(vapply(utils::head(positions,20L),function(p)
    paste0("[",p+1L,"] ",structure_visible_text(record$headers[[p+1L]],64L)),character(1)),collapse="; "),
    if(length(positions)>20L)paste0(" [first 20 of ",length(positions)," columns displayed; full saved evidence retained]") else "")
}

scientific_duplicate_original_display <- function(record) {
  selected<-unlist(record$comparison$columns,use.names=FALSE)
  if(identical(record$comparison$layout,"wide")){
    identity<-unlist(record$comparison$columns[setdiff(names(record$comparison$columns),"values")],use.names=FALSE)
    differences<-intersect(unlist(record$differing_columns,use.names=FALSE),unlist(record$comparison$columns$values,use.names=FALSE))
    selected<-unique(c(unlist(record$comparison$record_id_columns,use.names=FALSE),identity,differences,selected))
  }
  positions<-utils::head(selected+1L,20L)
  shown<-seq_len(min(length(record$original_rows),10L))
  text<-vapply(shown,function(i)paste0("Row ",record$row_numbers[[i]],": ",
    paste(vapply(positions,function(p)paste0("[",p,"] ",structure_visible_text(record$headers[[p]],64L),"=",
      structure_original_display(record$original_rows[[i]][[p]])),character(1)),collapse="; ")),character(1))
  paste0(paste(text,collapse=" | "),
    if(length(record$original_rows)>10L)" [first 10 members displayed; full saved evidence retained]" else "",
    if(length(selected)>20L){if(identical(record$comparison$content_mode,"all_remaining"))" [up to 20 fields displayed; identity and differing content prioritized; all context and remaining content compared and saved]" else if(identical(record$comparison$layout,"wide"))" [up to 20 fields displayed; identity and differing taxa prioritized; all selected fields compared and saved]" else " [first 20 selected columns displayed; all selected fields compared]"} else "")
}

scientific_duplicate_summary_ui <- function(summary) {
  counts<-summary$scientific_duplicate_counts
  labels<-c(assessed_rows="Rows assessed",comparison_ready_rows="Rows eligible for the selected comparison",
    coordinate_ready_rows="Rows with complete selected coordinates",locality_fallback_rows="Rows using locality-only spatial evidence",
    coordinate_matching_groups="Matches using locality and coordinates",locality_only_matching_groups="Matches using locality only (less precise)",
    datum_unknown_rows="Coordinate rows with missing selected datum",datum_unknown_matching_groups="Coordinate matches with missing selected datum",
    matching_groups="Matching groups",matching_rows="Matching group members",conflicting_groups="Conflicting context groups",
    unassessed_conflict_groups="Shared-context groups with differing values: observation unit not confirmed",
    conflicting_rows="Conflicting group members",affected_rows="Unique affected rows across matches and conflicts",
    insufficient_rows="Rows with insufficient selected information",additional_copies="Additional matching copies beyond one per group",
    saved_findings="Finding records saved",omitted_findings="Finding records omitted",omitted_members="Finding members omitted")
  shiny::div(shiny::h3("Scientific-field duplicate candidates"),
    shiny::p("Only confirmed scientific fields are compared, exactly, within each table. Complete coordinates must agree alongside locality; missing coordinate components allow explicitly less-precise locality-only candidates. Precise and fallback groups may overlap; unique affected rows count their union. Missing essential fields remain insufficient. No preferred record, deletion or correction is applied."),
    shiny::p("Country-only location is coarse evidence. Missing sampling, type or unit metadata limits interpretation. Read table coverage for unconfirmed or unreadable tables; a zero candidate count is not proof of no duplicates."),
    shiny::tags$table(class="table table-sm",shiny::tags$tbody(lapply(names(labels),function(key)
      shiny::tags$tr(shiny::tags$th(labels[[key]]),shiny::tags$td(counts[[key]]))))),
    if(counts$omitted_findings>0L)shiny::p("The shared member-row budget omitted whole finding records. Counts include all candidates and insufficient rows detected in assessed input; group membership counts can overlap."))
}
