test_that("wide profiles preserve replicas and units and identify sample conflicts", {
  out<-find_wide_abundance_duplicates(wide_data(),wide_comparison())
  expect_equal(out$matches,list(c(1L,2L)))
  expect_equal(out$conflicts,list(c(1L,2L,4L)))
  expect_equal(out$insufficient,6L)
  expect_equal(out$summary$affected_rows,3L)
  expect_equal(out$summary$coordinate_matching_groups,1L)
  expect_equal(out$summary$comparison_ready_rows,5L)
})
test_that("wide spatial fallback cannot join distinct replicas or known coordinate pairs", {
  x<-wide_data()[rep(1,5),];x$id<-letters[1:5];x$x<-c("12","12","13","","12");x$replica[5]<-"II"
  out<-find_wide_abundance_duplicates(x,wide_comparison())
  expect_true(any(vapply(out$matches,function(g)setequal(g,c(1,2,4)),logical(1))))
  expect_false(any(vapply(out$matches,function(g)all(c(1,3)%in%g)||5%in%g,logical(1))))
  expect_true("locality_only"%in%out$match_precisions)
  d<-wide_comparison();d$constant_crs<-""
  out<-find_wide_abundance_duplicates(wide_data(),d)
  expect_equal(out$match_precisions,"coordinates_datum_unknown")
})
test_that("wide matching uses every taxon literally and treats missing separately from zero", {
  x<-wide_data()[c(1,2),];x$TaxonA<-c("1","1.0")
  out<-find_wide_abundance_duplicates(x,wide_comparison());expect_length(out$matches,0)
  x$TaxonA<-c("1","0");x$TaxonB<-c("1","2")
  expect_length(find_wide_abundance_duplicates(x,wide_comparison())$matches,0)
  d<-wide_comparison();d$assess_conflicts<-FALSE
  expect_length(find_wide_abundance_duplicates(x,d)$conflicts,0)
  expect_equal(find_wide_abundance_duplicates(x,d)$summary$unassessed_conflict_groups,1)
  expect_error(find_wide_abundance_duplicates(x,d,function()TRUE),"cancelled")
})
