datum_catalogue <- function() read_validation_catalogue("geodetic-datums-1.0","geodetic-datums-1.0")
datum_choices <- function() {
  values<-c(datum_catalogue()$geographic,datum_catalogue()$projected)
  c("Unknown / not supplied"="",stats::setNames(names(values),paste(unlist(values),names(values),sep=" · ")))
}
datum_projected <- function(value) !is.null(value)&&toupper(coordinate_trim(value))%in%names(datum_catalogue()$projected)

geographic_draft_metadata <- function(cfg,draft,actor) {
  metadata<-cfg$metadata
  if(!length(draft$replace_table_ids))return(metadata)
  prepared<-draft$request$preparation
  groups<-lapply(draft$declarations,function(d){
    t<-find_prepared_table(prepared,d$table_id)
    if(is.null(t)||t$status!="complete")stop("Geographic table is not readable")
    if(!contract_equal(cfg$parsers[[t$resource_id]],prepared$configuration$parsers[[t$resource_id]]))stop("Geographic reading settings changed")
    g<-geographic_declaration(t,d,cfg,actor)
    resource<-Filter(function(r)identical(r$resource_id,t$resource_id),prepared$resources)
    if(length(resource)!=1L)stop("Geographic source context missing")
    g$source_sha256<-resource[[1]]$sha256;g
  })
  keys<-vapply(groups,function(g)paste(g$table$table_id,g$group_id,sep="\r"),character(1))
  if(anyDuplicated(keys))stop("Duplicate geographic group label in a table")
  retained<-Filter(function(g)!g$table$table_id%in%draft$replace_table_ids,geographic_groups(cfg))
  metadata$geographic_confirmation<-list(contract_version="geographic-confirmation-1.0",groups=c(retained,groups))
  metadata
}
datum_suggestion <- function(headers,metadata=list()) {
  # Explicit metadata has priority. Conflicting explicit values remain unresolved.
  known<-unname(datum_choices());known<-known[nzchar(known)]
  candidates<-function(text){text<-toupper(paste(unlist(text),collapse=" "))
    hits<-regmatches(text,gregexpr("EPSG[ :]+[0-9]+",text,perl=TRUE))[[1]]
    unique(gsub("EPSG[ :]+","EPSG:",hits))}
  declared<-as.character(unlist(metadata[c("geodeticDatum","verbatimSRS","crs","srs")]))
  declared<-declared[nzchar(coordinate_trim(declared))]
  supplied<-candidates(declared)
  for(value in declared) {
    normalized<-toupper(gsub("[ _-]","",value))
    if(normalized%in%c("WGS84","WGS1984"))supplied<-c(supplied,"EPSG:4326")
    labels<-c(datum_catalogue()$geographic,datum_catalogue()$projected)
    matched<-names(labels)[vapply(labels,function(label)identical(geographic_key(label),geographic_key(value)),logical(1))]
    supplied<-c(supplied,matched)
  }
  supplied<-unique(supplied)
  if(length(declared))return(list(value=if(length(supplied)==1L&&supplied%in%known)supplied else "",source="dataset metadata; review declaration"))
  hits<-candidates(headers)
  text<-toupper(paste(headers,collapse=" "))
  if(grepl("GAUSS.?BOAGA.*(OVEST|WEST)",text))hits<-c(hits,"EPSG:3003")
  if(grepl("GAUSS.?BOAGA.*\\b(EST|EAST)\\b",text,perl=TRUE))hits<-c(hits,"EPSG:3004")
  hits<-unique(hits)
  list(value=if(length(hits)==1L&&hits%in%known)hits else "",source=if(length(hits))"source headers; review suggestion" else "not supplied")
}

projected_coordinate_assessment <- function(x,y,crs,decimal_mark=".",markers=list()) {
  # Reuse lexical checks only. These numbers are never converted to latitude/longitude.
  renamed<-list(latitude=if(is.null(markers$x))markers$latitude else markers$x,
    longitude=if(is.null(markers$y))markers$longitude else markers$y)
  out<-coordinate_pair_assessment(x,y,NULL,decimal_mark,renamed,coordinate_rules())
  names(out$original_values)<-names(out$components)<-c("x","y")
  rename<-function(value) {
    if(is.list(value)) {
      value<-lapply(value,rename)
      if(!is.null(names(value)))names(value)<-vapply(names(value),function(n)if(n=="latitude")"x" else if(n=="longitude")"y" else n,character(1))
    } else if(is.character(value))value[value%in%c("latitude","longitude")]<-c(latitude="x",longitude="y")[value[value%in%c("latitude","longitude")]]
    value
  }
  out$checks<-lapply(out$checks,function(check){check$details<-rename(check$details);check})
  ready<-datum_projected(crs)
  out$kind<-"projected";out$crs<-list(original=crs,status=if(ready)"supported_projected" else "unsupported",reason="registered_projected_coordinates")
  out$checks[["GEO-01"]]<-coordinate_assessment("GEO-01",if(ready)"pass" else "not_evaluated",if(ready)"registered_projected_coordinates" else "unsupported_crs")
  out$checks[["GEO-04"]]<-coordinate_assessment("GEO-04",if(ready)"not_applicable" else "not_evaluated",if(ready)"projected_coordinates_have_no_degree_bounds" else "unsupported_crs")
  out
}

geographic_place_assessment <- function(coordinate,value,reference,kind="locality",margin=5000,country_context="unspecified") {
  id<-if(kind=="locality")"GEO-10" else "GEO-06"
  check<-function(outcome,reason,details=list())coordinate_assessment(id,outcome,reason,if(outcome=="finding")"warning" else NULL,details)
  if(is.null(value)||!nzchar(coordinate_trim(value)))return(check("not_applicable",paste0(kind,"_not_supplied")))
  projected<-identical(coordinate$kind,"projected")
  usable<-if(projected)datum_projected(coordinate$crs$original)&&coordinate$checks[["GEO-03"]]$outcome=="pass" else coordinate$checks[["GEO-04"]]$outcome=="pass"
  if(!usable)return(check("not_evaluated","coordinate_prerequisite_missing"))
  epsg<-if(projected)as.integer(sub("EPSG:","",toupper(coordinate$crs$original),fixed=TRUE)) else 4326L
  role<-paste0("places_",epsg);layer<-reference$layers[[role]]
  if(is.null(layer)||!isTRUE(reference$available[[role]])||!inherits(layer,"sf")||
    !identical(sf::st_crs(layer)$epsg,epsg)||!all(c("kind","name","code")%in%names(layer)))
    return(check("not_evaluated",paste0(kind,"_reference_unavailable_in_declared_datum")))
  if(projected&&!identical(sf::st_crs(layer)$units_gdal,"metre"))return(check("not_evaluated","reference_units_unsupported"))
  if(kind=="country"&&!any(layer$kind=="country"))return(check("not_evaluated","country_reference_unavailable_in_declared_datum"))
  if(!all(sf::st_is_valid(layer)%in%TRUE)||any(sf::st_is_empty(layer))||
    !all(as.character(sf::st_geometry_type(layer))%in%c("POLYGON","MULTIPOLYGON")))return(check("not_evaluated","reference_geometry_invalid"))
  candidates<-which(layer$kind==kind&(geographic_key(layer$name)==geographic_key(value)|
    geographic_key(layer$code,TRUE)==geographic_key(value,TRUE)))
  if(!length(candidates))return(check("uncertain",paste0(kind,"_unresolved")))
  if(length(candidates)>1L)return(check("uncertain",paste0(kind,"_ambiguous")))
  components<-if(projected)c(coordinate$components$x$value,coordinate$components$y$value) else
    c(coordinate$components$longitude$value,coordinate$components$latitude$value)
  point<-sf::st_sfc(sf::st_point(components),crs=epsg)
  target<-sf::st_geometry(layer[candidates,])
  if(kind=="country") {
    if(country_context=="historical")return(check("uncertain","historical_country_context"))
    countries<-sf::st_geometry(layer[layer$kind=="country",])
    if(length(sf::st_intersects(point,countries)[[1]])>1L)return(check("uncertain","disputed_or_overlapping_territory"))
    mask_role<-paste0("disputed_",epsg);mask<-reference$layers[[mask_role]]
    if(!isTRUE(reference$available[[mask_role]])||!inherits(mask,c("sf","sfc"))||
      !identical(sf::st_crs(mask)$epsg,epsg)||!all(sf::st_is_valid(mask)%in%TRUE))
      return(check("not_evaluated","country_disputed_reference_unavailable_in_declared_datum"))
    if(length(sf::st_geometry(mask))&&
      (length(sf::st_intersects(point,mask)[[1]])>0||min(as.numeric(sf::st_distance(point,mask)))<=margin))
      return(check("uncertain","disputed_or_overlapping_territory"))
  }
  if(projected) {
    inside<-length(sf::st_intersects(point,target)[[1]])>0
    distance<-as.numeric(sf::st_distance(point,sf::st_boundary(target)))
  } else {
    inside<-geographic_intersects(s2::as_s2_geography(point),sf::st_as_s2(target))
    distance<-geographic_distance(s2::as_s2_geography(point),s2::s2_boundary(sf::st_as_s2(target)))
  }
  evidence<-list(reference_role=role,name=layer$name[[candidates]],boundary_distance_m=distance,margin_m=margin)
  if(distance<=margin)return(check("uncertain",paste0(kind,"_boundary_margin"),evidence))
  # Country polygons do not establish offshore territorial expectations.
  if(kind=="country"&&!inside)return(check("uncertain","country_outside_reference_requires_territorial_review",evidence))
  check(if(inside)"pass" else "finding",if(inside)paste0(kind,"_compatible_screening") else paste0("potential_",kind,"_mismatch"),evidence)
}

geographic_reference_rule_ids <- function(row,bad) {
  projected<-identical(row$coordinate$kind,"projected")
  epsg<-if(projected)sub("EPSG:","",toupper(coordinate_trim(row$coordinate$crs$original)),fixed=TRUE) else "4326"
  ids<-c(if("lookup"%in%bad)c("GEO-05","GEO-06"),
    if(!projected&&any(c("countries","land","disputed")%in%bad))"GEO-06",
    if(any(c("land","lakes")%in%bad))"GEO-07",
    if(paste0("places_",epsg)%in%bad)c(if(projected)"GEO-06","GEO-10"),
    if(projected&&paste0("disputed_",epsg)%in%bad)"GEO-06")
  unique(ids)
}
