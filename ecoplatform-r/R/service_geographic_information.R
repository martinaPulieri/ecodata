# Geography declarations are interpretation metadata, not executable rules.
geographic_roles <- function() c(latitude="Latitude",longitude="Longitude",x="Easting / X",y="Northing / Y",
  country="Country name",country_code="Country code",environment="Environment",
  locality="Locality",uncertainty="Horizontal uncertainty (metres)",crs="Per-record Geodetic Datum")

geographic_groups <- function(config,table_id=NULL) {
  groups<-config$metadata$geographic_confirmation$groups
  if(is.null(groups))groups<-list()
  if(is.null(table_id))groups else Filter(function(g)identical(g$table$table_id,table_id),groups)
}

# Only exact descriptor terms or conservative header aliases supply suggestions.
# Neither a header nor numeric values establish a CRS or confirm semantics.
geographic_table_information <- function(table,config) {
  aliases<-list(x=c("x","easting","gauss boaga ovest x","gauss boaga est x"),
    y=c("y","northing","gauss boaga ovest y","gauss boaga est y"),locality=c("locality","localita","laguna","station","stazione"),latitude=c("latitude","lat","decimallatitude"),
    longitude=c("longitude","lon","long","decimallongitude"),
    country="country",country_code=c("countrycode","country_code"),
    environment=c("environment","habitat"),uncertainty="coordinateuncertaintyinmeters",
    crs=c("geodeticdatum","crs","verbatimsrs"))
  terms<-c(latitude="decimalLatitude",longitude="decimalLongitude",country="country",
    country_code="countryCode",uncertainty="coordinateUncertaintyInMeters",crs="geodeticDatum")
  hints<-list();evidence<-list()
  terms<-as.list(terms)
  if(table$status=="complete")for(role in names(aliases)) {
    declared<-Filter(function(f)!is.null(f$position)&&identical(f$state,"declared")&&
      !is.na(terms[role])&&f$term%in%paste0(c("http://","https://"),"rs.tdwg.org/dwc/terms/",terms[[role]])&&
      f$position<length(table$schema$headers),table$declaration$fields)
    positions<-unique(vapply(declared,function(f)f$position,numeric(1)))
    if(length(positions)==1L){hints[[role]]<-positions[[1]];evidence[[role]]<-"descriptor"} else {
      found<-which(tolower(unlist(table$schema$headers))%in%aliases[[role]])-1L
      if(!length(positions)&&length(found)==1L){hints[[role]]<-found[[1]];evidence[[role]]<-"header suggestion"}
    }
  }
  list(table_id=table$table_id,suggestions=hints,suggestion_sources=evidence,crs=NULL,
    datum={d<-datum_suggestion(table$schema$headers,config$metadata)
      if(!nzchar(d$value)&&!is.null(hints$crs)&&identical(d$source,"not supplied"))d<-list(value="column",source="dataset datum column")
      d},
    groups=geographic_groups(config,table$table_id))
}

#' Prepare geographic field suggestions without confirming or validating values
#' @param repo Open repository handle.
#' @param version_id,config_id Exact source and latest saved configuration.
#' @param expected_workspace_revision Optional displayed membership revision.
#' @return Ephemeral clarification request with per-table suggestions and saved groups.
#' @export
prepare_geographic_information <- function(repo,version_id,config_id,expected_workspace_revision=NULL) {
  request<-prepare_clarifications(repo,version_id,config_id,expected_workspace_revision)
  request$geographic_fields<-lapply(request$preparation$tables,geographic_table_information,
    config=request$preparation$configuration)
  request
}

geographic_declaration <- function(table,d,cfg,actor_id) {
  scalar_text(d$group_id,"geographic group label")
  scalar_text(d$evidence,"geographic confirmation evidence")
  columns<-d$columns
  if(is.list(columns))columns<-unlist(columns,use.names=TRUE)
  if(!is.numeric(columns)||is.null(names(columns))||anyDuplicated(names(columns))||
     any(!names(columns)%in%names(geographic_roles()))||
     !(all(c("latitude","longitude")%in%names(columns))||all(c("x","y")%in%names(columns))))stop("Select latitude/longitude or easting/northing roles")
  if(any(c("x","y")%in%names(columns))&&any(c("latitude","longitude")%in%names(columns)))stop("Select one coordinate representation per group")
  if(anyDuplicated(columns))stop("Geographic roles require distinct columns within each group")
  bindings<-lapply(columns,function(position){contract_count(position,"column position");column_contract(table$schema,position)})
  crs<-d$crs
  if(!is.list(crs)||!setequal(names(crs),c("mode","value","evidence"))||anyDuplicated(names(crs)))stop("Invalid CRS declaration")
  contract_enum(crs$mode,c("unknown","table","column"),"CRS mode")
  scalar_text(crs$value,"CRS value",empty=TRUE);scalar_text(crs$evidence,"CRS evidence")
  if(crs$mode=="table")scalar_text(crs$value,"declared CRS")
  if(crs$mode!="table"&&nzchar(crs$value))stop("Only table CRS mode accepts a constant CRS value")
  if(crs$mode=="column"&&!"crs"%in%names(columns))stop("Select the per-record CRS column")
  if(crs$mode!="column"&&"crs"%in%names(columns))stop("A CRS column requires per-record CRS mode")
  env<-d$environment_values
  if("environment"%in%names(columns)) {
    if(!is.list(env)||!setequal(names(env),c("marine","terrestrial"))||anyDuplicated(names(env)))stop("Supply exact marine and terrestrial category values")
    for(role in names(env))scalar_text(env[[role]],paste(role,"category value"))
    if(identical(env$marine,env$terrestrial))stop("Environment categories must be distinct")
  } else if(!is.null(env))stop("Environment categories require an environment column")
  markers<-if(is.null(d$missing_markers))NULL else coordinate_markers(d$missing_markers)
  spatial<-geographic_spatial_settings(d)
  contract_copy(list(group_id=d$group_id,table=table$schema,columns=bindings,crs=crs,missing_markers=markers,
    locality=geographic_locality_settings(d),
    spatial_margins=spatial$spatial_margins,territorial_expectation=spatial$territorial_expectation,country_context=spatial$country_context,
    environment_values=env,status="confirmed",source="user",actor_id=actor_id,
    evidence=d$evidence,confirmed_at=utc_now(),base_config_id=cfg$config_id,
    parser=table$parser,policy_version="GEO-1.0",source_sha256=NULL))
}

#' Confirm geographic mappings in a new configuration, without running checks
#' @param repo Open repository handle.
#' @param request Prepared clarification/geographic request bound to current context.
#' @param declarations List of table_id, group_id, named zero-based columns, crs
#'   (mode/value/evidence), confirmation evidence, optional environment_values
#'   and exact per-role missing_markers for latitude/longitude (numeric zero forbidden).
#'   Optional spatial_margins (country_m/coast_m), country_context and explicit
#'   territorial_expectation configure geographic consistency in the new revision.
#' @param actor_id Explicit operator label.
#' @param confirmed Must be explicitly TRUE; suggestions alone cannot be saved.
#' @param replace_table_ids Tables whose groups are replaced; empty declarations
#'   explicitly clear those tables. Other resources/tables remain unchanged.
#' @return New append-only configuration retaining all other settings and checks.
#' @export
save_geographic_declarations <- function(repo,request,declarations,actor_id,confirmed=FALSE,replace_table_ids=NULL) {
  if(!isTRUE(confirmed))stop("Explicit geographic confirmation is required")
  scalar_text(actor_id,"actor_id")
  cfg<-clarification_context(repo,request)
  if(!is.list(declarations))stop("Geographic declarations must be a list")
  # Re-read authoritative schemas/bytes; do not accept client-supplied headers.
  fresh<-prepare_clarifications(repo,request$version_id,request$config_id,request$workspace_revision)
  if(!isTRUE(verify_input(repo,cfg$version_id)$ok))stop("Input integrity failed")
  targets<-vapply(declarations,function(d){scalar_text(d$table_id,"table_id");d$table_id},character(1))
  if(is.null(replace_table_ids))replace_table_ids<-unique(targets)
  contract_texts(replace_table_ids,"replacement table IDs")
  if(!length(replace_table_ids)||anyDuplicated(replace_table_ids)||any(!targets%in%replace_table_ids))stop("Select replacement tables")
  for(id in replace_table_ids) {
    actual<-find_prepared_table(fresh$preparation,id);reviewed<-find_prepared_table(request$preparation,id)
    if(is.null(actual)||actual$status!="complete")stop("Select a completely readable geographic table")
    if(is.null(reviewed)||!contract_equal(actual$schema,reviewed$schema)||
       !contract_equal(actual$parser,reviewed$parser))stop("Geographic table context changed; prepare again")
  }
  groups<-lapply(declarations,function(d){
    t<-find_prepared_table(fresh$preparation,d$table_id)
    g<-geographic_declaration(t,d,cfg,actor_id)
    g$source_sha256<-fresh$preparation$resources[[match(t$resource_id,
      vapply(fresh$preparation$resources,`[[`,character(1),"resource_id"))]]$sha256
    g
  })
  keys<-vapply(groups,function(g)paste(g$table$table_id,g$group_id,sep="\r"),character(1))
  if(anyDuplicated(keys))stop("Duplicate geographic group label in a table")
  metadata<-cfg$metadata
  retained<-Filter(function(g)!g$table$table_id%in%replace_table_ids,geographic_groups(cfg))
  metadata$geographic_confirmation<-list(contract_version="geographic-confirmation-1.0",groups=c(retained,groups))
  save_configuration(repo,cfg$version_id,parsers=cfg$parsers,metadata=metadata,schema=cfg$schema,
    expected_revision=cfg$revision,actor_id=actor_id,expected_workspace_revision=request$workspace_revision)
}

# Called inside the configuration transaction. Parser edits retire active
# confirmations permanently; reverting a parser never revives an old decision.
inherit_geographic_confirmation <- function(payload,previous) {
  prior<-previous$metadata$geographic_confirmation
  if(is.null(payload$metadata$geographic_confirmation)&&!is.null(prior))payload$metadata$geographic_confirmation<-prior
  groups<-payload$metadata$geographic_confirmation$groups
  if(is.null(groups))return(payload)
  for(i in seq_along(groups)) {
    g<-groups[[i]];rid<-g$table$resource_id
    if(!contract_equal(previous$parsers[[rid]],payload$parsers[[rid]])||
       !contract_equal(previous$archive_settings[[rid]],payload$archive_settings[[rid]])) {
      g$status<-"stale";g$stale_reason<-"Reading configuration changed; confirm geographic fields again"
    }
    groups[[i]]<-g
  }
  payload$metadata$geographic_confirmation$groups<-groups
  payload
}
