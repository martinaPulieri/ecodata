# The derived configuration preserves old declarations. Only approved exact
# cells acquire a canonical declaration; no field-wide order is inferred.
cleaning_date_configuration<-function(payload,preview,derived,actor_id) {
  old_ids<-as.character(unlist(preview$resources$resource_id))
  # preparation resources are records, rather than a manifest data frame.
  if(!length(old_ids))old_ids<-vapply(preview$resources,`[[`,character(1),"resource_id")
  remap<-function(id){if(startsWith(id,"descriptor-date:"))return(paste0("descriptor-date:",remap(substring(id,17L))));for(i in seq_along(old_ids))if(identical(id,old_ids[i])||startsWith(id,paste0(old_ids[i],":")))return(paste0(derived$resource_id[i],substring(id,nchar(old_ids[i])+1L)));id}
  cells<-lapply(seq_len(nrow(preview$changes)),function(i){r<-preview$changes[i,,drop=FALSE];list(table_id=remap(preview$table_id),mapping_id=remap(r$mapping_id),
    column_position=as.integer(r$column_position),row_number=as.integer(r$row_number),cleaned_value=r$cleaned_value,actor_id=actor_id,rule_version=preview$rule_version,
    pattern_id=if(is.null(r$target_pattern))"ymd-dash" else r$target_pattern)})
  if(is.null(payload$metadata))payload$metadata<-list()
  previous<-payload$metadata$date_cleaning$cells
  payload$metadata$date_cleaning<-list(rule_version=preview$rule_version,cells=c(previous,cells))
  payload
}

cleaning_date_override_index<-function(configuration,mapping) {
  index<-new.env(parent=emptyenv(),hash=TRUE)
  for(cell in configuration$metadata$date_cleaning$cells)if(identical(cell$table_id,mapping$table$table_id)&&
    identical(cell$mapping_id,mapping$mapping_id)&&setequal(names(mapping$columns),"value")&&cell$column_position==mapping$columns$value$position)
    assign(as.character(cell$row_number),cell,envir=index)
  index
}

cleaning_date_reason<-function(pattern_id="ymd-dash")if(pattern_id=="ymd-dash")"Approved exact cleaned cell: simple-date-formats-1.0 canonical YYYY-MM-DD" else
  "Approved exact cleaned cell: date-time-cleaning-2.0 canonical timestamp-preserved"

cleaning_approved_record_pattern<-function(record) {
  for(id in c("ymd-dash","timestamp-preserved"))if(identical(record$reason,cleaning_date_reason(id))&&length(record$candidates)==1L&&identical(record$candidates[[1]]$pattern_id,id))return(id)
  NULL
}

cleaning_date_row_approved<-function(row,values,index) {
  !is.null(cleaning_date_row_pattern(row,values,index))
}

cleaning_date_row_pattern<-function(row,values,index) {
  key<-as.character(row)
  if(!exists(key,envir=index,inherits=FALSE))return(NULL)
  cell<-get(key,envir=index)
  if(!identical(values$value,cell$cleaned_value))return(NULL)
  a<-cleaning_datetime_value(values$value)
  id<-if(is.null(cell$pattern_id))"ymd-dash" else cell$pattern_id
  if(identical(a$canonical_value,values$value)&&identical(a$pattern_id,id))id else NULL
}
