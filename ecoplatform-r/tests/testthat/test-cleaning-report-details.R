test_that("report unit associations preserve expressions, row scopes and missing units", {
  f<-unit_fixture("id,length,unit,mass (g),depth\nA,12,mm,2,10\nB,13,cm,3,11\nC,14,,4,12\n")
  mappings<-list(
    new_unit_source_mapping(f$table,1L,list(kind="column",position=2L),confirmation=unit_confirm()),
    new_unit_source_mapping(f$table,3L,list(kind="header",expression="g"),confirmation=unit_confirm()),
    new_unit_source_mapping(f$table,4L,list(kind="unknown"),confirmation=unit_confirm()))
  cfg<-save_configuration(f$repo,f$f$v$version_id,actor_id="tester",expected_revision=f$f$cfg$revision,
    metadata=list(unit_information=list(mappings=mappings)))
  before<-nrow(list_operations(f$repo))
  m<-build_cleaning_report(f$repo,f$f$v$version_id,cfg$config_id)
  expect_length(m$unit_associations,5L)
  expect_equal(vapply(m$unit_associations[1:3],`[[`,character(1),"expression"),c("mm","cm",""))
  expect_equal(lapply(m$unit_associations[1:3],`[[`,"rows"),list(1L,2L,3L))
  expect_equal(m$unit_associations[[4]]$rows,1:3)
  expect_match(m$unit_associations[[5]]$state,"unknown")
  expect_equal(nrow(list_operations(f$repo)),before)
  expect_match(cleaning_report_document(m),"Unit missing",fixed=TRUE)
  # An integrity failure cannot produce apparently resolved row evidence.
  unavailable<-testthat::with_mocked_bindings(
    report_unit_associations(f$repo,m$selected,cfg),verify_input=function(...)list(ok=FALSE))
  expect_match(unavailable[[1]]$state,"integrity failed")
  expect_null(unavailable[[1]]$rows)
})

test_that("all findings and applied changes have readable row evidence", {
  repo<-new_test_repo();f<-cleaning_fixture(repo,paste0("id,place\n",paste0(seq_len(12),'," coast "',collapse="\n"),"\n"))
  p<-cleaning_test_preview(repo,f,1L)
  a<-apply_whitespace_cleaning(repo,p,"Reviewer","report-details")
  pending<-build_cleaning_report(repo,a$version_id,a$config_id)
  expect_true(any(vapply(report_findings(pending),function(x)identical(x[5],"Current state not assessed"),logical(1))))
  execute_validation_run(repo$root,a$operation_id,"report-details-validation")
  m<-build_cleaning_report(repo,a$version_id,a$config_id)
  expect_length(report_findings(m),12L)
  doc<-cleaning_report_document(m)
  body<-strsplit(doc,"## Appendix A",fixed=TRUE)[[1]][1]
  expect_match(body,"row 12",fixed=TRUE)
  expect_match(body,"1-12",fixed=TRUE)
  expect_match(body,"Boundary whitespace",fixed=TRUE)
  expect_false(grepl("first ten",body,fixed=TRUE))
  expect_match(body,"Not returned by current saved assessment",fixed=TRUE)
  expect_false(grepl("No exact row locations saved",body,fixed=TRUE))
  expect_equal(report_rows(c(1,2,3,7,9,10)),"1-3, 7, 9, 10")
})

test_that("inline associations keep measurement fields and explicit row scopes separate", {
  f<-unit_fixture("id,value1,value2\nA,1 mm,2 g\nB,3 cm,4 g\nC,5 mm,6 kg\n")
  m<-new_unit_source_mapping(f$table,c(1L,2L),list(kind="value"),scope=list(rows=list(2L,3L)),confirmation=unit_confirm())
  cfg<-save_unit_information(f$repo,f$f$v$version_id,list(m),f$f$cfg$revision,"tester")
  associations<-build_cleaning_report(f$repo,f$f$v$version_id,cfg$config_id)$unit_associations
  expect_length(associations,4L)
  expect_equal(vapply(associations,`[[`,character(1),"expression"),c("cm","mm","g","kg"))
  expect_equal(lapply(associations,`[[`,"rows"),list(2L,3L,2L,3L))
  expect_match(associations[[1]]$field,"value1")
  expect_match(associations[[4]]$field,"value2")
})
