scientific_duplicate_comparisons <- function(cfg,table_id=NULL) {
  out<-cfg$metadata$scientific_duplicate_confirmation$comparisons
  if(is.null(out))return(list())
  if(is.null(table_id))out else Filter(function(c)identical(c$table$table_id,table_id),out)
}

scientific_reading_hash <- function(t) hash_text(json_text(list(parser=t$parser,
  header_present=t$header_present,record_separator=t$record_separator)))

# The prepared request is server-owned. Client choices are positions only; schema,
# effective parser and source hash always come from the authoritative preparation.
scientific_duplicate_draft_metadata <- function(cfg,draft,actor_id) {
  metadata<-cfg$metadata
  if(is.null(draft)||!length(draft$declarations))return(metadata)
  request<-draft$request
  if(!identical(request$config_id,cfg$config_id)||!identical(request$config_hash,cfg$context_hash))
    stop("Scientific comparison context changed; prepare again")
  targets<-vapply(draft$declarations,`[[`,character(1),"table_id")
  if(anyDuplicated(targets))stop("Only one scientific comparison per table is supported")
  comparisons<-lapply(draft$declarations,function(d){
    t<-find_prepared_table(request$preparation,d$table_id)
    if(is.null(t)||t$status!="complete"||is.null(t$schema)||isTRUE(t$settings_pending)||
       clarification_parser_pending(cfg,t$resource_id))stop("Confirm readable parser settings before scientific comparison")
    if(!is.null(d$layout)&&!d$layout%in%c("long","wide"))stop("Unsupported abundance layout")
    wide<-identical(d$layout,"wide")
    automatic<-identical(d$content_mode,"all_remaining")
    if(!is.null(d$content_mode)&&!d$content_mode%in%c("all_remaining","selected_fields"))stop("Unsupported content comparison mode")
    if(automatic)d<-validate_sample_content_comparison(d,t$schema) else if(wide)d<-validate_wide_abundance(d,t$data,unlist(t$schema$headers,use.names=FALSE))
    columns<-if(wide)d$columns else if(identical(d$profile,"none"))list() else scientific_columns(d$profile,d$columns,length(t$schema$headers))
    ids<-record_id_positions(d$record_id_columns,length(t$schema$headers))
    if(length(intersect(ids,unlist(columns,use.names=FALSE))))stop("Record ID columns cannot also be scientific comparison fields; review the observation context")
    if(isTRUE(d$assess_conflicts)&&!automatic&&!length(c(columns$context,if(wide)columns$replica)))stop("Confirm an observation-unit context before assessing conflicting measurements")
    markers<-as.character(unlist(d$missing_markers,use.names=FALSE))
    contract_texts(markers,"scientific missing markers",TRUE)
    location<-if(is.null(d$location_precision))"locality" else d$location_precision
    contract_enum(location,c("locality","country"),"location precision")
    resource<-Filter(function(r)identical(r$resource_id,t$resource_id),request$preparation$resources)
    if(length(resource)!=1L||!isTRUE(resource[[1]]$integrity_ok))stop("Scientific source integrity failed")
    result<-list(contract_version=if(automatic)"scientific-comparison-1.2" else if(wide)"scientific-comparison-1.1" else "scientific-comparison-1.0",table=t$schema,profile=d$profile,
      record_id_columns=as.list(ids),assess_conflicts=isTRUE(d$assess_conflicts),
      columns=lapply(columns,unname),missing_markers=as.list(unique(markers)),location_precision=location,
      source_sha256=resource[[1]]$sha256,reading_hash=scientific_reading_hash(t),
      status="confirmed",actor_id=scalar_text(actor_id,"actor_id"),confirmed_at=utc_now(),
      config_id=cfg$config_id,config_hash=cfg$context_hash,
      evidence="Operator confirmed comparison fields and reviewed sampling distinctions, types and units; only selected exact information is compared")
    if(wide)result<-c(result,d[c("layout","replica_presence","coordinate_type","constant_unit","constant_crs")])
    if(!is.null(d$content_mode))result$content_mode<-d$content_mode
    result
  })
  retained<-Filter(function(c)!c$table$table_id%in%targets,scientific_duplicate_comparisons(cfg))
  metadata$scientific_duplicate_confirmation<-list(contract_version="scientific-duplicate-confirmation-1.0",
    comparisons=c(retained,comparisons))
  metadata
}

#' Save explicitly confirmed scientific duplicate comparison fields
#' @param repo Open repository.
#' @param request Current server-prepared clarification/date information request.
#' @param declarations List of table_id, profile, zero-based columns, optional
#'   location_precision (locality/country) and exact missing_markers.
#'   Optional record_id_columns designate zero-based administrative ID positions
#'   for literal copied-content matching; profile none enables record checks only.
#'   assess_conflicts requires explicit TRUE and nonempty observation-unit context.
#'   columns may include paired latitude/longitude and optional datum positions;
#'   missing coordinates permit explicitly less-precise location-only candidates.
#'   Abundance declarations may set layout to wide: taxon headers then identify
#'   the selected values columns. Wide declarations require replica_presence
#'   (columns or none), optional replica positions, coordinate_type (none,
#'   geographic or projected), and unit columns or a constant_unit. Projected
#'   pairs use easting/northing positions; a constant_crs may replace a datum
#'   column. Different selected replicas and units always remain distinct.
#'   Wide declarations may set content_mode to all_remaining: context and
#'   confirmed administrative IDs are excluded from a server-derived content
#'   list; all other source columns are compared literally, including blanks.
#'   Missing content_mode preserves selected-field behavior. Mode changes need
#'   renewed confirmation and never reinterpret historical configurations.
#' @param actor_id Explicit operator label.
#' @param confirmed Must be explicitly TRUE; draft fields are not approval.
#' @return New append-only configuration preserving other settings. Stale
#'   requests, changed schemas and unapproved parser settings are rejected.
#' @export
save_scientific_duplicate_declarations <- function(repo,request,declarations,actor_id,confirmed=FALSE) {
  if(!isTRUE(confirmed))stop("Explicit scientific comparison confirmation is required")
  cfg<-clarification_context(repo,request)
  if(!is.list(declarations)||!length(declarations))stop("Select a scientific comparison")
  fresh<-read_validation_tables(repo,cfg$version_id,cfg$config_id,max_rows=1L,
    expected_workspace_revision=request$workspace_revision)
  for(d in declarations){
    actual<-find_prepared_table(fresh,d$table_id);reviewed<-find_prepared_table(request$preparation,d$table_id)
    if(is.null(actual$schema)||is.null(reviewed)||!contract_equal(actual$schema,reviewed$schema)||
       !identical(scientific_reading_hash(actual),scientific_reading_hash(reviewed)))stop("Scientific table context changed; prepare again")
  }
  if(!isTRUE(verify_input(repo,cfg$version_id)$ok))stop("Scientific source integrity failed")
  metadata<-scientific_duplicate_draft_metadata(cfg,list(request=request,declarations=declarations),actor_id)
  save_configuration(repo,cfg$version_id,parsers=cfg$parsers,metadata=metadata,schema=cfg$schema,
    expected_revision=cfg$revision,actor_id=actor_id,expected_workspace_revision=request$workspace_revision)
}

# Inherit unchanged declarations, but permanently retire approvals after parsing
# changes. A later parser revert never revives a stale scientific declaration.
scientific_confirmation_key <- function(comparison) hash_text(json_text(list(
  table_id=comparison$table$table_id,config_id=comparison$config_id,config_hash=comparison$config_hash,
  actor_id=comparison$actor_id,confirmed_at=comparison$confirmed_at)))

inherit_scientific_duplicate_confirmation <- function(payload,previous) {
  prior<-previous$metadata$scientific_duplicate_confirmation
  if(is.null(payload$metadata$scientific_duplicate_confirmation)&&!is.null(prior))
    payload$metadata$scientific_duplicate_confirmation<-prior
  comparisons<-payload$metadata$scientific_duplicate_confirmation$comparisons
  if(is.null(comparisons)&&is.null(prior))return(payload)
  # Carry retirement evidence forward independently of supplied metadata. This
  # prevents historical complete-snapshot edits from resurrecting old approval.
  retired<-as.character(unlist(prior$retired_receipts,use.names=FALSE))
  for(old in prior$comparisons){
    rid<-old$table$resource_id
    changed<-!contract_equal(previous$parsers[[rid]],payload$parsers[[rid]])||
      !contract_equal(previous$archive_settings[[rid]],payload$archive_settings[[rid]])
    if(changed||identical(old$status,"stale"))retired<-union(retired,scientific_confirmation_key(old))
  }
  for(i in seq_along(comparisons)){
    c<-comparisons[[i]];rid<-c$table$resource_id
    if(!contract_equal(previous$parsers[[rid]],payload$parsers[[rid]])||
       !contract_equal(previous$archive_settings[[rid]],payload$archive_settings[[rid]])){
      retired<-union(retired,scientific_confirmation_key(c))
    }
    if(identical(c$status,"stale"))retired<-union(retired,scientific_confirmation_key(c))
    if(scientific_confirmation_key(c)%in%retired){
      c$status<-"stale";c$stale_reason<-"Reading settings changed; confirm scientific comparison fields again"
    }
    comparisons[[i]]<-c
  }
  if(!is.null(comparisons))payload$metadata$scientific_duplicate_confirmation$comparisons<-comparisons
  payload$metadata$scientific_duplicate_confirmation$retired_receipts<-as.list(unique(retired))
  payload
}
