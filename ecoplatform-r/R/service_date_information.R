# Date-format suggestions are technical, not semantic date roles or calendar checks.
infer_date_format <- function(values) {
  recognise_sampled_date_formats(values)
}

prepare_date_information <- function(repo,version_id,config_id,expected_workspace_revision=NULL,families=c("linkage","dates"),preparation=NULL) {
  families<-validation_selected_families(families)
  if(is.null(preparation))request<-prepare_clarifications(repo,version_id,config_id,expected_workspace_revision,families) else {
    validate_cached_information(repo,preparation,version_id,config_id,expected_workspace_revision)
    request<-clarifications_from_preparation(preparation,families)
  }
  finish<-function(request){
    if(!is.null(preparation))validate_cached_information(repo,preparation,version_id,config_id,expected_workspace_revision)
    request
  }
  request$information_capabilities<-as.list(validation_information_capabilities(families))
  if(!"dates"%in%families)return(finish(request))
  request$date_fields<-lapply(request$preparation$tables,function(table) {
    if(table$status!="complete"||is.null(table$data))return(list(table_id=table$table_id,fields=list()))
    component_sample<-date_component_sample(table$data)
    fields<-lapply(seq_along(table$data),function(i)
      c(list(position=i-1L,header=table$schema$headers[[i]],
        component_header=date_component_header_clues(table$schema$headers[[i]]),
        component_values=assess_date_component_values(table$data[[i]],component_sample)),infer_date_format(table$data[[i]])))
    list(table_id=table$table_id,fields=fields,suggestions=rank_date_columns(fields),component_sample=component_sample,
      component_groups=rank_date_component_groups(build_date_component_groups(table,fields)))
  })
  finish(request)
}

# Guided Run saves selected columns/formats; legacy confirmation events are optional.
save_date_declarations <- function(repo,request,declarations,actor_id,replace_table_ids=NULL,geographic_draft=NULL,confirmations=NULL,scientific_draft=NULL,user_duplicate_draft=NULL,unit_draft=NULL,category_draft=NULL,taxonomy_draft=NULL) {
  cfg<-clarification_context(repo,request)
  scalar_text(actor_id,"actor_id")
  if(!is.list(declarations)||(!length(declarations)&&!length(replace_table_ids)))stop("Select date fields or explicitly specify tables to clear")
  preparation<-request$preparation
  if(!identical(preparation$config_hash,cfg$context_hash))stop("Date information context mismatch")
  checked<-verify_input(repo,cfg$version_id)$resources
  if(any(is.na(checked$ok)|!checked$ok))stop("Input integrity failed; register a corrected source")
  targets<-vapply(declarations,function(d){scalar_text(d$table_id,"table_id");d$table_id},character(1))
  if(is.null(replace_table_ids))replace_table_ids<-unique(targets)
  contract_texts(replace_table_ids,"replacement date table IDs")
  if(!length(replace_table_ids)||anyDuplicated(replace_table_ids)||any(!targets%in%replace_table_ids))stop("Select replacement date tables")
  # Verify schema/parser against bytes with bounded lexical work, not a second
  # full-column format scan. A limited row sample never certifies table validity.
  authoritative<-read_validation_tables(repo,cfg$version_id,cfg$config_id,max_rows=1L,
    expected_workspace_revision=request$workspace_revision)
  for(id in replace_table_ids) {
    actual<-find_prepared_table(authoritative,id);reviewed<-find_prepared_table(preparation,id)
    if(is.null(actual$schema)||is.null(reviewed)||reviewed$status!="complete"||
       !contract_equal(actual$schema,reviewed$schema)||!contract_equal(actual$parser,reviewed$parser)||
       !contract_equal(actual$header_present,reviewed$header_present)||!contract_equal(actual$record_separator,reviewed$record_separator))
      stop("Date table context or headers changed; prepare again")
  }
  mappings<-lapply(declarations,function(d) {
    table<-find_prepared_table(authoritative,d$table_id)
    columns<-d$columns
    if(is.list(columns))columns<-unlist(columns,use.names=TRUE)
    new_date_mapping(table$schema,paste0("declared-date:",table$table_id,":",paste(columns,collapse="-")),
      "date_field",columns,"user",actor_id,"Date field and format selected in Validation",
      TRUE,declared_pattern=d$pattern_id,century_policy=d$century_policy)
  })
  ids<-vapply(mappings,`[[`,character(1),"mapping_id")
  if(anyDuplicated(ids))stop("A date field cannot be declared twice")
  receipts<-date_confirmation_records(confirmations,mappings,request,actor_id,checked)
  spec<-cfg$validation_spec
  if(is.null(spec))spec<-new_validation_spec(pattern_version="date-patterns-1.3")
  # Save exact executable definitions even when an older configuration used 0.1.
  spec<-new_validation_spec(spec$date_mappings,spec$linkage_mappings,
    unlist(spec$enabled_rules),enabled_patterns=unique(c(as.character(unlist(spec$enabled_patterns)),
      vapply(declarations,`[[`,character(1),"pattern_id"))),pattern_version="date-patterns-1.3")
  known<-vapply(preparation$tables,`[[`,character(1),"table_id")
  if(any(!replace_table_ids%in%known))stop("Unknown date table selection")
  if(any(!vapply(mappings,function(m)m$table$table_id,character(1))%in%replace_table_ids))stop("Selected date tables must be replaced explicitly")
  retained<-Filter(function(old)!old$table$table_id%in%replace_table_ids,spec$date_mappings)
  spec$date_mappings<-c(retained,mappings)
  metadata<-cfg$metadata
  if(!is.null(geographic_draft))metadata<-geographic_draft_metadata(cfg,geographic_draft,actor_id)
  scientific_cfg<-cfg;scientific_cfg$metadata<-metadata
  metadata<-scientific_duplicate_draft_metadata(scientific_cfg,scientific_draft,actor_id)
  duplicate_cfg<-cfg;duplicate_cfg$metadata<-metadata
  metadata<-user_duplicate_draft_metadata(duplicate_cfg,user_duplicate_draft,actor_id)
  unit_cfg<-cfg;unit_cfg$metadata<-metadata
  metadata<-unit_overview_draft_metadata(repo,unit_cfg,unit_draft,actor_id)
  category_cfg<-cfg;category_cfg$metadata<-metadata
  metadata<-category_draft_metadata(repo,category_cfg,category_draft,actor_id)
  taxonomy_cfg<-cfg;taxonomy_cfg$metadata<-metadata
  metadata<-taxonomy_draft_metadata(repo,taxonomy_cfg,taxonomy_draft,actor_id)
  metadata$date_format_selection<-date_selection_snapshot(cfg$metadata$date_format_selection,retained,mappings,receipts)
  save_configuration(repo,cfg$version_id,parsers=cfg$parsers,metadata=metadata,schema=cfg$schema,
    expected_revision=cfg$revision,actor_id=actor_id,validation_spec=spec,
    expected_workspace_revision=request$workspace_revision)
}

start_date_information_worker <- function(repo,context) {
  path<-getNamespaceInfo(asNamespace("ecodata"),"path")
  callr::r_bg(function(path,root,version,config,revision,families,preparation) {
    if(file.exists(file.path(path,"R","service_date_information.R")))pkgload::load_all(path,quiet=TRUE,export_all=FALSE,helpers=FALSE) else library(ecodata)
    r<-ecodata::open_repository(root);on.exit(ecodata::close_repository(r))
    get("prepare_date_information",asNamespace("ecodata"))(r,version,config,revision,families,preparation)
  },args=list(path,repo$root,context$version_id,context$config$config_id,context$workspace_revision,
    if(is.null(context$information_families))c("linkage","dates") else context$information_families,
    context$information_preparation),
    libpath=.libPaths(),supervise=TRUE,user_profile=FALSE,system_profile=FALSE,
    env=c(callr::rcmd_safe_env(),LANG="en_US.UTF-8",LC_ALL=if(.Platform$OS.type=="windows")"English_United States.utf8" else "C.UTF-8"))
}
