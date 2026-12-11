# Presentation helpers for saved results. No source reads or validation writes.
results_navigation_choices <- function(run) {
  families <- unlist(run$request$families)
  choices <- c("All checks"="all_issues")
  if("units" %in% families) choices <- c(choices,"Units - QUDT"="units")
  if("dates" %in% families) choices <- c(choices,"Date formats"="dates","Calendar validity"="calendar")
  if("geography" %in% families) choices <- c(choices,"Coordinates & geography"="geography")
  if("structure" %in% families) choices <- c(choices,"Text & structure"="structure")
  if("categories" %in% families) choices <- c(choices,"Categorical columns"="categories")
  if("taxonomy" %in% families) choices <- c(choices,"Scientific name formatting"="taxonomy")
  if("linkage" %in% families) choices <- c(choices,"Table relationships"="linkage")
  if(any(c("duplicates","scientific_duplicates") %in% families)) {
    choices <- c(choices,"Duplicate check"="duplicate_check")
    if("duplicates" %in% families) choices <- c(choices,"Duplicate groups"="duplicates")
    if("scientific_duplicates" %in% families) choices <- c(choices,"Scientific candidates (legacy)"="scientific_duplicates")
  }
  c(choices,"All findings"="findings","Check coverage"="checks")
}

results_check_status <- function(check, count) {
  status <- check$status
  if(is.null(status)) return("Not evaluated")
  if(status != "completed") return(switch(status,failed="Failed",validation_status_label(status)))
  incomplete <- any(vapply(check$mappings,function(m) {
    (!is.null(m$status) && m$status != "completed") ||
      (!is.null(m$unclassified_rows) && m$unclassified_rows > 0)
  },logical(1)))
  if(incomplete) return(if(count > 0) paste(count,"saved findings · incomplete assessment") else "Incomplete assessment")
  if(count > 0) paste(count,"saved findings") else "Completed · no saved findings"
}

results_navigation_model <- function(s, counts) {
  choices <- results_navigation_choices(s$run)
  lapply(seq_along(choices),function(i) {
    kind <- unname(choices[[i]])
    if(kind=="all_issues")return(list(kind=kind,label="All checks",status="All errors, warnings & assessment issues"))
    families <- if(kind=="duplicate_check") c("duplicates","scientific_duplicates") else kind
    count <- sum(counts$count[counts$family %in% families])
    if(kind=="findings") return(list(kind=kind,label=names(choices)[i],status=paste(sum(counts$count),"saved findings")))
    if(kind=="checks") return(list(kind=kind,label=names(choices)[i],status="Execution & assessment coverage"))
    p <- s$run$progress[s$run$progress$family %in% families,,drop=FALSE]
    # Each family's final progress supersedes its earlier running events.
    p <- p[!duplicated(p$family,fromLast=TRUE),,drop=FALSE]
    status <- if(!nrow(p)) NULL else if(any(p$status=="failed")) "failed" else
      if(any(p$status=="running")) "running" else if(any(p$status=="cancelled")) "cancelled" else
      if(any(p$status=="interrupted")) "interrupted" else if(any(p$status%in%c("queued","not_started"))) "queued" else
      if(all(p$status=="completed")) "completed" else utils::tail(p$status[p$status!="completed"],1)
    mappings <- Filter(function(m)m$family %in% families,s$mappings)
    label <- results_check_status(list(status=status,mappings=mappings),count)
    if(kind=="calendar" && identical(status,"completed") && length(mappings)) {
      invalid<-s$calendar_counts$impossible_date
      mismatch<-s$calendar_counts$format_mismatch
      label<-paste(invalid,"impossible dates ·",mismatch,"format mismatches")
    }
    list(kind=kind,label=names(choices)[i],status=label)
  })
}

results_navigator_ui <- function(model, selected, ns) {
  shiny::tags$nav(class="results-check-list",`aria-label`="Saved validation checks",
    lapply(model,function(item) {
      # Use the existing native input so run changes and pagination retain their
      # established Shiny bindings. Both arguments are JSON-escaped literals.
      click <- paste0("var el=document.getElementById(",json_text(ns("validation_detail")),");el.value=",
        json_text(item$kind),";el.dispatchEvent(new Event('change',{bubbles:true}));")
      shiny::tags$button(type="button",class="results-check",onclick=click,
        `aria-pressed`=if(identical(item$kind,selected))"true" else "false",
        `aria-controls`=ns("results_selected_panel"),
        shiny::tags$span(class="results-check-name",item$label),
        shiny::tags$span(class="results-check-status",item$status))
    }))
}

results_record_cards <- function(rows) {
  if(!nrow(rows)) return(shiny::p("No saved records on this page. See coverage for unevaluated populations."))
  if(identical(names(rows),"Information")) return(shiny::p(class="results-empty",rows$Information[[1]]))
  shiny::div(class="results-record-list",lapply(seq_len(nrow(rows)),function(i) {
    value <- function(n) if(n %in% names(rows)) as.character(rows[[n]][i]) else ""
    first <- function(fields) { present<-fields[fields %in% names(rows)];if(length(present))value(present[1]) else "" }
    status <- first(c("Severity","Classification","Outcome","Status","State"))
    title <- first(c("Measurement","Comparison","Rule","Fields","Field"))
    if(!nzchar(title)) title <- "Saved record"
    location <- paste(Filter(nzchar,c(value("Table"),
      if(nzchar(first(c("Row","Rows","Location","Locations")))) paste("Source row / location:",first(c("Row","Rows","Location","Locations"))))),collapse=" · ")
    original <- first(c("Original","Rows, IDs and source values","Source values","Identical source values","Selected scientific values","Reference","Original context"))
    explanation <- value("Explanation")
    unit_links<-strsplit(value("Possible QUDT entries"),"; ",fixed=TRUE)[[1]]
    unit_links<-unit_links[grepl("^https?://qudt[.]org/vocab/unit/[A-Za-z0-9_.~-]+$",unit_links)]
    primary <- c("Table","Row","Rows","Location","Locations","Explanation")
    evidence <- setdiff(names(rows),primary)
    shiny::tags$article(class="results-record",
      shiny::div(class="results-record-heading",shiny::h4(title),
        if(nzchar(status))shiny::span(class=paste("results-record-status",if(tolower(status) %in% c("error","critical","invalid","finding","impossible date"))"results-error" else ""),geographic_display(status))),
      if(nzchar(location))shiny::p(class="results-location",location),
      if(nzchar(original))shiny::div(class="results-original",shiny::strong("Original values"),shiny::tags$pre(original)),
      if(nzchar(explanation))shiny::p(class="results-explanation",explanation),
      if(length(unit_links))shiny::div(class="results-unit-links",shiny::strong("QUDT definitions: "),
        lapply(unit_links,function(uri)shiny::tagList(shiny::a(href=sub("^http:","https:",uri),
          target="_blank",rel="noopener noreferrer",sub("^https?://qudt[.]org/vocab/unit/","",uri))," "))),
      shiny::tags$details(class="results-evidence",shiny::tags$summary("All fields & evidence"),
        shiny::tags$dl(lapply(evidence,function(n)shiny::tagList(shiny::tags$dt(n),shiny::tags$dd(value(n)))))))
  }))
}

results_selected_summary <- function(s, kind) {
  if(is.null(kind)||length(kind)!=1L)return(NULL)
  switch(kind,
    all_issues=shiny::p("Saved findings and date/calendar issues across all checks. Select a check for its summary, or open all check summaries and coverage below."),
    units=unit_results_summary_ui(s),
    categories=category_summary_ui(s),
    taxonomy=taxonomy_summary_ui(s),
    dates=validation_counts_table("Date classifications",s$date_counts),
    geography=if(length(s$geography_counts))validation_geography_counts(s$geography_counts,s$geography_rule_names),
    structure=structure_summary_ui(s,s$run),
    linkage=validation_counts_table("Linkage outcomes",s$linkage_counts),
    duplicates=duplicate_summary_ui(s),
    scientific_duplicates=scientific_duplicate_summary_ui(s),
    duplicate_check=shiny::tagList(
      if("duplicates" %in% unlist(s$run$request$families))duplicate_summary_ui(s),
      if("scientific_duplicates" %in% unlist(s$run$request$families))scientific_duplicate_summary_ui(s)),
    checks=shiny::p("Coverage records describe execution, applicability and evaluated populations. Completed execution does not imply a scientific pass."),
    findings=shiny::p("All saved findings across the selected run, including errors, warnings and information. Counts are findings, not unique rows."))
}
