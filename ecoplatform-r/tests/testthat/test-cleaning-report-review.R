test_that("equivalent scientific settings compare after resource identities change", {
  a<-list(parsers=setNames(list(list(delimiter=",",encoding="UTF-8")),"resource_aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"))
  b<-list(parsers=setNames(list(list(delimiter=",",encoding="UTF-8")),"resource_bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"))
  expect_identical(report_method_settings(a, "resource_aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"),
    report_method_settings(b, "resource_bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"))
})

test_that("an entirely failed family keeps its saved explanation without mappings", {
  repo<-new_test_repo()
  f<-testthat::with_mocked_bindings(cleaning_fixture(repo),
    run_structure_family=function(...)stop("Injected missing scientific prerequisite"))
  m<-build_cleaning_report(repo,f$v$version_id,f$cfg$config_id)
  expect_true("structure"%in%m$current$family_states$family)
  expect_match(paste(m$current$family_states$reason,collapse=" "),"Injected missing scientific prerequisite",fixed=TRUE)
  expect_match(cleaning_report_document(m),"Injected missing scientific prerequisite",fixed=TRUE)
})
