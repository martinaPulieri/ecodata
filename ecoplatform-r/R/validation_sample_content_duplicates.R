# Every non-ID source column is accounted for once: context or remaining content.
validate_sample_content_comparison <- function(comparison,schema) {
  if(!identical(comparison$content_mode,"all_remaining"))stop("Select automatic remaining content")
  width<-length(schema$headers)
  columns<-comparison$columns
  if(!is.list(columns)||is.null(names(columns))||anyDuplicated(names(columns)))stop("Invalid sample context columns")
  columns$values<-NULL # Derived on the server, never accepted from a hidden selector.
  columns<-lapply(columns,record_id_positions,width=width)
  ids<-record_id_positions(comparison$record_id_columns,width)
  context<-unlist(columns,use.names=FALSE)
  if(length(intersect(ids,context)))stop("Administrative IDs cannot also identify sample context or replicas")
  remaining<-setdiff(seq_len(width)-1L,c(context,ids))
  if(!length(remaining))stop("No remaining content columns; review context and ID mappings")
  comparison$columns<-columns;comparison$columns$values<-remaining
  # Reuse the common field/replica/unit/coordinate contract. Automatic content
  # headers are not taxon declarations and may be blank or repeated by position.
  empty<-as.data.frame(stats::setNames(rep(list(character()),width),as.character(seq_len(width))))
  comparison<-validate_wide_abundance(comparison,empty,headers=as.character(seq_len(width)))
  comparison$record_id_columns<-ids
  comparison
}

find_sample_content_duplicates <- function(data,comparison,cancelled=function()FALSE) {
  if(!is.data.frame(data)||any(!vapply(data,function(v)is.character(v)&&!anyNA(v),logical(1))))stop("Sample comparisons require non-NA decoded character columns")
  comparison<-validate_sample_content_comparison(comparison,list(headers=names(data)))
  markers<-as.character(unlist(comparison$missing_markers,use.names=FALSE))
  contract_texts(markers,"sample missing markers",TRUE)
  if(cancelled())read_stop("cancelled","Sample content comparison cancelled")
  if(!nrow(data))return(list(matches=list(),conflicts=list(),insufficient=integer(),
    summary=empty_scientific_duplicate_summary(),match_precisions=character(),
    conflict_precisions=character(),incomplete_rows=integer()))
  if(scientific_missing(comparison$constant_crs,markers))comparison$constant_crs<-""
  content<-comparison$columns$values
  any_value<-rep(FALSE,nrow(data));incomplete<-rep(FALSE,nrow(data));analysis<-data
  for(p in content){
    if(cancelled())read_stop("cancelled","Sample content comparison cancelled")
    missing<-scientific_missing(data[[p+1L]],markers)
    any_value<-any_value|!missing;incomplete<-incomplete|missing
    # Injective tags let the shared exact-string engine compare recorded blanks
    # literally without confusing them with missing essential context.
    analysis[[p+1L]]<-paste0("recorded:",data[[p+1L]])
  }
  context<-unlist(comparison$columns[setdiff(names(comparison$columns),"values")],use.names=FALSE)
  for(p in context)analysis[[p+1L]][scientific_missing(data[[p+1L]],markers)]<-""
  # All-empty content is insufficient, even when sample identity is complete.
  present_position<-ncol(analysis)
  analysis[[present_position+1L]]<-ifelse(any_value,"present","")
  comparison$columns$context<-c(comparison$columns$context,present_position)
  names(analysis)<-as.character(seq_len(ncol(analysis)))
  comparison$missing_markers<-list()
  result<-find_wide_abundance_duplicates(analysis,comparison,cancelled)
  result$incomplete_rows<-which(incomplete)
  result
}
