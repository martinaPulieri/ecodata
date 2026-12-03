# Rank existing sampled evidence; never infer a semantic role or confirmation.
rank_date_columns <- function(fields) {
  candidates<-list();tiers<-integer();support<-numeric();counts<-numeric()
  for(field in fields) {
    header<-date_header_clue(field$header)
    values<-field$recognised_count>0L
    if(!header&&!values)next
    year_like<-values&&identical(unlist(field$observed_candidates,use.names=FALSE),"year")
    field$evidence_kind<-if(header&&values)"header_and_values" else if(values)"values" else "header"
    field$year_like<-year_like
    candidates[[length(candidates)+1L]]<-field
    tiers<-c(tiers,if(header&&values)1L else if(values&&!year_like)2L else if(header)3L else 4L)
    support<-c(support,if(field$sample$sampled_count)field$recognised_count/field$sample$sampled_count else 0)
    counts<-c(counts,field$recognised_count)
  }
  if(!length(candidates))return(list())
  positions<-vapply(candidates,`[[`,numeric(1),"position")
  candidates<-candidates[order(tiers,-support,-counts,positions)]
  lapply(seq_along(candidates),function(i){field<-candidates[[i]];field$rank<-i;field})
}

ranked_date_column_choices <- function(schema,suggestions) {
  choices<-column_choices(schema)
  positions<-vapply(suggestions,function(s)as.character(s$position),character(1))
  if(!length(positions))return(choices)
  groups<-list("Suggested columns"=choices[match(positions,choices)])
  others<-choices[!choices%in%positions]
  if(length(others))groups[["Other columns"]]<-others
  groups
}
