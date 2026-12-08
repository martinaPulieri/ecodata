user_duplicate_settings <- function(cfg) cfg$metadata$user_duplicate_comparisons

user_duplicate_draft_metadata <- function(cfg,draft,actor_id) {
  if(is.null(draft))return(cfg$metadata)
  request<-draft$request
  if(!identical(request$config_id,cfg$config_id)||!identical(request$config_hash,cfg$context_hash))
    stop("Duplicate comparison configuration changed; prepare again")
  scalar_text(actor_id,"actor_id")
  if(!is.list(draft$tables)||!length(draft$tables))stop("Add at least one duplicate comparison")
  ids<-vapply(draft$tables,`[[`,character(1),"table_id")
  if(anyDuplicated(ids))stop("Duplicate comparison table definitions")
  tables<-lapply(draft$tables,function(item){
    t<-find_prepared_table(request$preparation,item$table_id)
    if(is.null(t)||t$status!="complete"||is.null(t$schema)||isTRUE(t$settings_pending)||
      clarification_parser_pending(cfg,t$resource_id))stop("Confirm readable table settings before duplicate comparison")
    if(!length(item$comparisons))stop("Add at least one duplicate comparison")
    comparisons<-lapply(item$comparisons,validate_user_duplicate,width=length(t$schema$headers))
    if(anyDuplicated(vapply(comparisons,`[[`,character(1),"comparison_id")))stop("Comparison IDs must be unique within a table")
    if(anyDuplicated(vapply(comparisons,`[[`,character(1),"name")))stop("Comparison names must be unique within a table")
    resource<-Filter(function(r)identical(r$resource_id,t$resource_id),request$preparation$resources)
    if(length(resource)!=1L||!isTRUE(resource[[1]]$integrity_ok))stop("Duplicate comparison source integrity failed")
    list(table=t$schema,reading_hash=scientific_reading_hash(t),source_sha256=resource[[1]]$sha256,
      comparisons=comparisons)
  })
  metadata<-cfg$metadata
  replace<-if(is.null(draft$replace_table_ids))ids else draft$replace_table_ids
  contract_texts(replace,"replacement comparison tables")
  if(any(!ids%in%replace))stop("Comparison tables are outside the replacement scope")
  retained<-Filter(function(t)!t$table$table_id%in%replace,user_duplicate_settings(cfg)$tables)
  metadata$user_duplicate_comparisons<-list(contract_version="user-duplicate-comparisons-1.0",
    tables=c(retained,tables),actor_id=actor_id,confirmed_at=utc_now())
  metadata
}

save_user_duplicate_declarations <- function(repo,request,tables,actor_id) {
  cfg<-clarification_context(repo,request)
  metadata<-user_duplicate_draft_metadata(cfg,list(request=request,tables=tables),actor_id)
  actual<-read_validation_tables(repo,cfg$version_id,cfg$config_id,max_rows=1L,
    expected_workspace_revision=request$workspace_revision)
  for(item in metadata$user_duplicate_comparisons$tables){
    t<-find_prepared_table(actual,item$table$table_id)
    if(is.null(t)||!contract_equal(item$table,t$schema)||!identical(item$reading_hash,scientific_reading_hash(t)))
      stop("Duplicate comparison table changed; prepare again")
  }
  save_configuration(repo,cfg$version_id,parsers=cfg$parsers,metadata=metadata,schema=cfg$schema,
    expected_revision=cfg$revision,actor_id=actor_id,expected_workspace_revision=request$workspace_revision)
}
