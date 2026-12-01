geographic_spatial_settings <- function(d) {
  territorial<-if(is.null(d$territorial_expectation))FALSE else d$territorial_expectation
  if(!is.logical(territorial)||length(territorial)!=1L||is.na(territorial))stop("Invalid territorial expectation")
  context<-if(is.null(d$country_context))"unspecified" else d$country_context
  contract_enum(context,c("unspecified","current","historical"),"country context")
  rules<-geographic_rules()
  margins<-if(is.null(d$spatial_margins))list(country_m=rules$country_margin_m,coast_m=rules$coast_margin_m) else d$spatial_margins
  contract_fields(margins,c("country_m","coast_m"),"spatial margins")
  for(value in margins)if(!is.numeric(value)||length(value)!=1L||!is.finite(value)||value<0)stop("Spatial margins must be finite nonnegative metres")
  list(territorial_expectation=territorial,country_context=context,spatial_margins=margins)
}

geographic_country_resolution <- function(values,reference) {
  supplied<-function(key)!is.null(values[[key]])&&nzchar(coordinate_trim(values[[key]]))
  if(!supplied("country")&&!supplied("country_code"))return(list(outcome="not_applicable",reason="country_not_supplied",units=character()))
  if(is.null(reference)||!isTRUE(reference$available$lookup))return(list(outcome="not_evaluated",reason="country_reference_unavailable",units=character()))
  lookup<-reference$lookup
  code_units<-if(supplied("country_code"))unique(lookup$unit_id[nzchar(lookup$code)&geographic_key(lookup$code,TRUE)==geographic_key(values$country_code,TRUE)]) else NULL
  name_units<-if(supplied("country"))unique(lookup$unit_id[geographic_key(lookup$name)==geographic_key(values$country)]) else NULL
  if(supplied("country_code")&&!length(code_units)||supplied("country")&&!length(name_units))
    return(list(outcome="uncertain",reason="country_unresolved",units=unique(c(code_units,name_units))))
  if(supplied("country_code")&&supplied("country")) {
    units<-intersect(code_units,name_units)
    if(!length(units))return(list(outcome="finding",reason="country_name_code_conflict",units=unique(c(code_units,name_units))))
  } else units<-if(supplied("country_code"))code_units else name_units
  list(outcome=if(length(units)==1L)"pass" else "uncertain",
    reason=if(length(units)==1L)"country_resolved" else "multiple_country_candidates",units=units)
}

geographic_uncertainty <- function(raw,decimal_mark) {
  if(is.null(raw)||!nzchar(coordinate_trim(raw)))return(list(outcome="not_evaluated",reason="coordinate_uncertainty_unknown",value=NULL))
  c<-coordinate_component(raw,decimal_mark,character())
  if(c$status!="valid"||c$value<=0)return(list(outcome="finding",reason="invalid_coordinate_uncertainty",value=NULL))
  list(outcome="pass",reason="positive_uncertainty_metres",value=c$value)
}

geographic_intersects <- function(point,geometry) isTRUE(s2::s2_intersects(point,geometry,options=s2::s2_options(model="closed"))[[1]])
geographic_distance <- function(point,geometry) {
  if(all(s2::s2_is_empty(geometry)))return(Inf)
  as.numeric(s2::s2_distance(point,geometry))
}

#' Screen country and declared environment using an explicit geographic reference
#' @param coordinate Result from check_coordinate_pair().
#' @param values Original optional country, country_code, environment and uncertainty strings.
#' @param reference Prepared/verified reference, or NULL for unavailable evidence.
#' @param environment_values Explicit exact marine/terrestrial source category values.
#' @param territorial_expectation Explicitly assess a land-country expectation offshore.
#' @param country_context unspecified, current or historical territorial context.
#' @param spatial_margins Optional named country_m/coast_m policy margins in metres.
#' @param decimal_mark Explicit decimal mark for supplied uncertainty.
#' @return Original values, GEO-05/06/07/08 assessments, candidate units,
#'   geodesic distances, margins and limitations. No corrections or habitat inference.
#' @export
check_geographic_consistency <- function(coordinate,values=list(),reference=NULL,environment_values=NULL,
  territorial_expectation=FALSE,country_context="unspecified",spatial_margins=NULL,decimal_mark=".") {
  if(!is.list(values)||length(values)&&(is.null(names(values))||anyDuplicated(names(values))||
    any(!names(values)%in%c("country","country_code","environment","uncertainty"))))stop("Invalid geographic values")
  for(value in values)if(!is.null(value))scalar_text(value,"decoded geographic value",empty=TRUE)
  contract_enum(decimal_mark,c(".",","),"decimal mark")
  settings<-geographic_spatial_settings(list(territorial_expectation=territorial_expectation,
    country_context=country_context,spatial_margins=spatial_margins))
  checks<-list();evidence<-list();limitations<-as.character(unlist(geographic_rules()$default_limitations))
  add<-function(id,outcome,reason,severity=NULL,details=list())checks[[id]]<<-coordinate_assessment(id,outcome,reason,severity,details)
  resolution<-geographic_country_resolution(values,reference)
  add("GEO-05",resolution$outcome,resolution$reason,if(resolution$outcome=="finding")"warning" else NULL,list(candidate_units=as.list(resolution$units)))
  uncertainty<-geographic_uncertainty(values$uncertainty,decimal_mark)
  add("GEO-08",uncertainty$outcome,uncertainty$reason,if(uncertainty$outcome=="finding")"warning" else NULL)
  if(is.null(uncertainty$value))limitations<-c(limitations,uncertainty$reason)
  if(country_context=="unspecified")limitations<-c(limitations,"temporal_territory_context_unspecified")
  margins<-list(country=settings$spatial_margins$country_m,coast=settings$spatial_margins$coast_m)
  if(!is.null(uncertainty$value))margins<-lapply(margins,function(m)m+uncertainty$value)
  usable<-is.list(coordinate)&&identical(coordinate$checks[["GEO-04"]]$outcome,"pass")
  point<-if(usable)s2::s2_lnglat(coordinate$components$longitude$value,coordinate$components$latitude$value) else NULL
  ready<-function(layers) !is.null(reference)&&all(vapply(layers,function(l)isTRUE(reference$available[[l]]),logical(1)))
  land<-if(usable&&ready("land"))geographic_intersects(point,reference$geographies$land) else NULL
  if(resolution$outcome=="not_applicable")add("GEO-06","not_applicable","country_not_supplied") else
    if(resolution$outcome!="pass")add("GEO-06","not_evaluated","country_unresolved_or_conflicting") else
      if(!usable)add("GEO-06","not_evaluated","coordinate_prerequisite_missing") else
        if(uncertainty$outcome=="finding")add("GEO-06","not_evaluated","invalid_coordinate_uncertainty") else
          if(!ready(c("countries","land","disputed")))add("GEO-06","not_evaluated","country_spatial_reference_unavailable") else
            if(!isTRUE(land)&&!territorial_expectation)add("GEO-06","not_applicable","offshore_country_expectation_not_declared") else
            if(country_context=="historical")add("GEO-06","uncertain","historical_country_context") else {
              index<-match(resolution$units,reference$layers$countries$unit_id)
              boundary_distance<-geographic_distance(point,reference$geographies$country_boundaries[index])
              country_distance<-geographic_distance(point,reference$geographies$countries[index])
              disputed_distance<-geographic_distance(point,reference$geographies$disputed)
              overlaps<-sum(s2::s2_intersects(point,reference$geographies$countries,options=s2::s2_options(model="closed")))>1L
              evidence$country<-list(boundary_distance_m=boundary_distance,separation_m=country_distance,
                disputed_distance_m=if(is.finite(disputed_distance))disputed_distance else NULL,candidate_units=as.list(resolution$units))
              if(disputed_distance<=margins$country||overlaps)add("GEO-06","uncertain","disputed_or_overlapping_territory") else
                if(boundary_distance<=margins$country||country_distance>0&&country_distance<=margins$country)
                  add("GEO-06","uncertain","country_boundary_margin") else
                    if(geographic_intersects(point,reference$geographies$countries[index]))add("GEO-06","pass","country_compatible_screening") else
                        add("GEO-06","finding","potential_country_mismatch","warning")
            }
  environment<-values$environment
  if(is.null(environment)||!nzchar(coordinate_trim(environment)))add("GEO-07","not_applicable","environment_not_supplied") else {
    expected<-if(!is.null(environment_values)&&identical(environment,environment_values$marine))"marine" else
      if(!is.null(environment_values)&&identical(environment,environment_values$terrestrial))"terrestrial" else NULL
    if(is.null(expected))add("GEO-07","not_evaluated","environment_category_unresolved") else
      if(!usable)add("GEO-07","not_evaluated","coordinate_prerequisite_missing") else
        if(uncertainty$outcome=="finding")add("GEO-07","not_evaluated","invalid_coordinate_uncertainty") else
          if(!ready(c("land","lakes")))add("GEO-07","not_evaluated","environment_reference_unavailable") else {
            coast<-geographic_distance(point,reference$geographies$land_boundary)
            lake_edge<-geographic_distance(point,reference$geographies$lakes_boundary)
            lake<-geographic_intersects(point,reference$geographies$lakes)
            evidence$environment<-list(coast_distance_m=coast,lake_distance_m=if(is.finite(lake_edge))lake_edge else NULL,
              expected=expected,reference_land=isTRUE(land),reference_lake=lake)
            if(lake||lake_edge<=margins$coast)add("GEO-07","uncertain","inland_water_or_boundary") else
              if(coast<=margins$coast)add("GEO-07","uncertain","coastal_margin") else
                if(identical(expected,"terrestrial")==isTRUE(land))add("GEO-07","pass","environment_compatible_screening") else
                  add("GEO-07","finding","potential_environment_mismatch","warning")
          }
  }
  list(original_values=values,checks=checks,margin_m=margins,uncertainty_m=uncertainty$value,
    evidence=evidence,limitations=as.list(unique(limitations)))
}
