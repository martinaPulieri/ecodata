# The same saved, hash-checked candidate readers used by Cleaning. Shiny runs
# this in a read-only workspace worker so result browsing is not held up by it.
cleaning_result_counts <- function(repo,operation_id) {
  whitespace<-nrow(cleaning_whitespace_findings(repo,operation_id))
  dates<-cleaning_date_findings(repo,operation_id)
  controls<-nrow(cleaning_control_findings(repo,operation_id))
  date_count<-as.integer(sum(!is.na(dates$cleaned_value)))
  list(flagged=as.integer(whitespace+date_count+controls),date_count=date_count,control_count=as.integer(controls))
}
