test_that("century policies assess abbreviated years without altering their originals", {
  assess<-function(value,policy=NULL)check_date_calendar(list(value=value),"dmy-slash-yy",TRUE,century_policy=policy)
  expect_equal(assess("24/05/11")$reason,"century_unspecified")
  expect_equal(assess("24/05/11",list(mode="unspecified"))$calendar_status,"not_fully_assessable")
  for(century in c(1900,2000)) {
    a<-assess("24/05/11",list(mode="fixed",century=century))
    expect_equal(a$calendar_status,"valid")
    expect_equal(a$components$year$value,century+11)
    expect_equal(a$components$year$original,"11")
    expect_equal(a$original_values$value,"24/05/11")
    expect_equal(a$year_resolution$interpreted_year,century+11)
    expect_equal(a$century_policy,list(century=century,mode="fixed"))
    expect_false(a$value_conversion)
  }
  expect_equal(assess("29/02/00",list(mode="fixed",century=1900))$calendar_status,"invalid")
  expect_equal(assess("29/02/00",list(mode="fixed",century=2000))$calendar_status,"valid")
  expect_equal(assess("31/04/11",list(mode="fixed",century=2000))$calendar_status,"invalid")
  for(case in list(c("01/01/00",2000),c("31/12/49",2049),c("01/01/50",1950),c("31/12/99",1999))) {
    a<-assess(case[[1]],list(mode="cutoff",cutoff=49))
    expect_equal(a$components$year$value,as.numeric(case[[2]]))
  }
  expect_equal(assess(" 24/05/11",list(mode="fixed",century=2000))$classification,"format_mismatch")
  expect_equal(assess("",list(mode="fixed",century=2000))$classification,"missing")
  expect_equal(check_date_calendar(list(value="24/05/11"),"dmy-slash-yy",FALSE,
    century_policy=list(mode="fixed",century=2000))$reason,"format_not_confirmed")
})

test_that("invalid and inapplicable century policies are rejected", {
  table<-new_validation_table("v","r","date")
  mapping<-function(policy,pattern="dmy-slash-yy")new_date_mapping(table,"m","date",c(value=0),"user","tester","Reviewed",TRUE,
    declared_pattern=pattern,century_policy=policy)
  for(p in list(list(mode="guess"),list(mode="fixed"),list(mode="fixed",century=2011),
    list(mode="fixed",century=NA_real_),list(mode="fixed",century="2000"),
    list(mode="cutoff",cutoff=-1),list(mode="cutoff",cutoff=99),list(mode="cutoff",cutoff=49.5),
    list(mode="cutoff",cutoff=Inf),list(mode="unspecified",cutoff=49),list(mode=c("fixed","cutoff")),
    list(mode="fixed",century=2000,unexpected=TRUE)))expect_error(mapping(p),"[Cc]entury|cutoff")
  expect_error(mapping(list(mode="fixed",century=2000),"dmy-slash"),"two-digit")
  expect_error(check_date_calendar(list(value="1800-01-01"),"ymd-dash",TRUE,
    century_policy=list(mode="fixed",century=2000)),"two-digit")
  old<-mapping(NULL)
  expect_null(old$century_policy)
  expect_silent(validate_date_mapping(old))
  expect_silent(validate_date_mapping(mapping(list(mode="fixed",century=2000))))
})

test_that("saved century policies freeze into runs and survive a changed configuration", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("date\n24/05/11\n29/02/00\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  d<-list(table_id=request$preparation$tables[[1]]$table_id,columns=c(value=0),pattern_id="dmy-slash-yy",
    century_policy=list(mode="fixed",century=2000))
  cfg<-save_date_declarations(repo,request,list(d),"tester")
  expect_equal(cfg$validation_spec$date_mappings[[1]]$century_policy,list(century=2000,mode="fixed"))
  f$cfg<-cfg;id<-calendar_run(repo,f,"century-2000")
  rows<-query_validation_details(repo,id,"calendar")$records
  expect_equal(vapply(rows,`[[`,character(1),"status"),c("valid_date","valid_date"))
  expect_equal(rows[[1]]$assessment$year_resolution$interpreted_year,2011)
  expect_equal(rows[[1]]$original_values$value,"24/05/11")
  expect_equal(get_validation_run(repo,id)$frozen$calendar_rules$version,"calendar-rules-1.1")
  request<-prepare_date_information(repo,f$v$version_id,cfg$config_id);d$century_policy$century<-1900
  f$cfg<-save_date_declarations(repo,request,list(d),"tester")
  newer<-calendar_run(repo,f,"century-1900")
  expect_equal(query_validation_details(repo,newer,"calendar")$records[[2]]$status,"impossible_date")
  expect_equal(query_validation_details(repo,id,"calendar")$records[[2]]$status,"valid_date")
  expect_equal(get_configuration(repo,cfg$config_id)$validation_spec$date_mappings[[1]]$century_policy$century,2000)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})
