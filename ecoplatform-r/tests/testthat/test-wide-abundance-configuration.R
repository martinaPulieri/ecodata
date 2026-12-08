test_that("wide declarations require replica and unit decisions and unambiguous taxa", {
  x<-wide_data();d<-wide_comparison()
  expect_equal(validate_wide_abundance(d,x)$layout,"wide")
  d$columns$replica<-NULL
  expect_error(validate_wide_abundance(d,x),"replica")
  d$replica_presence<-"none";expect_equal(validate_wide_abundance(d,x)$replica_presence,"none")
  d$columns$unit<-NULL;expect_error(validate_wide_abundance(d,x),"unit")
  d$constant_unit<-"counts";expect_equal(validate_wide_abundance(d,x)$constant_unit,"counts")
  names(x)[9]<-names(x)[8];expect_error(validate_wide_abundance(d,x),"taxon")
})
test_that("wide confirmed mappings are saved and guarded without requiring one taxon column", {
  repo<-new_test_repo();f<-wide_fixture(repo)
  c<-scientific_duplicate_comparisons(f$cfg)[[1]]
  expect_equal(c$layout,"wide");expect_equal(unlist(c$columns$replica),3L)
  expect_equal(c$constant_crs,"Gauss Boaga")
  expect_equal(c$status,"confirmed")
  expect_equal(unlist(c$record_id_columns),0L)
  r<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="duplicate_check")
  d<-wide_comparison();d$table_id<-r$preparation$tables[[1]]$table_id;d$record_id_columns<-3L
  expect_error(save_scientific_duplicate_declarations(repo,r,list(d),"tester",TRUE),"Record ID")
})
