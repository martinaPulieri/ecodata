# Supplied fields share row positions. This never assembles or validates dates.
date_component_row_sample <- function(nonblank) {
  if(!is.logical(nonblank)||anyNA(nonblank))stop("Component row eligibility must be logical")
  eligible<-which(nonblank);rows<-distributed_date_sample_rows(eligible)
  list(contract_version="date-component-sample-1.0",method="evenly_spaced_nonblank_rows-1.0",
    scope="sample_only",population="rows_with_any_supplied_field_nonblank",limit=50L,
    population_count=length(nonblank),eligible_count=length(eligible),sampled_count=length(rows),
    complete_eligible_coverage=length(eligible)<=50L,row_numbers=unname(as.list(rows)))
}

date_component_sample <- function(columns) {
  if(is.data.frame(columns))columns<-as.list(columns)
  if(!is.list(columns)||is.object(columns))stop("Component samples require aligned text columns")
  for(values in columns)if(!is.character(values)||is.object(values)||anyNA(values))stop("Component samples require decoded nonmissing text")
  population<-if(length(columns))length(columns[[1]]) else 0L
  if(any(lengths(columns)!=population))stop("Component columns must have aligned lengths")
  nonblank<-rep(FALSE,population)
  for(values in columns)nonblank<-nonblank|!vapply(values,blank_contract_value,logical(1))
  date_component_row_sample(nonblank)
}

assess_date_component_values <- function(values,sample=NULL) {
  if(!is.character(values)||is.object(values)||anyNA(values))stop("Component assessment requires decoded nonmissing text")
  if(is.null(sample))sample<-date_component_sample(list(values))
  rows<-unlist(sample$row_numbers,use.names=FALSE);if(!length(rows))rows<-integer()
  if(!identical(sample$contract_version,"date-component-sample-1.0")||!is.numeric(rows)||anyNA(rows)||
     length(rows)>50L||any(rows!=floor(rows))||any(rows<1L|rows>length(values))||anyDuplicated(rows))stop("Invalid component sample row numbers")
  sampled<-values[rows];blanks<-vapply(sampled,blank_contract_value,logical(1));nonblank<-sum(!blanks)
  patterns<-date_patterns("date-patterns-1.3")$patterns
  widths<-patterns[["split-numeric"]]$widths
  ids<-c("day","month","year");upper<-c(day=31L,month=12L,year=9999L)
  shapes<-plausible<-matrix(FALSE,nrow=length(rows),ncol=3L,dimnames=list(NULL,ids))
  roles<-stats::setNames(lapply(ids,function(role){
    pattern<-list(kind="split",widths=stats::setNames(list(widths[[role]]),role))
    unique_values<-unique(sampled)
    matched<-vapply(unique_values,function(value)date_pattern_match(stats::setNames(list(value),role),pattern),logical(1))
    hit<-matched[match(sampled,unique_values)];shapes[,role]<<-hit
    in_range<-rep(FALSE,length(rows))
    numeric_values<-as.integer(sampled[hit])
    in_range[hit]<-numeric_values>=1L&numeric_values<=upper[[role]];plausible[,role]<<-in_range
    list(shape_count=sum(hit),plausible_count=sum(in_range),out_of_range_count=sum(hit&!in_range),
      unsupported_count=nonblank-sum(hit))
  }),ids)
  shape_counts<-colSums(shapes);range_counts<-colSums(plausible)
  candidates<-ids[nonblank>0L&range_counts==nonblank]
  examples<-utils::head(unique(sampled[!blanks]),3L);indices<-match(examples,sampled)
  list(contract_version="date-component-values-1.0",pattern_catalogue_version="date-patterns-1.3",
    scope="sample_only",calendar_assessed=FALSE,sample=list(row_numbers=unname(as.list(rows)),values=unname(as.list(sampled))),
    blank_count=sum(blanks),nonblank_count=nonblank,roles=roles,
    numeric_shape_count=sum(rowSums(shapes)>0L),plausible_value_count=sum(rowSums(plausible)>0L),
    shape_roles=unname(as.list(ids[nonblank>0L&shape_counts==nonblank])),
    observed_roles=unname(as.list(ids[range_counts>0L])),candidate_roles=unname(as.list(candidates)),ambiguous=length(candidates)>1L,
    examples=unname(as.list(examples)),example_row_numbers=unname(as.list(rows[indices])),
    reason=if(!nonblank)"No nonblank component values in the sample; review column semantics manually." else
      "Numeric shapes and ranges are suggestion clues only; identifiers or measures can look similar. Column semantics require confirmation and full calendar validation remains separate.")
}
