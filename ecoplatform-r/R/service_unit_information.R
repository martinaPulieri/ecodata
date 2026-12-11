#' Save unit information as a new configuration without executing validation
#' @param repo Open repository.
#' @param version_id Active registered source version.
#' @param mappings List of positional unit-source mappings, including drafts.
#' @param expected_revision Exact current configuration revision.
#' @param actor_id Explicit reviewer label.
#' @param replace_table_ids Optional exact scope of replaced tables.
#' @param replace_mapping_ids Optional mapping IDs explicitly superseded by a
#'   partial field review. Other declarations are retained by default.
#' @return New configuration snapshot preserving unrelated settings.
#' @export
save_unit_information <- function(repo,version_id,mappings,expected_revision,actor_id,replace_table_ids=NULL,replace_mapping_ids=character()) {
  scalar_text(actor_id,"actor_id")
  configs<-list_configurations(repo,version_id)
  cfg<-get_configuration(repo,utils::tail(configs$config_id,1))
  if(cfg$revision!=expected_revision)stop("stale unit-information revision; reload before saving")
  workspace_revision<-get_workspace_state(repo,version_id)$revision
  metadata<-unit_information_metadata(repo,cfg,mappings,actor_id,replace_table_ids,replace_mapping_ids)
  save_configuration(repo,version_id,parsers=cfg$parsers,metadata=metadata,schema=cfg$schema,expected_revision=expected_revision,
    actor_id=actor_id,expected_workspace_revision=workspace_revision)
}

# Validate first and return metadata; Run checks owns the combined atomic save.
unit_information_metadata <- function(repo,cfg,mappings,actor_id,replace_table_ids=NULL,replace_mapping_ids=character()){
  scalar_text(actor_id,"actor_id");version_id<-cfg$version_id
  prep<-read_validation_tables(repo,version_id,cfg$config_id)
  if(!isTRUE(verify_input(repo,version_id)$ok))stop("Unit source integrity failed")
  ids<-vapply(mappings,function(m)m$table$table_id,character(1))
  if(!is.null(replace_table_ids)&&(!length(replace_table_ids)||anyDuplicated(replace_table_ids)||any(!ids%in%replace_table_ids)))stop("Select replacement unit tables")
  for(id in unique(c(ids,replace_table_ids))){t<-find_prepared_table(prep,id);if(is.null(t)||t$status!="complete")stop("Unit table is not completely readable")}
  checked<-lapply(mappings,function(m){
    if(!is.null(m$setup_layout))contract_enum(m$setup_layout,c("wide","long"),"unit setup layout")
    t<-find_prepared_table(prep,m$table$table_id)
    if(!unit_mapping_matches(t,m))stop("Unit mapping context changed; prepare again")
    rebuilt<-new_unit_source_mapping(t,vapply(m$value_columns,`[[`,numeric(1),"position"),m$source,m$scope,m$evidence,m$confirmation,m$mapping_id)
    if(!contract_equal(m[names(rebuilt)],rebuilt))stop("Unit mapping context or contract changed")
    retired<-Filter(function(old)identical(old$mapping_id,m$mapping_id)&&identical(old$table$table_id,m$table$table_id)&&
      identical(old$confirmation$state,"stale"),unit_source_mappings(cfg))
    if(length(retired)&&!is.null(m$base_config_id)&&identical(m$confirmation$state,"confirmed"))
      stop("Unit decision is stale; fresh review is required")
    if(!is.null(m$source$resource_id)){
      evidence_resource<-Filter(function(r)identical(r$resource_id,m$source$resource_id),prep$resources)
      if(length(evidence_resource)!=1L||!isTRUE(evidence_resource[[1]]$integrity_ok))stop("Metadata evidence resource context changed")
      if(!is.null(m$source$resource_sha256)&&!identical(m$source$resource_sha256,evidence_resource[[1]]$sha256))stop("Metadata evidence bytes changed")
      m$source$resource_sha256<-evidence_resource[[1]]$sha256
    }
    if(unit_source_complete(m$source)&&m$source$kind%in%c("metadata","lookup")&&!is.null(m$source$table_id)){
      linked<-unit_linked_table(m$source,prep$tables)
      if(linked$version_id!=version_id)stop("Unit source version changed")
      if(m$source$kind=="metadata"&&m$source$row>nrow(linked$data)&&m$confirmation$state=="confirmed")stop("Metadata row locator is outside the registered table")
      m$source$binding<-list(table=linked$schema,reading_hash=duplicate_reading_hash(linked))
    }
    rid<-m$table$resource_id
    resource<-Filter(function(r)identical(r$resource_id,rid),prep$resources)[[1]]
    m$source_sha256<-resource$sha256;m$base_config_id<-cfg$config_id
    m$saved_by<-actor_id;m$saved_at<-utc_now();m
  })
  keys<-vapply(checked,function(m)paste(m$table$table_id,m$mapping_id),character(1))
  if(anyDuplicated(keys))stop("Duplicate unit mapping IDs")
  metadata<-cfg$metadata
  retained<-Filter(function(m)!m$table$table_id%in%replace_table_ids&&!(m$mapping_id%in%replace_mapping_ids&&m$table$table_id%in%unique(ids))&&
    !paste(m$table$table_id,m$mapping_id)%in%keys,unit_source_mappings(cfg))
  metadata$unit_information<-list(contract_version="unit-information-1.0",mappings=c(retained,checked))
  metadata
}

inherit_unit_information <- function(payload,previous) {
  if(is.null(payload$metadata$unit_information))payload$metadata$unit_information<-previous$metadata$unit_information
  mappings<-payload$metadata$unit_information$mappings
  if(is.null(mappings))return(payload)
  for(i in seq_along(mappings)){
    m<-mappings[[i]];rids<-unique(c(m$table$resource_id,m$source$binding$table$resource_id,m$source$resource_id))
    changed<-any(vapply(rids,function(rid)!contract_equal(previous$parsers[[rid]],payload$parsers[[rid]])||
      !contract_equal(previous$archive_settings[[rid]],payload$archive_settings[[rid]]),logical(1)))||
      !contract_equal(previous$schema,payload$schema)
    if(changed){m$confirmation$state<-"stale";m$confirmation$evidence<-"Reading configuration or schema changed; review units again"
      if(!is.null(m$vocabulary_review))m$vocabulary_review$state<-"stale"}
    mappings[[i]]<-m
  }
  payload$metadata$unit_information$mappings<-mappings;payload
}
