# Bounded work/append batches. Public result objects still retain complete rows.
validation_row_batches <- function(n, batch_size=1000L) {
  if(!length(n)||n==0L)return(list())
  lapply(seq.int(1L,n,by=batch_size),function(first)seq.int(first,min(n,first+batch_size-1L)))
}

append_validation_batches <- function(con, table, rows) {
  for(index in validation_row_batches(nrow(rows)))
    DBI::dbAppendTable(con,table,rows[index,,drop=FALSE])
  invisible(NULL)
}
