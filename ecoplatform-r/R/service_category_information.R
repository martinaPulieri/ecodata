category_mappings <- function(cfg) {
  out<-cfg$metadata$category_information$mappings
  if(is.null(out))list() else out
}

#' Declare a categorical source column and optional exact dictionary
#' @param table Completely read table from read_validation_tables().
#' @param position Zero-based source column position.
#' @param dictionary NULL for inventory-only, or new_category_dictionary().
#' @param vocabulary Optional EcoPortal selection and availability receipt.
#' @param consistency Optional selected consistency checks; NULL retains legacy defaults.
#' @return Source-bound positional declaration, never an inferred semantic type.
#' @export
new_category_mapping <- function(table,position,dictionary=NULL,vocabulary=NULL,consistency=NULL) {
  if(!identical(table$status,"complete")||is.null(table$schema))stop("Select a completely readable table")
  validate_table_contract(table$schema);validate_category_dictionary(dictionary)
  ref<-column_contract(table$schema,position)
  if(!is.null(vocabulary))validate_category_vocabulary(vocabulary,dictionary)
  result<-list(contract_version="category-mapping-1.0",table=table$schema,column=ref,
    mapping_id=paste0(table$table_id,":category:",position),reading_hash=duplicate_reading_hash(table),
    dictionary=dictionary,state="confirmed")
  if(!is.null(vocabulary))result$vocabulary<-vocabulary
  if(!is.null(consistency))result$consistency<-as.list(category_consistency(consistency))
  contract_copy(result)
}

category_mapping_matches <- function(table,mapping) {
  !is.null(table$schema)&&contract_equal(table$schema,mapping$table)&&
    identical(duplicate_reading_hash(table),mapping$reading_hash)
}

#' Save categorical declarations without running validation
#' @param repo Open repository.
#' @param version_id Active source version.
#' @param mappings List of new_category_mapping() declarations.
#' @param expected_revision Exact latest configuration revision.
#' @param actor_id Explicit operator label.
#' @param replace_table_ids Optional tables whose declarations are replaced.
#' @return New immutable configuration. Other tables/settings are retained.
#' @export
save_category_information <- function(repo,version_id,mappings,expected_revision,actor_id,replace_table_ids=character()) {
  cfg<-get_configuration(repo,utils::tail(list_configurations(repo,version_id)$config_id,1))
  if(cfg$revision!=expected_revision)stop("stale categorical configuration; reload before saving")
  prep<-read_validation_tables(repo,version_id,cfg$config_id)
  if(!isTRUE(verify_input(repo,version_id)$ok))stop("Categorical source integrity failed")
  checked<-lapply(mappings,function(m){
    t<-find_prepared_table(prep,m$table$table_id)
    if(is.null(t)||!category_mapping_matches(t,m)||isTRUE(t$settings_pending)||
      clarification_parser_pending(cfg,t$resource_id))stop("Categorical source context changed or reading is unconfirmed")
    rebuilt<-new_category_mapping(t,m$column$position,m$dictionary,m$vocabulary,m$consistency)
    if(!contract_equal(m[names(rebuilt)],rebuilt))stop("Categorical declaration changed; review again")
    m$actor_id<-actor_id;m$saved_at<-utc_now();m
  })
  keys<-vapply(checked,`[[`,character(1),"mapping_id")
  if(anyDuplicated(keys))stop("Duplicate categorical declarations")
  for(id in replace_table_ids)if(is.null(find_prepared_table(prep,id)))stop("Unknown replacement table")
  retained<-Filter(function(m)!m$mapping_id%in%keys&&!m$table$table_id%in%replace_table_ids,category_mappings(cfg))
  metadata<-cfg$metadata
  metadata$category_information<-list(contract_version="category-information-1.0",mappings=c(retained,checked))
  save_configuration(repo,version_id,parsers=cfg$parsers,metadata=metadata,schema=cfg$schema,
    expected_revision=expected_revision,actor_id=actor_id,expected_workspace_revision=prep$workspace_revision)
}

validate_category_vocabulary <- function(vocabulary,dictionary) {
  contract_fields(vocabulary,c("provider","acronym","status","reason",
    if(!is.null(vocabulary$scope))"scope"),"controlled vocabulary")
  contract_enum(vocabulary$provider,"EcoPortal","vocabulary provider")
  contract_enum(vocabulary$status,c("available","not_configured","unavailable"),"vocabulary availability")
  scalar_text(vocabulary$reason,"vocabulary availability reason")
  scalar_text(vocabulary$acronym,"EcoPortal acronym",empty=TRUE)
  if(nzchar(vocabulary$acronym))ecoportal_acronym(vocabulary$acronym)
  if(!is.null(vocabulary$scope))ecoportal_scope(vocabulary$acronym,vocabulary$scope)
  if(vocabulary$status=="available"){
    if(identical(vocabulary$acronym,"TRAITS_THES")||identical(vocabulary$scope,"life_stage"))
      stop("TRAITS_THES concept scope has not been verified")
    if(is.null(dictionary)||!identical(dictionary$reference$provider,"EcoPortal")||
      !identical(dictionary$reference$acronym,vocabulary$acronym))stop("Controlled vocabulary snapshot mismatch")
  } else if(!is.null(dictionary))stop("Unavailable vocabulary cannot certify a dictionary")
  invisible(vocabulary)
}

# Build metadata only; Run combines it with the other selected checks in one
# configuration revision. The preparation and source context are server-owned.
category_draft_metadata <- function(repo,cfg,draft,actor_id) {
  if(is.null(draft))return(cfg$metadata)
  if(!identical(draft$config_id,cfg$config_id)||!identical(draft$config_hash,cfg$context_hash))
    stop("Categorical source context changed; review its columns again")
  validate_cached_information(repo,draft$preparation,cfg$version_id,cfg$config_id,draft$workspace_revision)
  if(!length(draft$declarations))stop("Select a categorical column")
  mappings<-lapply(draft$declarations,function(d){
    t<-find_prepared_table(draft$preparation,d$table_id)
    if(is.null(t)||t$status!="complete"||isTRUE(t$settings_pending)||
      clarification_parser_pending(cfg,t$resource_id))stop("Categorical table is not prepared or reading settings are unconfirmed")
    column_contract(t$schema,d$position)
    mode<-contract_enum(d$mode,c("none","controlled"),"categorical membership")
    dictionary<-NULL;vocabulary<-NULL
    if(mode=="controlled"){
      acronym<-if(is.null(d$acronym))"" else d$acronym
      scalar_text(acronym,"EcoPortal acronym",empty=TRUE)
      scope<-if(is.null(d$scope))"all" else ecoportal_scope(acronym,d$scope)
      if(nzchar(acronym)){
        response<-ecoportal_dictionary(acronym,scope=scope)
      } else {
        response<-ecoportal_catalogue()
        if(response$status=="available")stop("Select a controlled vocabulary")
      }
      dictionary<-response$dictionary
      vocabulary<-list(provider="EcoPortal",acronym=acronym,status=response$status,reason=response$reason)
      if(!is.null(d$scope))vocabulary$scope<-scope
    }
    m<-new_category_mapping(t,d$position,dictionary,vocabulary,d$consistency)
    m$actor_id<-actor_id;m$saved_at<-utc_now();m
  })
  keys<-vapply(mappings,`[[`,character(1),"mapping_id")
  if(anyDuplicated(keys))stop("A categorical column cannot be selected twice")
  retained<-Filter(function(m)!m$mapping_id%in%keys,category_mappings(cfg))
  metadata<-cfg$metadata
  metadata$category_information<-list(contract_version="category-information-1.0",mappings=c(retained,mappings))
  metadata
}

inherit_category_information <- function(payload,previous) {
  if(is.null(payload$metadata$category_information))payload$metadata$category_information<-previous$metadata$category_information
  mappings<-payload$metadata$category_information$mappings
  if(is.null(mappings))return(payload)
  for(i in seq_along(mappings)) {
    rid<-mappings[[i]]$table$resource_id
    changed<-!contract_equal(previous$parsers[[rid]],payload$parsers[[rid]])||
      !contract_equal(previous$archive_settings[[rid]],payload$archive_settings[[rid]])||
      !contract_equal(previous$schema,payload$schema)
    if(changed)mappings[[i]]$state<-"stale"
  }
  payload$metadata$category_information$mappings<-mappings;payload
}

# Removing a declaration never rebuilds or reconfirms the other declarations.
remove_category_information <- function(repo,version_id,mapping_id,expected_revision,actor_id) {
  cfg<-get_configuration(repo,utils::tail(list_configurations(repo,version_id)$config_id,1))
  if(cfg$revision!=expected_revision)stop("stale categorical configuration; reload before removal")
  scalar_text(mapping_id,"categorical mapping ID")
  ms<-category_mappings(cfg)
  if(!mapping_id%in%vapply(ms,`[[`,character(1),"mapping_id"))stop("Categorical declaration no longer exists")
  metadata<-cfg$metadata
  metadata$category_information$mappings<-Filter(function(m)!identical(m$mapping_id,mapping_id),ms)
  save_configuration(repo,version_id,parsers=cfg$parsers,metadata=metadata,schema=cfg$schema,
    expected_revision=expected_revision,actor_id=actor_id)
}
