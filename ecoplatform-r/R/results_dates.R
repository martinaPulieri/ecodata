# Combine immutable saved assessments for display, without rerunning either check.
query_date_result_details <- function(repo,operation_id,page=1L,page_size=25L) {
  get_validation_run(repo,operation_id)
  page<-integer_bound(page,"page",.Machine$integer.max)
  page_size<-integer_bound(page_size,"page_size",200L)
  keys<-paste("WITH date_keys AS (SELECT mapping_index,row_number FROM validation_rows",
    "WHERE operation_id=? AND family IN ('dates','calendar') GROUP BY mapping_index,row_number)")
  total<-DBI::dbGetQuery(repo$con,paste(keys,"SELECT count(*) AS n FROM date_keys"),params=list(operation_id))$n
  page<-min(page,max(1L,ceiling(total/page_size)))
  rows<-DBI::dbGetQuery(repo$con,paste(keys,
    "SELECT d.record_json AS format_json,c.record_json AS calendar_json FROM",
    "(SELECT * FROM date_keys ORDER BY mapping_index,row_number LIMIT ? OFFSET ?) k",
    "LEFT JOIN validation_rows d ON d.operation_id=? AND d.family='dates'",
    "AND d.mapping_index=k.mapping_index AND d.row_number=k.row_number",
    "LEFT JOIN validation_rows c ON c.operation_id=? AND c.family='calendar'",
    "AND c.mapping_index=k.mapping_index AND c.row_number=k.row_number ORDER BY k.mapping_index,k.row_number"),
    params=list(operation_id,page_size,(as.double(page)-1)*page_size,operation_id,operation_id))
  records<-lapply(seq_len(nrow(rows)),function(i)list(
    format=if(is.na(rows$format_json[i]))NULL else decode_json(rows$format_json[i]),
    calendar=if(is.na(rows$calendar_json[i]))NULL else decode_json(rows$calendar_json[i])))
  list(total=total,page=page,page_size=page_size,records=records)
}

results_date_summary <- function(s) {
  shiny::tagList(
    validation_counts_table("Format recognition",s$date_counts),
    if(is.null(s$calendar_rules))shiny::p("Calendar validity was not assessed in this historical run. Saved dates describe format matching only.") else shiny::tagList(
      shiny::h3("Calendar validity"),
      shiny::tags$table(class="table table-sm",shiny::tags$tbody(lapply(names(s$calendar_counts),function(k)
        shiny::tags$tr(shiny::tags$th(s$calendar_rules$snapshot$classifications[[k]]),shiny::tags$td(s$calendar_counts[[k]]))))),
      shiny::p(paste("Calendar policy:",s$calendar_rules$snapshot$policy_version,"—",s$calendar_rules$version,
        "— Engine:",s$calendar_rules$snapshot$engine_version)),
      shiny::p("Counts are per mapped date field/group. Timestamp and interval checks assess date components; time, timezone and interval ordering are not assessed.")),
    shiny::h3("Date assessment coverage"),
    shiny::tags$table(class="table table-sm",
      shiny::tags$thead(shiny::tags$tr(lapply(c("Assessment","Mapping","State","Population","Evaluated","Unclassified"),shiny::tags$th))),
      shiny::tags$tbody(lapply(Filter(function(m)m$family%in%c("dates","calendar"),s$mappings),function(m)
        shiny::tags$tr(lapply(list(if(m$family=="dates")"Format recognition" else "Calendar validity",m$mapping_id,
          validation_status_label(m$status),if(is.null(m$population_count))"Unknown" else m$population_count,
          m$evaluated_rows,if(is.null(m$unclassified_rows))"Unknown" else m$unclassified_rows),shiny::tags$td))))))
}

results_date_record_rows <- function(records,run,s) {
  if(!length(records))return(data.frame(Information="No saved date records on this page. See coverage for unevaluated populations."))
  format_labels<-c(matched="Matched",mismatch="Format mismatch",missing="Missing",incomplete="Incomplete",not_assessed="Not assessed")
  calendar_labels<-c(valid="Valid",invalid="Invalid",not_assessed="Not assessed",not_fully_assessable="Not fully assessable")
  do.call(rbind,lapply(records,function(pair) {
    d<-pair$format;c<-pair$calendar;r<-if(is.null(c))d else c;a<-c$assessment
    pattern<-if(is.null(a$pattern))"Not confirmed" else a$pattern$format
    data.frame(Table=validation_geography_table_label(run,r$table_id),Row=r$row_number,
      Fields=paste(vapply(r$mapping$columns,function(x)paste0(x$original_header," [",x$position,"]"),character(1)),collapse="; "),
      Original=json_text(r$original_values),
      "Format recognition"=if(is.null(d))"Not assessed" else geographic_display(d$status),
      "Recognised patterns"=paste(vapply(d$candidates,function(x)x$pattern$format,character(1)),collapse="; "),
      "Confirmed format"=pattern,
      "Format result"=if(is.null(a))"Not assessed" else unname(format_labels[a$format_status]),
      "Calendar result"=if(is.null(a))"Not assessed" else unname(calendar_labels[a$calendar_status]),
      "Calendar classification"=if(is.null(c))"Not assessed" else s$calendar_rules$snapshot$classifications[[c$status]],
      Precision=if(is.null(a$precision))if(is.null(d$date_precision))"Unspecified" else d$date_precision else a$precision,
      "Century policy"=century_policy_label(r$mapping$century_policy),
      "Interpreted year"=if(is.null(a$year_resolution))"" else as.character(a$year_resolution$interpreted_year),
      Explanation=if(is.null(a))"Calendar validity was not assessed. See format recognition and coverage." else a$explanation,
      check.names=FALSE)
  }))
}
