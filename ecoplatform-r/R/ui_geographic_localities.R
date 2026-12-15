# Read only the small manifest in Shiny. Geometry and byte verification belong
# to the worker; advertised availability is never presented as a verified pass.
geographic_reference_readiness <- function(root,crs,type="unspecified") {
  unavailable<-list(status="Unavailable",reference_id="Not supplied",sources=character(),reason="No compatible locality reference configured")
  if(is.null(root)||!nzchar(trimws(root)))return(unavailable)
  if(identical(crs,"column"))return(list(status="Depends on each record's declared CRS",reference_id="Per-record CRS",
    sources=character(),reason="Compatible reference coverage is assessed separately for each record"))
  snapshot<-freeze_geography_reference(root)
  if(!is.null(snapshot$manifest$unavailable_reason)) {
    unavailable$reason<-snapshot$manifest$unavailable_reason;return(unavailable)
  }
  role<-paste0("places_",sub("EPSG:","",toupper(trimws(crs)),fixed=TRUE))
  products<-Filter(function(p)identical(p$role,role)&&
    (type=="unspecified"||type%in%unlist(p$locality_types)),snapshot$manifest$products)
  if(!length(products))return(unavailable)
  list(status="Available in manifest — verified when checks run",reference_id=snapshot$manifest$reference_id,
    sources=unique(as.character(unlist(lapply(products,function(p)c(p$publisher,p$source_release))))),
    reason="Reference geometry and hashes are checked by the validation worker")
}

geographic_reference_readiness_ui <- function(root,crs,type) {
  ready<-tryCatch(geographic_reference_readiness(root,crs,type),error=function(e)
    list(status="Unavailable",reference_id="Not supplied",reason=conditionMessage(e)))
  shiny::div(class="geographic-readiness",
    shiny::h4("Reference readiness"),shiny::p(ready$status),
    shiny::p(class="field-help",paste(ready$reference_id,paste(ready$sources,collapse=" · "),sep=" · ")),
    shiny::p(class="field-help",ready$reason))
}

geographic_default_reference_root <- function() {
  configured<-Sys.getenv("ECODATA_GEOGRAPHIC_REFERENCE_ROOT",unset="")
  if(nzchar(configured))return(configured)
  local<-file.path(Sys.getenv("LOCALAPPDATA",unset=path.expand("~/.local/share")),
    "ecodata","reference-cache",c("italy-veneto-1.1-ready","italy-veneto-1.0-ready"))
  installed<-local[file.exists(file.path(local,"geographic-reference-manifest.json"))]
  if(length(installed))installed[[1]] else ""
}

geographic_locality_result_fields <- function(row) {
  d<-row$checks[["GEO-10"]]$details
  text<-function(x)if(is.null(x))"Not assessed" else paste(unlist(x),collapse="; ")
  data.frame(`Matched locality`=text(d$name),`Locality type`=text(d$locality_type),
    `Reference feature`=text(d$feature_id),`Reference release`=text(d$source_release),
    `Boundary distance (m)`=text(d$boundary_distance_m),`Locality margin (m)`=text(d$margin_m),
    check.names=FALSE)
}
