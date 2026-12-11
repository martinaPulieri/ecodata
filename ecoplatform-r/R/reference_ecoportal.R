# Read-only OntoPortal REST adapter. Keys travel in an Authorization header only;
# they never enter configuration snapshots, request URLs, findings or logs.
ecoportal_base_url <- function() {
  base<-sub("/+$","",Sys.getenv("ECOPORTAL_API_URL","https://data.ecoportal.lifewatch.eu"))
  if(!grepl("^https://[A-Za-z0-9.-]+(?::[0-9]+)?(?:/[A-Za-z0-9._~-]+)*$",base,perl=TRUE))
    stop("EcoPortal requires an HTTPS API base URL without credentials or query parameters")
  base
}

ecoportal_http <- function(url,api_key) {
  path<-tempfile("ecoportal-response-");on.exit(unlink(path),add=TRUE)
  old<-options(timeout=15);on.exit(options(old),add=TRUE)
  ok<-suppressWarnings(tryCatch(utils::download.file(url,path,method="libcurl",quiet=TRUE,mode="wb",
    headers=c(Accept="application/json",Authorization=paste0("apikey token=",api_key))),error=function(e)1L))
  if(ok!=0L||!file.exists(path)||file.info(path)$size>8*1024^2)stop("EcoPortal request unavailable")
  jsonlite::fromJSON(path,simplifyVector=FALSE)
}

ecoportal_unavailable <- function(status="unavailable")list(status=status,
  reason=if(status=="not_configured")"EcoPortal connection is not configured; controlled-vocabulary membership was not assessed." else
    "The EcoPortal vocabulary could not be retrieved completely; membership was not assessed.",
  vocabularies=list(),dictionary=NULL)

ecoportal_acronym <- function(acronym) {
  scalar_text(acronym,"EcoPortal acronym")
  if(!grepl("^[A-Za-z0-9][A-Za-z0-9_-]*$",acronym))stop("Invalid EcoPortal acronym")
  acronym
}

#' List controlled vocabularies available through EcoPortal
#' @param api_key API key; defaults to ECOPORTAL_API_KEY, empty by default.
#' @param transport Read-only JSON transport taking url and api_key.
#' @return Availability, reason and vocabulary records. Empty keys never send a
#'   network request. Transport failures are sanitised and never imply validity.
#' @export
ecoportal_catalogue <- function(api_key=Sys.getenv("ECOPORTAL_API_KEY",""),transport=ecoportal_http) {
  if(!nzchar(trimws(api_key)))return(ecoportal_unavailable("not_configured"))
  tryCatch({
    base<-ecoportal_base_url();raw<-transport(paste0(base,"/ontologies"),api_key)
    if(!is.list(raw)||!length(raw)||!is.null(raw$errors)||!is.null(raw$collection))stop("Invalid vocabulary list")
    records<-lapply(raw,function(v){
      id<-ecoportal_acronym(v$acronym);scalar_text(v$name,"EcoPortal vocabulary name")
      list(acronym=id,name=v$name,uri=paste0(base,"/ontologies/",id))
    })
    if(anyDuplicated(vapply(records,`[[`,character(1),"acronym")))stop("Repeated vocabulary IDs")
    records<-records[order(vapply(records,`[[`,character(1),"name"),method="radix")]
    list(status="available",reason="EcoPortal vocabulary list retrieved.",vocabularies=records)
  },error=function(e)ecoportal_unavailable())
}

#' Retrieve a complete, versioned EcoPortal dictionary
#' @param acronym Exact EcoPortal vocabulary acronym.
#' @param api_key API key, read from ECOPORTAL_API_KEY by default.
#' @param transport Read-only JSON transport taking url and api_key.
#' @param max_pages Upper bound for complete retrieval; exceeding it refuses
#'   the dictionary rather than certifying an assessed prefix.
#' @param scope Requested all or life_stage concept scope. TRAITS_THES retrieval
#'   remains unassessed until its SKOS concept set and selected scope are verified.
#' @return Availability and immutable dictionary, or an explicit limitation.
#'   Preferred labels and concept URIs are accepted exactly; synonyms are not.
#' @export
ecoportal_dictionary <- function(acronym,api_key=Sys.getenv("ECOPORTAL_API_KEY",""),
  transport=ecoportal_http,max_pages=20L,scope="all") {
  ecoportal_acronym(acronym)
  scope<-ecoportal_scope(acronym,scope)
  max_pages<-integer_bound(max_pages,"EcoPortal page limit",100L)
  if(!nzchar(trimws(api_key)))return(ecoportal_unavailable("not_configured"))
  if(identical(acronym,"TRAITS_THES")){
    result<-ecoportal_unavailable()
    result$reason<-paste("TRAITS_THES SKOS concept retrieval and the requested scope require verification;",
      "controlled-vocabulary membership was not assessed.")
    return(result)
  }
  tryCatch({
    base<-ecoportal_base_url();root<-paste0(base,"/ontologies/",acronym)
    submission<-transport(paste0(root,"/latest_submission"),api_key)
    id<-submission$submissionId
    if(!is.numeric(id)||length(id)!=1L||is.na(id)||id<1||id!=floor(id))stop("Missing vocabulary version")
    values<-character();page<-1L;visited<-integer();concept_ids<-character()
    expected_pages<-NULL;expected_total<-NULL
    repeat {
      if(page>max_pages||page%in%visited)stop("Incomplete vocabulary pagination")
      visited<-c(visited,page)
      data<-transport(paste0(root,"/classes?page=",page,"&pagesize=500&include=prefLabel"),api_key)
      valid_count<-function(x) is.numeric(x)&&length(x)==1L&&!is.na(x)&&is.finite(x)&&x>=1&&x==floor(x)
      if(!is.list(data$collection)||!length(data$collection)||!valid_count(data$pageCount)||
        !valid_count(data$page)||data$page!=page||!valid_count(data$totalCount))stop("Invalid vocabulary page")
      if(is.null(expected_pages)){
        expected_pages<-data$pageCount;expected_total<-data$totalCount
        if(expected_pages>max_pages||expected_total>10000L)stop("Vocabulary dictionary quota exceeded")
      }
      if(data$pageCount!=expected_pages||data$totalCount!=expected_total||page>expected_pages)
        stop("Vocabulary pagination changed")
      for(concept in data$collection){
        scalar_text(concept[["@id"]],"concept URI")
        if(concept[["@id"]]%in%concept_ids)stop("Repeated concept URI")
        concept_ids<-c(concept_ids,concept[["@id"]])
        labels<-concept$prefLabel
        if(is.list(labels))labels<-unlist(labels,use.names=FALSE)
        if(!is.character(labels)||!length(labels)||anyNA(labels)||any(!nzchar(category_trim(labels))))stop("Missing preferred label")
        values<-c(values,labels,concept[["@id"]])
      }
      values<-unique(values)
      if(length(values)>10000L||sum(nchar(values,type="bytes"))>1024^2)stop("Vocabulary dictionary quota exceeded")
      if(length(concept_ids)>expected_total)stop("Inconsistent concept count")
      if(page==expected_pages){
        if(!is.null(data$nextPage)||length(concept_ids)!=expected_total)stop("Incomplete vocabulary pagination")
        break
      }
      if(!is.numeric(data$nextPage)||length(data$nextPage)!=1L||is.na(data$nextPage)||data$nextPage!=page+1L)stop("Missing vocabulary page")
      page<-data$nextPage
    }
    # Classes use the latest-submission route; reject a publication during paging.
    after<-transport(paste0(root,"/latest_submission"),api_key)
    if(!contract_equal(submission,after))stop("Vocabulary version changed during retrieval")
    reference<-list(provider="EcoPortal",acronym=acronym,submission_id=id,
      version=if(is.null(submission$version))as.character(id) else as.character(submission$version),
      retrieved_at=utc_now(),uri=root,api_base_url=base,
      accepted_values="Exact preferred labels and concept URIs; no synonym expansion")
    dictionary<-new_category_dictionary(values,paste("EcoPortal",acronym,"submission",id),reference=reference)
    list(status="available",reason="Complete EcoPortal dictionary snapshot retrieved.",dictionary=dictionary)
  },error=function(e)ecoportal_unavailable())
}
