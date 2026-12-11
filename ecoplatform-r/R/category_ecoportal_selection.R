# A configured reference is a requested selection, never a fetched dictionary.
category_available_vocabularies <- function(catalogue) {
  records<-catalogue$vocabularies
  if(is.null(records))records<-list()
  if(!"TRAITS_THES"%in%vapply(records,`[[`,character(1),"acronym"))
    records<-c(records,list(list(acronym="TRAITS_THES",name="Traits Thesaurus",
      uri="https://ecoportal.lifewatch.eu/ontologies/TRAITS_THES",origin="configured_reference")))
  records
}

category_lifestage_column <- function(column) {
  name<-column$original_header
  !is.null(name)&&identical(category_fold(gsub("[ _-]","",name)),"lifestage")
}

category_default_vocabulary <- function(column,vocabulary=NULL) {
  if(!is.null(vocabulary)&&nzchar(vocabulary$acronym))return(vocabulary$acronym)
  if(category_lifestage_column(column))"TRAITS_THES" else ""
}

ecoportal_scope <- function(acronym,scope="all") {
  scope<-contract_enum(scope,c("all","life_stage"),"EcoPortal scope")
  if(scope=="life_stage"&&!identical(acronym,"TRAITS_THES"))stop("Life-stage scope requires TRAITS_THES")
  scope
}

category_default_scope <- function(column,acronym,vocabulary=NULL) {
  if(!is.null(vocabulary$scope))return(ecoportal_scope(acronym,vocabulary$scope))
  if(identical(acronym,"TRAITS_THES")&&category_lifestage_column(column))"life_stage" else "all"
}

ecoportal_scope_label <- function(scope) {
  if(identical(scope,"life_stage"))"Life-stage concepts only (selection pending verification)" else "All concepts"
}

category_ecoportal_status <- function(catalogue) {
  connected<-identical(catalogue$status,"available")
  text<-if(connected)"EcoPortal · Connected" else if(identical(catalogue$status,"not_configured"))
    "EcoPortal · API key not configured" else "EcoPortal · Connection unavailable"
  shiny::span(class=paste("category-ecoportal-status",if(connected)"connected" else "unavailable"),role="status",text)
}
