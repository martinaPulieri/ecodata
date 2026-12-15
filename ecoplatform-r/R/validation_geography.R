# Numeric interpretation is temporary. Never trim or overwrite source values.
coordinate_trim <- function(value) gsub("^[\\h\\v]+|[\\h\\v]+$","",value,perl=TRUE)

coordinate_rules <- function() read_validation_catalogue("geographic-coordinates-1.0","geographic-coordinates-1.0")

coordinate_markers <- function(markers) {
  if(!is.list(markers)||length(markers)&&(is.null(names(markers))||anyDuplicated(names(markers))||
      any(!names(markers)%in%c("latitude","longitude"))))stop("Invalid coordinate missing markers")
  for(role in names(markers)) {
    if(is.list(markers[[role]]))markers[[role]]<-as.character(unlist(markers[[role]],use.names=FALSE))
    contract_texts(markers[[role]],"coordinate missing markers",TRUE)
    if(any(grepl("^[+-]?(?:0+(?:[.,]0*)?|[.,]0+)(?:[eE][+-]?[0-9]+)?$",
      coordinate_trim(markers[[role]]),perl=TRUE)))stop("Numeric zero cannot be a coordinate missing marker")
  }
  markers
}

coordinate_component <- function(raw,decimal_mark,markers) {
  text<-coordinate_trim(raw)
  base<-list(status="missing",value=NULL,reason="missing",outer_whitespace=nzchar(text)&&!identical(text,raw))
  if(!nzchar(text)||raw%in%markers)return(base)
  decimal<-if(decimal_mark==".")"\\." else ","
  numeric_pattern<-paste0("^[+-]?(?:[0-9]+(?:",decimal,"[0-9]*)?|",decimal,"[0-9]+)(?:[eE][+-]?[0-9]+)?$")
  if(!grepl(numeric_pattern,text,perl=TRUE)) {
    # Explicit coordinate notations/units are unsupported, not silently converted.
    numeric_start<-grepl("^[+-]?(?:[0-9]|[.,][0-9])",text,perl=TRUE)
    numeric_only<-grepl("^[+.,0-9eE\\h\\v-]+$",text,perl=TRUE)
    mixed_separators<-numeric_only&&grepl(".",text,fixed=TRUE)&&grepl(",",text,fixed=TRUE)
    hemisphere<-grepl("^[+-]?(?:[0-9]+(?:[.,][0-9]*)?|[.,][0-9]+)[\\h\\v]*[NnSsWwE]$",text,perl=TRUE)
    explicit_form<-numeric_start&&(hemisphere||mixed_separators||
      (grepl("[[:alpha:]°'\"′″]",text,perl=TRUE)&&!numeric_only&&!grepl("^[+-]?0[xX]",text)))
    base$status<-if(explicit_form)"unsupported" else "invalid"
    base$reason<-if(explicit_form)"unsupported_format" else "invalid_numeric"
    return(base)
  }
  value<-suppressWarnings(as.numeric(if(decimal_mark==",")sub(",",".",text,fixed=TRUE) else text))
  if(!is.finite(value)){base$status<-"invalid";base$reason<-"nonfinite_numeric";return(base)}
  base$status<-"valid";base$value<-value;base$reason<-"finite_numeric";base
}

coordinate_assessment <- function(id,outcome,reason,severity=NULL,details=list())
  list(rule_id=id,rule_version=if(id=="GEO-10")"1.1" else "1.0",outcome=outcome,reason=reason,severity=severity,details=details)

coordinate_degree_crs <- function(crs,rules) {
  if(is.null(crs)||!nzchar(coordinate_trim(crs)))return(list(status="missing",original=crs,reason="missing_crs"))
  if(toupper(coordinate_trim(crs))%in%unlist(rules$degree_crs_aliases))
    list(status="supported",original=crs,reason="declared_geographic_degrees") else
    list(status="unsupported",original=crs,reason="unsupported_crs")
}

# When binary rounding lands exactly on the limit, compare decimal magnitudes
# lexically. A value infinitesimally beyond 90/180 must not become a pass.
coordinate_exceeds_bound <- function(raw,value,bound,decimal_mark) {
  if(abs(value)!=bound)return(abs(value)>bound)
  text<-sub("^[+-]","",coordinate_trim(raw))
  if(decimal_mark==",")text<-sub(",",".",text,fixed=TRUE)
  parts<-strsplit(tolower(text),"e",fixed=TRUE)[[1]]
  exponent<-if(length(parts)==2L)as.numeric(parts[[2]]) else 0
  dot<-regexpr(".",parts[[1]],fixed=TRUE)[1]
  fraction<-if(dot<0)0 else nchar(parts[[1]])-dot
  digits<-sub("^0+","",gsub(".","",parts[[1]],fixed=TRUE))
  width<-nchar(digits)+exponent-fraction;limit<-as.character(bound)
  if(width!=nchar(limit))return(width>nchar(limit))
  common<-max(nchar(digits),nchar(limit))
  paste0(digits,strrep("0",common-nchar(digits)))>paste0(limit,strrep("0",common-nchar(limit)))
}

#' Check one decoded coordinate pair without changing or saving source data
#' @param latitude,longitude Original decoded scalar strings, never R NA.
#' @param crs Explicit CRS declaration for this pair; NULL/blank remains unknown.
#' @param decimal_mark Confirmed numeric decimal mark, point or comma.
#' @param missing_markers Optional named list of exact latitude/longitude markers.
#' @return Original strings, temporary numeric components, CRS readiness and one
#'   assessment for each of GEO-01/02/03/04/09. No spatial or calendar assessment.
#' @export
check_coordinate_pair <- function(latitude,longitude,crs=NULL,decimal_mark=".",missing_markers=list()) {
  for(raw in list(latitude,longitude))if(!is.character(raw)||length(raw)!=1L||is.na(raw))stop("Coordinates must be decoded scalar strings, not R NA")
  if(!is.null(crs))scalar_text(crs,"CRS",empty=TRUE)
  contract_enum(decimal_mark,c(".",","),"decimal mark")
  coordinate_pair_assessment(latitude,longitude,crs,decimal_mark,coordinate_markers(missing_markers),coordinate_rules())
}

# Internal fast path: validate shared arguments/rule definitions once per group.
coordinate_pair_assessment <- function(latitude,longitude,crs,decimal_mark,markers,rules) {
  originals<-list(latitude=latitude,longitude=longitude)
  components<-lapply(names(originals),function(role)coordinate_component(originals[[role]],decimal_mark,markers[[role]]))
  names(components)<-names(originals)
  states<-vapply(components,`[[`,character(1),"status")
  missing<-names(states)[states=="missing"]
  crs_state<-coordinate_degree_crs(crs,rules)
  severity<-rules$severities
  checks<-list()
  add<-function(id,outcome,reason,sev=NULL,details=list())checks[[id]]<<-coordinate_assessment(id,outcome,reason,sev,details)
  add("GEO-01",if(crs_state$status=="supported")"pass" else "not_evaluated",crs_state$reason)
  if(length(missing))add("GEO-02","finding",if(length(missing)==2L)"missing_pair" else "incomplete_pair",
    if(length(missing)==2L)severity$missing_pair else severity$incomplete_pair,list(missing_components=as.list(missing))) else
    add("GEO-02","pass","complete_pair")
  if(any(states=="invalid"))add("GEO-03","finding","invalid_numeric",severity$invalid_numeric,components) else
    if(any(states=="unsupported"))add("GEO-03","finding","unsupported_format",severity$unsupported_format,components) else
      if(length(missing))add("GEO-03","not_evaluated","missing_components",details=components) else
        add("GEO-03","pass","finite_numeric_components",details=components)
  if(crs_state$status!="supported")add("GEO-04","not_evaluated",crs_state$reason) else
    if(!all(states=="valid"))add("GEO-04","not_evaluated","unusable_components") else {
      outside<-Filter(function(role)coordinate_exceeds_bound(originals[[role]],components[[role]]$value,
        rules$bounds[[role]],decimal_mark),names(components))
      if(length(outside))add("GEO-04","finding","out_of_range",severity$out_of_range,list(components=outside,bounds=rules$bounds)) else
        add("GEO-04","pass","within_inclusive_bounds",details=list(bounds=rules$bounds))
    }
  spaced<-names(Filter(function(c)isTRUE(c$outer_whitespace),components))
  if(length(spaced))add("GEO-09","finding","outer_whitespace",severity$outer_whitespace,list(components=as.list(spaced))) else
    add("GEO-09","pass","no_nonempty_outer_whitespace")
  list(original_values=originals,components=components,crs=crs_state,checks=checks)
}
