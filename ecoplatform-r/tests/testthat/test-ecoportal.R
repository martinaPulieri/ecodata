test_that("an empty EcoPortal key never sends a request or becomes a fake dictionary", {
  calls<-0L
  transport<-function(...) { calls<<-calls+1L;stop("Network must not run") }
  r<-ecoportal_catalogue(api_key="",transport=transport)
  expect_equal(r$status,"not_configured")
  expect_length(r$vocabularies,0)
  d<-ecoportal_dictionary("HABITAT",api_key="",transport=transport)
  expect_equal(d$status,"not_configured")
  expect_null(d$dictionary)
  expect_equal(calls,0)
})

ecoportal_test_transport <- function(url,api_key) {
  if(grepl("/ontologies$",url))return(list(list(acronym="HABITAT",name="Test habitat vocabulary",
    `@id`="https://data.ecoportal.lifewatch.eu/ontologies/HABITAT")))
  if(grepl("/latest_submission$",url))return(list(submissionId=7,version="test-v1",released="2026-01-01"))
  if(grepl("page=1&",url,fixed=TRUE))return(list(page=1,pageCount=2,totalCount=2,nextPage=2,
    collection=list(list(`@id`="urn:test:marine",prefLabel="marine",synonym=list("ocean")))))
  list(page=2,pageCount=2,totalCount=2,nextPage=NULL,collection=list(list(`@id`="urn:test:terrestrial",prefLabel="terrestrial")))
}

test_that("EcoPortal exact dictionaries preserve provenance and exclude synonym acceptance", {
  r<-ecoportal_catalogue(api_key="test-key",transport=ecoportal_test_transport)
  expect_equal(r$status,"available")
  expect_equal(r$vocabularies[[1]]$acronym,"HABITAT")
  d<-ecoportal_dictionary("HABITAT",api_key="test-key",transport=ecoportal_test_transport)
  expect_equal(d$status,"available")
  expect_setequal(unlist(d$dictionary$values),c("marine","urn:test:marine","terrestrial","urn:test:terrestrial"))
  expect_equal(d$dictionary$reference$provider,"EcoPortal")
  expect_equal(d$dictionary$reference$submission_id,7)
  expect_equal(d$dictionary$reference$version,"test-v1")
  expect_false(grepl("test-key",json_text(d),fixed=TRUE))
  expect_equal(profile_categories(c("marine","ocean"),d$dictionary)$counts$unlisted,1)
  expect_silent(validate_category_dictionary(d$dictionary))
})

test_that("EcoPortal refuses changing pagination totals, repeated concepts and wrong pages", {
  for(fault in c("shrinking_pages","wrong_page","duplicate_concept","missing_concept")){
    transport<-function(url,api_key){
      r<-ecoportal_test_transport(url,api_key)
      if(grepl("page=1&",url,fixed=TRUE)&&fault=="shrinking_pages")r$pageCount<-3L
      if(grepl("page=2&",url,fixed=TRUE)){
        if(fault=="wrong_page")r$page<-1L
        if(fault=="duplicate_concept")r$collection[[1]][["@id"]]<-"urn:test:marine"
        if(fault=="missing_concept")r$totalCount<-3L
      }
      r
    }
    r<-ecoportal_dictionary("HABITAT",api_key="test-key",transport=transport)
    expect_equal(r$status,"unavailable",info=fault)
    expect_null(r$dictionary,info=fault)
  }
})

test_that("EcoPortal never certifies truncated or malformed remote dictionaries", {
  limited<-ecoportal_dictionary("HABITAT",api_key="test-key",transport=ecoportal_test_transport,max_pages=1)
  expect_equal(limited$status,"unavailable")
  expect_null(limited$dictionary)
  failed<-ecoportal_catalogue(api_key="secret",transport=function(...)stop("server error with secret"))
  expect_equal(failed$status,"unavailable")
  expect_false(grepl("secret",failed$reason,fixed=TRUE))
  bad<-ecoportal_dictionary("HABITAT",api_key="key",transport=function(url,api_key){
    if(grepl("latest_submission",url))list(submissionId=1) else list(collection=list(list(prefLabel="marine")),nextPage=NULL,pageCount=1)
  })
  expect_equal(bad$status,"unavailable")
  expect_null(bad$dictionary)
  expect_error(ecoportal_dictionary("../private",api_key="key"),"acronym")
})
