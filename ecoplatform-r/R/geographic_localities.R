# RF09: typed localities are interpretation metadata; input coordinates are never
# transformed here. Reference preparation is a separate, explicit operation.
geographic_locality_rules <- function()read_validation_catalogue("geographic-localities-1.1","geographic-localities-1.1")
geographic_locality_types <- function() c("Not specified"="unspecified",
  "Municipality"="municipality","Province / metropolitan city"="province",
  "Region"="region","Lagoon / waterbody"="lagoon","Sampling station (reference required)"="station")

geographic_locality_settings <- function(d) {
  x<-d$locality
  if(is.null(x))x<-list()
  if(!is.list(x)||any(!names(x)%in%c("type","parent_area","margin_m")))stop("Invalid locality settings")
  type<-if(is.null(x$type))"unspecified" else x$type
  contract_enum(type,unname(geographic_locality_types()),"locality type")
  parent<-if(is.null(x$parent_area))"" else coordinate_trim(x$parent_area)
  scalar_text(parent,"locality parent area",empty=TRUE)
  margin<-if(is.null(x$margin_m))geographic_locality_rules()$default_margin_m else x$margin_m
  if(!is.numeric(margin)||length(margin)!=1L||!is.finite(margin)||margin<0)stop("Invalid locality margin")
  list(type=type,parent_area=parent,margin_m=margin)
}

geographic_alias_matches <- function(values,target) {
  key<-geographic_key(target)
  vapply(strsplit(as.character(values),"|",fixed=TRUE),function(v)any(geographic_key(v)==key),logical(1))
}

geographic_locality_layer_valid <- function(layer) {
  fields<-c("feature_id","locality_type","parent","aliases","source_release","accuracy_m")
  if(!all(fields%in%names(layer)))return(FALSE)
  attrs<-sf::st_drop_geometry(layer)
  all(vapply(attrs[setdiff(fields,"accuracy_m")],function(x)is.character(x)&&!anyNA(x),logical(1)))&&
    !anyDuplicated(layer$feature_id)&&all(nzchar(layer$feature_id))&&
    all(layer$locality_type%in%c("municipality","province","region","lagoon"))&&
    is.numeric(layer$accuracy_m)&&all(is.na(layer$accuracy_m)|is.finite(layer$accuracy_m)&layer$accuracy_m>=0)
}

prepare_locality_index <- function(layer) {
  attrs<-sf::st_drop_geometry(layer)
  tokens<-lapply(seq_len(nrow(attrs)),function(i)unique(geographic_key(c(attrs$name[[i]],attrs$code[[i]],
    strsplit(attrs$aliases[[i]],"|",fixed=TRUE)[[1]]))))
  keys<-unlist(tokens,use.names=FALSE);ids<-rep(seq_len(nrow(attrs)),lengths(tokens))
  keep<-nzchar(keys)
  list(by_name=lapply(split(ids[keep],keys[keep]),unique),
    parents=lapply(strsplit(attrs$parent,"|",fixed=TRUE),geographic_key),attributes=attrs)
}

# Same-system locality assessment, with independent margin and exact scoped
# aliases. An unresolved name is never resolved by choosing the nearest polygon.
geographic_locality_assessment <- function(coordinate,value,reference,locality=list(),
  uncertainty_m=NULL,country_context="unspecified") {
  settings<-geographic_locality_settings(list(locality=locality))
  check<-function(outcome,reason,details=list())coordinate_assessment("GEO-10",outcome,reason,
    if(outcome=="finding")"warning" else NULL,details)
  if(is.null(value)||!nzchar(coordinate_trim(value)))return(check("not_applicable","locality_not_supplied"))
  if(settings$type=="station")return(check("not_evaluated","station_reference_unavailable"))
  projected<-identical(coordinate$kind,"projected")
  usable<-if(projected)datum_projected(coordinate$crs$original)&&identical(coordinate$checks[["GEO-03"]]$outcome,"pass") else
    identical(coordinate$checks[["GEO-04"]]$outcome,"pass")
  if(!usable)return(check("not_evaluated","coordinate_prerequisite_missing"))
  epsg<-if(projected)as.integer(sub("EPSG:","",toupper(coordinate_trim(coordinate$crs$original)),fixed=TRUE)) else 4326L
  role<-paste0("places_",epsg);layer<-reference$layers[[role]]
  if(is.null(layer)||!isTRUE(reference$available[[role]])||!inherits(layer,"sf")||
    !identical(sf::st_crs(layer)$epsg,epsg))return(check("not_evaluated","locality_reference_unavailable_in_declared_datum"))
  if(!is.null(uncertainty_m)&&(!is.numeric(uncertainty_m)||length(uncertainty_m)!=1L||
    !is.finite(uncertainty_m)||uncertainty_m<=0))return(check("not_evaluated","invalid_coordinate_uncertainty"))
  margin<-settings$margin_m+if(is.null(uncertainty_m))0 else uncertainty_m
  # Old user bundles remain readable, but cannot establish typed locality semantics.
  if(!"locality_type"%in%names(layer)) {
    if(settings$type!="unspecified"||nzchar(settings$parent_area))return(check("not_evaluated","typed_locality_reference_unavailable"))
    if(country_context=="historical")return(check("uncertain","historical_locality_context"))
    return(geographic_place_assessment(coordinate,value,reference,"locality",margin,country_context))
  }
  index<-reference$locality_indexes[[role]]
  if(is.null(index))return(check("not_evaluated","typed_locality_reference_not_prepared"))
  candidates<-index$by_name[[geographic_key(value)]]
  candidates<-candidates[layer$kind[candidates]=="locality"]
  if(settings$type!="unspecified")candidates<-candidates[layer$locality_type[candidates]==settings$type]
  if(nzchar(settings$parent_area))candidates<-candidates[vapply(index$parents[candidates],
    function(p)geographic_key(settings$parent_area)%in%p,logical(1))]
  if(!length(candidates))return(check("uncertain","locality_unresolved",list(locality_type=settings$type,parent_area=settings$parent_area)))
  if(length(candidates)>1L)return(check("uncertain","locality_ambiguous",list(candidate_features=as.list(layer$feature_id[candidates]))))
  i<-candidates[[1]];accuracy<-layer$accuracy_m[[i]]
  if(!is.na(accuracy))margin<-margin+accuracy
  operation_accuracy<-if("operation_accuracy_m"%in%names(layer))layer$operation_accuracy_m[[i]] else NULL
  if(!is.null(operation_accuracy)&&(!is.numeric(operation_accuracy)||length(operation_accuracy)!=1L||!is.finite(operation_accuracy)||operation_accuracy<0))
    return(check("not_evaluated","reference_operation_accuracy_invalid"))
  if(!is.null(operation_accuracy))margin<-margin+operation_accuracy
  details<-list(reference_role=role,reference_id=reference$manifest$reference_id,
    feature_id=layer$feature_id[[i]],name=layer$name[[i]],code=layer$code[[i]],
    locality_type=layer$locality_type[[i]],parent_area=layer$parent[[i]],source_release=layer$source_release[[i]],
    margin_m=margin,review_margin_m=settings$margin_m,uncertainty_m=uncertainty_m,
    reference_accuracy_m=if(is.na(accuracy))NULL else accuracy,
    operation_accuracy_m=operation_accuracy,
    limitations=as.list(c(if(is.null(uncertainty_m))"coordinate_uncertainty_unknown",
      if(is.na(accuracy))"reference_accuracy_unknown","reference_snapshot_not_historical_boundary_proof")))
  if(is.null(operation_accuracy))details$limitations<-c(details$limitations,list("reference_operation_accuracy_unknown"))
  if(projected)details$limitations<-c(details$limitations,list("projected_zone_extrapolation_not_certified"))
  if(country_context=="historical")return(check("uncertain","historical_locality_context",details))
  xy<-if(projected)c(coordinate$components$x$value,coordinate$components$y$value) else
    c(coordinate$components$longitude$value,coordinate$components$latitude$value)
  point<-sf::st_sfc(sf::st_point(xy),crs=epsg);target<-sf::st_geometry(layer[i,])
  if(projected) {
    inside<-length(sf::st_intersects(point,target)[[1]])>0
    distance<-as.numeric(sf::st_distance(point,sf::st_boundary(target)))
  } else {
    p<-s2::as_s2_geography(point);g<-sf::st_as_s2(target)
    inside<-geographic_intersects(p,g);distance<-geographic_distance(p,s2::s2_boundary(g))
  }
  details$boundary_distance_m<-distance;details$inside<-inside
  if(distance<=margin)return(check("uncertain","locality_boundary_margin",details))
  check(if(inside)"pass" else "finding",if(inside)"locality_compatible_screening" else "potential_locality_mismatch",details)
}
