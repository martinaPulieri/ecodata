unit_linked_table <- function(source,tables) {
  found<-Filter(function(t)identical(t$table_id,source$table_id),tables)
  if(length(found)!=1L||found[[1]]$status!="complete")stop("Unit metadata/dictionary context is unavailable")
  t<-found[[1]]
  if(!is.null(source$binding)&&(!contract_equal(source$binding$table,t$schema)||
    !identical(source$binding$reading_hash,duplicate_reading_hash(t))))stop("Unit metadata/dictionary context changed")
  column_contract(t$schema,source$unit_position)
  if(source$kind=="lookup")column_contract(t$schema,source$key_position)
  t
}

unit_source_at <- function(table,row,column,mapping,metadata_sources) {
  s<-mapping$source;original<-table$data[[column+1L]][[row]]
  out<-list(mapping_id=mapping$mapping_id,kind=s$kind,unit_expression="",status="available",
    original_value=original,value_expression=original,reference=s$reference,
    review_state=mapping$confirmation$state)
  if(mapping$confirmation$state=="stale"){out$status<-"not_evaluated";return(out)}
  if(!unit_source_complete(s)){out$status<-"not_evaluated";return(out)}
  if(s$kind=="unknown"){out$status<-"unknown";return(out)}
  if(s$kind=="dimensionless"){out$status<-"dimensionless";return(out)}
  if(s$kind%in%c("header","manual","metadata"))out$unit_expression<-s$expression
  if(s$kind=="column"){
    out$unit_expression<-table$data[[s$position+1L]][[row]]
    out$unit_column<-column_contract(table$schema,s$position);out$source_record_id<-table$record_ids[[row]]
  }
  if(s$kind=="value"){
    parts<-unit_inline_parts(original);out$unit_expression<-parts$unit_expression
    out$value_expression<-parts$value_expression;out$qualifier<-parts$qualifier;out$status<-parts$status
  }
  if(s$kind%in%c("lookup","metadata")&&!is.null(s$table_id)){
    linked<-unit_linked_table(s,metadata_sources)
    if(s$kind=="metadata"){
      if(s$row>nrow(linked$data)){
        if(mapping$confirmation$state=="confirmed")stop("Metadata row locator is outside the registered table")
        out$status<-"not_evaluated";return(out)
      }
      indices<-s$row
    }else {
      code<-table$data[[s$position+1L]][[row]];out$original_code<-code
      indices<-if(nzchar(trimws(code)))which(linked$data[[s$key_position+1L]]==code) else integer()
    }
    out$source_table<-linked$schema
    out$source_record_ids<-as.list(linked$record_ids[indices])
    if(length(indices)!=1L){out$status<-if(length(indices))"ambiguous" else "missing";out$unit_expression<-"";return(out)}
    out$unit_expression<-linked$data[[s$unit_position+1L]][[indices]]
  }
  if(is.null(out$unit_expression))out$unit_expression<-""
  if(out$status=="available"&&!nzchar(trimws(out$unit_expression)))out$status<-"missing"
  out
}

#' Resolve recorded unit evidence without semantic consistency checks
#' @param table Readable table with original text and row identities.
#' @param mappings Unit-source associations for this exact table.
#' @param metadata_sources Readable registered dictionary/metadata tables.
#' @param row_selection Optional one-based data-row positions for a bounded preview.
#' @return One row per applicable row/value-field, all evidence and explicit coverage.
#' @export
resolve_unit_sources <- function(table,mappings,metadata_sources=list(),row_selection=NULL) {
  if(any(!vapply(mappings,function(m)unit_mapping_matches(table,m),logical(1))))stop("Unit mapping context changed")
  n<-nrow(table$data)
  rows<-if(is.null(row_selection))seq_len(n) else row_selection
  if(!is.numeric(rows)||anyNA(rows)||any(rows!=floor(rows))||any(rows<1|rows>n)||anyDuplicated(rows))stop("Invalid unit preview rows")
  positions<-sort(unique(unlist(lapply(mappings,function(m)vapply(m$value_columns,`[[`,numeric(1),"position")),use.names=FALSE)))
  records<-list();evidence<-list();population<-0L
  scopes<-lapply(mappings,function(m)unit_scope_rows(table,m))
  for(position in positions){
    eligible<-which(vapply(mappings,function(m)position%in%vapply(m$value_columns,`[[`,numeric(1),"position"),logical(1)))
    applicable<-sort(unique(unlist(scopes[eligible],use.names=FALSE)));population<-population+length(applicable)
    for(row in intersect(rows,applicable)){
      active<-eligible[vapply(scopes[eligible],function(s)row%in%s,logical(1))]
      facts<-lapply(mappings[active],function(m)unit_source_at(table,row,position,m,metadata_sources))
      states<-vapply(facts,`[[`,character(1),"status")
      units<-unique(vapply(Filter(function(f)f$status=="available",facts),`[[`,character(1),"unit_expression"))
      status<-if(length(units)>1L||length(units)&&"dimensionless"%in%states)"conflicting" else
        if("ambiguous"%in%states)"ambiguous" else if("available"%in%states)"available" else
        if("dimensionless"%in%states)"dimensionless" else if("missing"%in%states)"missing" else
        if("unknown"%in%states)"unknown" else "not_evaluated"
      records[[length(records)+1L]]<-data.frame(row_number=row,record_id=table$record_ids[[row]],value_position=position,
        original_header=table$schema$headers[[position+1]],original_value=table$data[[position+1]][[row]],
        unit_expression=paste(units,collapse=" | "),status=status,stringsAsFactors=FALSE,check.names=FALSE)
      evidence[[length(evidence)+1L]]<-facts
    }
  }
  result<-if(length(records))do.call(rbind,records) else data.frame(row_number=integer(),record_id=character(),value_position=numeric(),
    original_header=character(),original_value=character(),unit_expression=character(),status=character(),stringsAsFactors=FALSE)
  list(records=result,evidence=evidence,coverage=list(population=population,evaluated=nrow(result),complete=is.null(row_selection),
    counts=as.list(table(factor(result$status,levels=c("available","missing","ambiguous","conflicting","unknown","dimensionless","not_evaluated"))))),
    consistency_checked=FALSE,values_converted=FALSE)
}
