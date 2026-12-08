scientific_duplicate_label <- function(classification) switch(classification,
  matching="Matching scientific information",conflicting="Conflicting values in the same context",
  insufficient="Insufficient selected information")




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
