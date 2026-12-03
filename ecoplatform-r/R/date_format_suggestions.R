# Sampling limits suggestion work only. Validation still reads all selected rows.
distributed_date_sample_rows <- function(eligible) {
  n<-length(eligible)
  ranks<-if(n<=50L)seq_len(n) else as.integer(round(seq(1,n,length.out=50L)))
  unname(eligible[ranks])
}

date_value_sample <- function(values) {
  if(!is.character(values)||is.object(values)||anyNA(values))stop("Date suggestions require decoded nonmissing text values")
  eligible<-which(!vapply(values,blank_contract_value,logical(1)))
  n<-length(eligible);rows<-distributed_date_sample_rows(eligible)
  list(contract_version="date-value-sample-1.0",method="evenly_spaced_nonblank-1.0",
    scope="sample_only",limit=50L,eligible_count=n,sampled_count=length(rows),
    complete_nonblank_coverage=n<=50L,row_numbers=unname(as.list(rows)),values=unname(as.list(values[rows])))
}

recognise_sampled_date_formats <- function(values) {
  sample<-date_value_sample(values);sample_values<-unlist(sample$values,use.names=FALSE)
  if(!length(sample_values))sample_values<-character()
  unique_values<-unique(sample_values)
  patterns<-date_patterns("date-patterns-1.3")$patterns
  ids<-names(Filter(function(p)p$kind!="split",patterns))
  hits<-matrix(FALSE,nrow=length(sample_values),ncol=length(ids),dimnames=list(NULL,ids))
  for(j in seq_along(ids)) {
    matches<-vapply(unique_values,function(v)date_pattern_match(list(value=v),patterns[[ids[[j]]]]),logical(1))
    hits[,j]<-matches[match(sample_values,unique_values)]
  }
  counts<-colSums(hits);recognised<-sum(rowSums(hits)>0)
  observed<-ids[counts>0]
  candidates<-ids[length(sample_values)>0L&counts==length(sample_values)]
  # Month positions can supply order evidence, but an implausible month is not
  # a reason to erase all structurally matching formats or certify a calendar.
  if(length(candidates)>1L) {
    plausible<-Filter(function(id){
      p<-patterns[[id]]
      if(p$kind!="single"||!p$order%in%c("DMY","MDY"))return(TRUE)
      bits<-strsplit(unique_values,p$separator,fixed=TRUE)
      month<-vapply(bits,function(x)as.integer(x[[if(p$order=="DMY")2L else 1L]]),integer(1))
      all(month>=1L&month<=12L)
    },candidates)
    if(length(plausible))candidates<-plausible
  }
  examples<-utils::head(unique_values,3L)
  example_indices<-match(examples,sample_values)
  list(selected=if(length(candidates)==1L)candidates[[1]] else NULL,
    candidates=unname(as.list(candidates)),observed_candidates=unname(as.list(observed)),
    pattern_catalogue_version="date-patterns-1.3",pattern_counts=as.list(counts),
    recognised_count=recognised,unrecognised_count=length(sample_values)-recognised,
    sample=sample,examples=unname(as.list(examples)),example_row_numbers=sample$row_numbers[example_indices],
    reason=if(!length(sample_values))"No nonblank values; choose a format." else
      if(length(candidates)==1L)paste("Suggested from",length(sample_values),"sampled nonblank values. Confirm the format; full-column validation is still required.") else
      if(length(candidates)>1L)"Ambiguous date order in sampled values; choose the intended format." else
      if(recognised==0L)"No supported format recognised in sampled values; choose the expected format manually." else
        "Mixed or unsupported formats in sampled values; choose the expected format for validation.")
}
