duplicate_reading_hash <- function(t) hash_text(json_text(list(parser=t$parser,
  header_present=t$header_present,record_separator=t$record_separator)))

duplicate_column_range <- function(width,first,last,metadata=integer()) {
  position<-function(value,label){
    if(length(value)!=1L||is.na(value)||!grepl("^(0|[1-9][0-9]*)$",as.character(value)))stop("Choose a ",label," column")
    value<-as.numeric(value)
    if(value>=width)stop("Selected column is outside the source table")
    as.integer(value)
  }
  first<-position(first,"first");last<-position(last,"last")
  if(first>last)stop("The first column must be before or equal to the last column")
  metadata<-unique(vapply(as.list(metadata),position,integer(1),label="metadata"))
  span<-seq.int(first,last)
  list(selected=setdiff(span,metadata),excluded=intersect(span,metadata))
}
