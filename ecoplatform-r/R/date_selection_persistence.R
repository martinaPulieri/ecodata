# Save only explicit events matched to exact executable declarations.
date_confirmation_stage <- function(stage) {
  if(!is.list(stage)||!setequal(names(stage),c("confirmed","confirmed_at","binding_stamp"))||
     anyDuplicated(names(stage))||!identical(stage$confirmed,TRUE))stop("Invalid date confirmation stage")
  scalar_text(stage$confirmed_at,"confirmation time");scalar_text(stage$binding_stamp,"confirmation binding")
  if(!grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}([.][0-9]+)?Z$",stage$confirmed_at)||
     is.na(strptime(stage$confirmed_at,"%Y-%m-%dT%H:%M:%OSZ",tz="UTC"))||
     !grepl("^[0-9a-f]{64}$",stage$binding_stamp))stop("Invalid date confirmation time or binding")
  contract_copy(stage)
}

date_mapping_signature <- function(mapping) {
  binding<-list(table=mapping$table,columns=mapping$columns,pattern_id=mapping$declared_pattern)
  if(!is.null(mapping$century_policy))binding$century_policy<-mapping$century_policy
  hash_text(json_text(binding))
}

date_confirmation_records <- function(confirmations,mappings,request,actor_id,resources) {
  if(is.null(confirmations))return(list()) # Legacy/programmatic calls do not invent UI events.
  if(!is.list(confirmations)||!identical(confirmations$contract_version,"date-session-confirmations-1.0")||
     !identical(confirmations$base_config_id,request$config_id)||!identical(confirmations$base_config_hash,request$config_hash)||
     !contract_equal(confirmations$workspace_revision,request$workspace_revision)||!identical(confirmations$actor_id,actor_id))
    stop("Date confirmation context or actor mismatch")
  scalar_text(confirmations$request_id,"confirmation request_id")
  entries<-confirmations$entries
  if(!is.list(entries)||length(entries)!=length(mappings))stop("Date confirmations must cover every selected mapping")
  for(e in entries)if(!is.list(e)||!setequal(names(e),c("table_id","columns","pattern_id","column_confirmation","format_confirmation"))||
    anyDuplicated(names(e)))stop("Invalid date confirmation entry")
  lapply(mappings,function(m){
    positions<-lapply(m$columns,`[[`,"position")
    found<-Filter(function(e)identical(e$table_id,m$table$table_id)&&identical(e$pattern_id,m$declared_pattern)&&
      contract_equal(e$columns,positions),entries)
    if(length(found)!=1L)stop("Date confirmation does not match the selected columns and format")
    e<-found[[1]]
    contract_copy(list(contract_version="date-confirmation-1.0",mapping_id=m$mapping_id,
      mapping_signature=date_mapping_signature(m),table=m$table,columns=m$columns,pattern_id=m$declared_pattern,
      pattern_catalogue_version="date-patterns-1.3",resource_sha256=resources$sha256[[match(m$table$resource_id,resources$resource_id)]],
      base_config_id=request$config_id,base_config_hash=request$config_hash,workspace_revision=request$workspace_revision,
      request_id=confirmations$request_id,actor_id=actor_id,
      column_confirmation=date_confirmation_stage(e$column_confirmation),format_confirmation=date_confirmation_stage(e$format_confirmation)))
  })
}

date_selection_snapshot <- function(previous,retained,mappings,receipts) {
  retained_ids<-vapply(retained,`[[`,character(1),"mapping_id")
  kept_ids<-as.character(unlist(previous$mapping_ids,use.names=FALSE))
  kept_ids<-kept_ids[kept_ids%in%retained_ids]
  kept_receipts<-Filter(function(r){
    i<-match(r$mapping_id,retained_ids)
    identical(r$contract_version,"date-confirmation-1.0")&&length(i)==1L&&!is.na(i)&&
      r$mapping_id%in%kept_ids&&identical(r$mapping_signature,date_mapping_signature(retained[[i]]))
  },previous$confirmations)
  list(contract_version="date-selection-1.0",
    mapping_ids=as.list(unique(c(kept_ids,vapply(mappings,`[[`,character(1),"mapping_id")))),
    confirmations=unname(c(as.list(kept_receipts),receipts)))
}
