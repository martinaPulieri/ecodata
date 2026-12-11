# RF15: explicit source declarations; none of these functions certify a name.
taxonomy_rules <- function(version = "taxonomy-formatting-1.1")
  read_validation_catalogue(version,c("taxonomy-formatting-1.0","taxonomy-formatting-1.1"))
freeze_taxonomy_rules <- function() catalogue_snapshot(taxonomy_rules())
taxonomy_mappings <- function(cfg) {
  ms<-cfg$metadata$taxonomy_information$mappings
  if(is.null(ms))list() else ms
}

# Positions are zero based, including duplicate or empty original headers.
new_taxonomy_mapping <- function(table,mapping_id,source_mode,name_positions,
  genus_position=NULL,rank_position=NULL,precision="mixed",compare_spellings=FALSE,confirmed=FALSE) {
  prepared<-!is.null(table$schema)
  schema<-if(prepared)table$schema else table
  validate_table_contract(schema);scalar_text(mapping_id,"taxonomy mapping ID")
  source_mode<-contract_enum(source_mode,c("values","headers"),"taxonomy source mode")
  precision<-contract_enum(precision,c("mixed","species"),"taxonomy precision")
  for(flag in list(compare_spellings,confirmed))if(!is.logical(flag)||length(flag)!=1L||is.na(flag))stop("Invalid taxonomy flag")
  positions<-function(x){
    x<-unlist(x,use.names=FALSE)
    if(!is.numeric(x)||!length(x)||anyNA(x)||anyDuplicated(x))stop("Select distinct source column positions")
    for(p in x)column_contract(schema,p)
    as.list(sort(x))
  }
  names<-positions(name_positions)
  if(source_mode=="values"&&length(names)!=1L)stop("Select exactly one scientific name column")
  if(source_mode=="headers"){
    if(!is.null(genus_position)||!is.null(rank_position))stop("Row genus/rank fields cannot be used with headers")
    if(prepared&&!isTRUE(table$header_present))stop("Names in headers require an original source header")
  }
  optional<-function(p){if(is.null(p))return(NULL);if(length(p)!=1L)stop("Select one optional column");positions(p)[[1]]}
  genus_position<-optional(genus_position);rank_position<-optional(rank_position)
  if(anyDuplicated(c(unlist(names),genus_position,rank_position)))stop("Name, genus and rank columns must be different")
  out<-list(contract_version="taxonomy-mapping-1.0",table=schema,mapping_id=mapping_id,
    source_mode=source_mode,name_positions=names,genus_position=genus_position,rank_position=rank_position,
    precision=precision,compare_spellings=compare_spellings,comparison_budget=100000L,
    confirmed=confirmed,state=if(confirmed)"confirmed" else "unconfirmed",
    reading_hash=if(prepared)duplicate_reading_hash(table) else NULL)
  contract_copy(out)
}

taxonomy_mapping_matches <- function(table,mapping) {
  !is.null(table$schema)&&contract_equal(table$schema,mapping$table)&&
    !is.null(mapping$reading_hash)&&identical(duplicate_reading_hash(table),mapping$reading_hash)
}

taxonomy_draft_metadata <- function(repo,cfg,draft,actor_id) {
  if(is.null(draft))return(cfg$metadata)
  if(!identical(draft$config_id,cfg$config_id)||!identical(draft$config_hash,cfg$context_hash))
    stop("Taxonomy source context changed; review its columns again")
  validate_cached_information(repo,draft$preparation,cfg$version_id,cfg$config_id,draft$workspace_revision)
  if(!length(draft$mappings))stop("Select a scientific name source")
  mappings<-lapply(draft$mappings,function(m){
    if(!isTRUE(m$confirmed)||!identical(m$state,"confirmed"))stop("Please confirm the scientific name source and settings")
    t<-find_prepared_table(draft$preparation,m$table$table_id)
    if(is.null(t)||t$status!="complete"||!taxonomy_mapping_matches(t,m)||isTRUE(t$settings_pending)||
      clarification_parser_pending(cfg,t$resource_id))stop("Taxonomy source is not prepared or reading settings changed")
    rebuilt<-new_taxonomy_mapping(t,m$mapping_id,m$source_mode,unlist(m$name_positions),m$genus_position,
      m$rank_position,m$precision,m$compare_spellings,TRUE)
    if(!contract_equal(m[names(rebuilt)],rebuilt))stop("Taxonomy declaration changed; confirm again")
    m$actor_id<-actor_id;m$saved_at<-utc_now();m
  })
  keys<-vapply(mappings,`[[`,character(1),"mapping_id")
  if(anyDuplicated(keys))stop("Duplicate scientific name mappings")
  replaced<-unlist(draft$replace_table_ids,use.names=FALSE)
  if(length(replaced)&&any(!replaced%in%vapply(mappings,function(m)m$table$table_id,character(1))))stop("Unknown replacement taxonomy table")
  retained<-Filter(function(m)!m$mapping_id%in%keys&&!m$table$table_id%in%replaced,taxonomy_mappings(cfg))
  metadata<-cfg$metadata
  metadata$taxonomy_information<-list(contract_version="taxonomy-information-1.0",mappings=c(retained,mappings))
  metadata
}

inherit_taxonomy_information <- function(payload,previous) {
  if(is.null(payload$metadata$taxonomy_information))payload$metadata$taxonomy_information<-previous$metadata$taxonomy_information
  ms<-payload$metadata$taxonomy_information$mappings
  if(is.null(ms))return(payload)
  for(i in seq_along(ms)){
    rid<-ms[[i]]$table$resource_id
    if(!contract_equal(previous$parsers[[rid]],payload$parsers[[rid]])||
       !contract_equal(previous$archive_settings[[rid]],payload$archive_settings[[rid]])||
       !contract_equal(previous$schema,payload$schema))ms[[i]]$state<-"stale"
  }
  payload$metadata$taxonomy_information$mappings<-ms;payload
}
