unit_vocabulary_source <- function(mapping){
  source<-mapping$source;source$binding<-NULL;source$resource_sha256<-NULL
  source
}

unit_vocabulary_signature <- function(mapping){
  hash_text(json_text(list(table=mapping$table,reading_hash=mapping$reading_hash,
    values=mapping$value_columns,source=unit_vocabulary_source(mapping),scope=mapping$scope)))
}

unit_header_present <- function(mapping){
  s<-mapping$source
  s$kind!="header"||is.null(s$expression)||!nzchar(s$expression)||
    all(vapply(mapping$value_columns,function(r)grepl(s$expression,r$original_header,fixed=TRUE),logical(1)))
}

# Resolve a declaration across its full scope without the five-row UI limit.
# Column/dictionary sources are vectorised; inline values retain their qualifiers.
unit_vocabulary_evidence <- function(table,mapping,metadata_sources){
  rows<-unit_scope_rows(table,mapping);s<-mapping$source
  ps<-vapply(mapping$value_columns,`[[`,numeric(1),"position")
  status<-rep("available",length(rows));expr<-rep("",length(rows))
  if(mapping$confirmation$state=="stale"||!unit_source_complete(s)||!unit_header_present(mapping))status[]<-"not_evaluated"
  else if(s$kind=="unknown")status[]<-"unknown"
  else if(s$kind=="dimensionless")status[]<-"dimensionless"
  else if(s$kind=="column")expr<-table$data[[s$position+1L]][rows]
  else if(s$kind%in%c("header","manual")||(s$kind=="metadata"&&is.null(s$table_id)))expr[]<-s$expression
  else if(s$kind=="metadata"){
    linked<-unit_linked_table(s,metadata_sources)
    if(s$row>nrow(linked$data))status[]<-"not_evaluated" else expr[]<-linked$data[[s$unit_position+1L]][s$row]
  }else if(s$kind=="lookup"){
    linked<-unit_linked_table(s,metadata_sources);keys<-linked$data[[s$key_position+1L]]
    codes<-table$data[[s$position+1L]][rows];indices<-match(codes,keys)
    duplicates<-unique(keys[duplicated(keys)])
    status[is.na(indices)|!nzchar(trimws(codes))]<-"missing"
    status[codes%in%duplicates&nzchar(trimws(codes))]<-"ambiguous"
    keep<-status=="available";expr[keep]<-linked$data[[s$unit_position+1L]][indices[keep]]
  }else if(s$kind=="value"){
    rr<-rep(rows,times=length(ps));pp<-rep(ps,each=length(rows))
    original<-unlist(lapply(ps,function(p)table$data[[p+1L]][rows]),use.names=FALSE)
    parts<-lapply(original,unit_inline_parts)
    return(data.frame(row=rr,value_position=pp,expression=vapply(parts,`[[`,character(1),"unit_expression"),
      source_status=vapply(parts,`[[`,character(1),"status"),stringsAsFactors=FALSE))
  }
  status[status=="available"&!nzchar(trimws(expr))]<-"missing"
  data.frame(row=rep(rows,times=length(ps)),value_position=rep(ps,each=length(rows)),
    expression=rep(expr,times=length(ps)),source_status=rep(status,times=length(ps)),stringsAsFactors=FALSE)
}

check_unit_vocabulary <- function(table,mapping,metadata_sources=list(),decisions=list(),catalogue=qudt_catalogue(),cancelled=function()FALSE){
  if(!unit_mapping_matches(table,mapping))stop("Unit vocabulary context changed")
  facts<-unit_vocabulary_evidence(table,mapping,metadata_sources)
  keys<-unique(facts[,c("expression","source_status"),drop=FALSE])
  expressions<-lapply(seq_len(nrow(keys)),function(i){
    if(cancelled())read_stop("cancelled","QUDT comparison cancelled")
    expression<-keys$expression[[i]];state<-keys$source_status[[i]]
    result<-if(state=="available")match_qudt_unit(expression,catalogue) else
      list(expression=expression,status=if(state%in%c("missing","unknown"))"missing" else "not_checked",
        method="none",candidates=character(),suggestions=character(),deprecated=FALSE)
    result$source_status<-state
    result$rows<-length(unique(facts$row[facts$expression==expression&facts$source_status==state]))
    result$classification<-result$status
    if(state=="dimensionless")result$classification<-"declared_dimensionless"
    result
  })
  if(length(decisions)){
    decision_expressions<-vapply(decisions,function(d)scalar_text(d$expression,"review expression",empty=TRUE),character(1))
    if(anyDuplicated(decision_expressions))stop("Duplicate vocabulary decisions")
    for(d in decisions){
      index<-which(vapply(expressions,function(r)identical(r$expression,d$expression)&&r$source_status=="available",logical(1)))
      if(length(index)!=1L)stop("Unit vocabulary source changed; review this expression again")
      action<-contract_enum(d$action,c("select","custom","unresolved"),"vocabulary decision")
      if(action=="select"){
        scalar_text(d$uri,"QUDT identifier")
        if(!d$uri%in%catalogue$units$uri)stop("Selected unit is absent from the bundled QUDT catalogue")
      }
      if(action=="custom")scalar_text(d$description,"custom unit description")
      r<-expressions[[index]]
      r$classification<-switch(action,select="listed",custom="custom",unresolved="unresolved")
      if(action=="select"){r$selected_uri<-d$uri;r$deprecated<-qudt_unit_rows(d$uri,catalogue)$deprecated}
      expressions[[index]]<-r
    }
  }
  list(contract_version="unit-vocabulary-review-1.0",state=if(mapping$confirmation$state=="stale")"stale" else "current",
    source_signature=unit_vocabulary_signature(mapping),catalogue=catalogue$manifest,
    expressions=expressions,decisions=decisions,coverage=list(rows=length(unique(facts$row)),complete=TRUE),
    consistency_checked=FALSE,values_converted=FALSE)
}

unit_vocabulary_decisions <- function(mapping){
  r<-mapping$vocabulary_review
  if(is.null(r)||!identical(r$state,"current")||!identical(r$source_signature,unit_vocabulary_signature(mapping)))return(list())
  r$decisions
}

# Carry only existing custom declarations on unchanged source evidence. This
# projects provenance and scope; it does not call QUDT or retain a selected match.
project_unit_custom_annotations <- function(table,original,projected,metadata_sources=list()){
  if(is.null(original)||!unit_mapping_matches(table,original)||
     !contract_equal(unit_vocabulary_source(original),unit_vocabulary_source(projected))||
     !contract_equal(original$scope,projected$scope)||
     !all(vapply(projected$value_columns,function(ref)any(vapply(original$value_columns,function(old)contract_equal(ref,old),logical(1))),logical(1))))return(NULL)
  decisions<-Filter(function(d)identical(d$action,"custom"),unit_vocabulary_decisions(original))
  if(!length(decisions))return(NULL)
  facts<-unit_vocabulary_evidence(table,projected,metadata_sources)
  available<-unique(facts$expression[facts$source_status=="available"])
  decisions<-Filter(function(d)d$expression%in%available,decisions)
  if(!length(decisions))return(NULL)
  list(contract_version="unit-vocabulary-review-1.0",state="current",source_signature=unit_vocabulary_signature(projected),
    decisions=decisions,catalogue=original$vocabulary_review$catalogue)
}

# Only unchanged declarations may inherit decisions when a shared field set is
# projected onto a subset. Never transfer decisions onto edited source evidence.
project_unit_vocabulary_review <- function(table,original,projected,metadata_sources=list()){
  valid<-unit_mapping_matches(table,original)&&contract_equal(unit_vocabulary_source(original),unit_vocabulary_source(projected))&&
    contract_equal(original$scope,projected$scope)&&
    all(vapply(projected$value_columns,function(ref)any(vapply(original$value_columns,function(old)contract_equal(ref,old),logical(1))),logical(1)))
  decisions<-if(valid)unit_vocabulary_decisions(original) else list()
  facts<-unit_vocabulary_evidence(table,projected,metadata_sources)
  available<-unique(facts$expression[facts$source_status=="available"])
  decisions<-Filter(function(d)d$expression%in%available,decisions)
  check_unit_vocabulary(table,projected,metadata_sources,decisions)
}

unit_source_discrepancies <- function(table,mappings,metadata_sources=list()){
  empty<-list(count=0L,rows=integer(),examples=list(),complete=TRUE)
  if(length(mappings)<2L)return(empty)
  facts<-do.call(rbind,lapply(mappings,function(m)unit_vocabulary_evidence(table,m,metadata_sources)))
  if(!nrow(facts))return(empty)
  groups<-split(seq_len(nrow(facts)),paste(facts$row,facts$value_position,sep=":"))
  conflicts<-Filter(Negate(is.null),lapply(groups,function(indices){
    f<-facts[indices,,drop=FALSE];expressions<-unique(f$expression[f$source_status=="available"])
    if(length(expressions)>1L||(length(expressions)&&"dimensionless"%in%f$source_status))
      list(row=f$row[[1]],value_position=f$value_position[[1]],expressions=as.list(expressions)) else NULL
  }))
  if(!length(conflicts))return(empty)
  list(count=length(conflicts),rows=sort(unique(vapply(conflicts,`[[`,numeric(1),"row"))),
    examples=utils::head(conflicts,20L),complete=TRUE)
}
