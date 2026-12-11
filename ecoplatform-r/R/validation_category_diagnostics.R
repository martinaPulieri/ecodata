# Comparison keys never replace source text or establish dictionary membership.
category_space <- function(x) gsub("[\\h\\v]+"," ",category_trim(x),perl=TRUE)

category_consistency_choices <- function() c("Case differences"="case",
  "Surrounding or repeated internal whitespace"="whitespace",
  "Similar labels (one added word; review)"="similar_labels")

category_consistency <- function(x=NULL) {
  if(is.null(x))return(c("case","whitespace")) # legacy declarations
  x<-unlist(x,use.names=FALSE)
  if(!length(x))return(character())
  if(!is.character(x)||anyNA(x)||any(!x%in%unname(category_consistency_choices())))
    stop("Invalid categorical consistency checks")
  unname(category_consistency_choices())[unname(category_consistency_choices())%in%x]
}

category_diagnostic_labels <- function() c(case_variant="Possible case variant",
  whitespace_variant="Possible whitespace variant",case_whitespace_variant="Possible case and whitespace variant",
  similar_label="Similar label - review suggested")

category_reference_index <- function(keys,positions=seq_along(keys),repeated_only=FALSE) {
  if(repeated_only){
    keep<-duplicated(keys)|duplicated(keys,fromLast=TRUE)
    keys<-keys[keep];positions<-positions[keep]
  }
  groups<-lapply(split(positions,paste0("key:",keys)),utils::head,6L)
  list2env(groups,envir=new.env(hash=TRUE,parent=emptyenv()))
}

# Pick a comparison only for a unique frequency maximum within a selected
# formatting group. Inspect the whole group, not the bounded example prefix.
category_group_comparisons <- function(values,counts,consistency,cancelled) {
  representatives<-integer(length(values))
  if(!any(c("case","whitespace")%in%consistency))return(representatives)
  keys<-if("whitespace"%in%consistency)category_space(values) else values
  eligible<-nzchar(category_trim(values))
  if("whitespace"%in%consistency)eligible<-eligible&category_space(values)==values
  if("case"%in%consistency)keys<-category_fold(keys)
  repeated<-duplicated(keys)|duplicated(keys,fromLast=TRUE)
  if(!any(repeated))return(representatives)
  groups<-split(which(repeated),paste0("key:",keys[repeated]))
  for(i in seq_along(groups)){
    if((i-1L)%%1000L==0L&&cancelled())read_stop("cancelled","Categorical assessment cancelled")
    positions<-groups[[i]];candidates<-positions[eligible[positions]]
    if(!length(candidates))next
    top<-candidates[counts[candidates]==max(counts[candidates])]
    if(length(top)==1L)representatives[positions]<-top
  }
  representatives
}

category_comparison_records <- function(values,index,counts,examples,basis) {
  lapply(utils::head(unique(values),5L),function(value){
    position<-get0(paste0("key:",value),envir=index,inherits=FALSE)
    list(value=value,count=if(is.null(position))0L else counts[[position]],basis=basis,
      example_rows=if(is.null(position))list() else as.list(examples[[position]]))
  })
}

# Indexed one-word extensions, not pairwise edit distance. Stage II/III and text
# codes are never merged. At most five original comparison labels are retained.
category_similarity_index <- function(reference) {
  keys<-category_fold(category_space(reference))
  category_reference_index(keys)
}

category_similar_labels <- function(value,reference,index) {
  key<-category_fold(category_space(value));tokens<-strsplit(key," ",fixed=TRUE)[[1]]
  if(length(tokens)<2L)return(character())
  bases<-c(paste(tokens[-length(tokens)],collapse=" "),paste(tokens[-1L],collapse=" "))
  removed<-c(utils::tail(tokens,1L),tokens[[1L]])
  candidates<-character()
  for(i in seq_along(bases))if(nchar(bases[[i]])>=6L&&grepl("[a-z]",bases[[i]])&&
    grepl("^[a-z]{2,}$",removed[[i]])){
    found<-get0(paste0("key:",bases[[i]]),envir=index,inherits=FALSE)
    if(length(found))candidates<-c(candidates,reference[utils::head(found,5L)])
  }
  utils::head(unique(candidates),5L)
}

category_record_diagnostics <- function(r) {
  if(!is.null(r$diagnostics))return(as.character(unlist(r$diagnostics,use.names=FALSE)))
  # Older inventory records retain boolean evidence; do not rerun their checks.
  if(!identical(r$classification,"not_assessed"))return(character())
  if(isTRUE(r$case_diagnostic)&&isTRUE(r$whitespace_diagnostic))"case_whitespace_variant" else
    if(isTRUE(r$case_diagnostic))"case_variant" else if(isTRUE(r$whitespace_diagnostic))"whitespace_variant" else character()
}

category_record_label <- function(r) {
  if(isTRUE(r$comparison_only))return("Comparison value")
  diagnostics<-category_record_diagnostics(r)
  labels<-unname(category_diagnostic_labels()[diagnostics])
  if(length(labels)&&identical(r$classification,"not_assessed"))return(paste(labels,collapse="; "))
  paste(unique(c(unname(category_labels()[r$classification]),labels)),collapse="; ")
}
