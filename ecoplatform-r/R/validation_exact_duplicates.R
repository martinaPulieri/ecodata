# RF11 first increment: equality of decoded source fields, without scientific
# identity claims, normalisation, selected-column keys or cross-table matching.
exact_duplicate_rules <- function() read_validation_catalogue("exact-duplicates-1.1", c("exact-duplicates-1.0","exact-duplicates-1.1"))
freeze_duplicate_rules <- function() catalogue_snapshot(exact_duplicate_rules())

record_id_positions <- function(positions,width) {
  positions<-unlist(positions,use.names=FALSE)
  if(is.null(positions))return(integer())
  if(!is.numeric(positions)||anyNA(positions)||any(!is.finite(positions)|positions<0|positions!=floor(positions)|positions>=width)||anyDuplicated(positions))
    stop("Invalid Record ID column positions")
  if(length(positions)>=width)stop("Keep at least one content column after excluding Record IDs")
  as.integer(positions)
}

empty_copied_summary <- function() list(evaluated_rows=0L,copied_groups=0L,affected_rows=0L,
  saved_groups=0L,saved_members=0L,omitted_groups=0L,omitted_members=0L,unique_content_rows=0L)

# Literal content equality is independent of scientific completeness. The ID
# designation is explicitly confirmed; IDs remain in each member's evidence.
find_copied_content <- function(data,record_id_columns,cancelled=function()FALSE) {
  ids<-record_id_positions(record_id_columns,ncol(data))
  if(!length(ids))return(list(groups=list(),summary=empty_copied_summary()))
  found<-find_exact_repeated_rows(data[-(ids+1L)],cancelled)
  groups<-Filter(function(rows){
    if(cancelled())read_stop("cancelled","Copied-content check cancelled")
    any(vapply(data[ids+1L],function(col)length(unique(col[rows]))>1L,logical(1)))
  },found$groups)
  s<-empty_copied_summary();s$evaluated_rows<-nrow(data);s$copied_groups<-length(groups)
  s$affected_rows<-length(unique(unlist(groups,use.names=FALSE)))
  list(groups=groups,summary=s)
}

empty_duplicate_summary <- function() list(evaluated_rows=0L,repeated_groups=0L,
  affected_rows=0L,additional_copies=0L,saved_groups=0L,saved_members=0L,
  omitted_groups=0L,omitted_members=0L)

#' Find exact repeated rows without modifying decoded source values
#'
#' RF11: compares every column by position, including source identifiers. Text is
#' case sensitive; spaces, numeric spellings, empty strings and literal NA remain
#' distinct. Equal rows can still represent separate observations when sampling
#' context is absent. This function performs no storage or Shiny operations.
#' @param data Data frame containing decoded, non-NA character columns.
#' @param cancelled Cooperative cancellation callback, checked between columns
#'   and during row-key construction. Cancellation throws without partial results.
#' @return List with groups of one-based logical data-row numbers (all members,
#'   ordered by first occurrence) and counts. additional_copies is the sum of
#'   group sizes minus one per group; it is not a removal recommendation.
#' @export
find_exact_repeated_rows <- function(data, cancelled=function()FALSE) {
  if(!is.data.frame(data)||ncol(data)<1L||
     any(!vapply(data,function(x)is.character(x)&&!anyNA(x),logical(1))))
    stop("Exact rows require a data frame of non-NA decoded character columns")
  cancel<-function(){if(cancelled())read_stop("cancelled","Exact repeated-row check cancelled")}
  cancel()
  n<-nrow(data);partition<-rep(1L,n)
  # Refine integer equivalence classes with each column's exact value codes.
  # Pair keys contain only two integers, so key width does not grow with source
  # width. ':' is unambiguous even when original cells contain newlines. Unlike
  # joined raw cells or unchecked hashes, this cannot merge unequal rows.
  for(column in seq_len(ncol(data))) {
    cancel();values<-enc2utf8(data[[column]])
    if(any(!validUTF8(values)))stop("Exact rows require valid decoded UTF-8 text")
    codes<-match(values,unique(values))
    keys<-character(n)
    for(batch in validation_row_batches(n)) {
      cancel();keys[batch]<-paste0(partition[batch],":",codes[batch])
    }
    partition<-match(keys,keys)
  }
  cancel()
  first<-partition;sizes<-tabulate(first,nbins=n)
  members<-which(sizes[first]>1L)
  groups<-if(length(members))unname(split(members,factor(first[members],levels=which(sizes>1L)))) else list()
  cancel()
  summary<-empty_duplicate_summary()
  summary$evaluated_rows<-n;summary$repeated_groups<-length(groups)
  summary$affected_rows<-length(members);summary$additional_copies<-length(members)-length(groups)
  list(groups=groups,summary=summary)
}
