test_that("automatic comparison accounts for every non-ID column without manual taxon selection", {
  x<-sample_data();d<-sample_comparison()
  validated<-validate_sample_content_comparison(d,list(headers=as.list(names(x))))
  expect_equal(validated$columns$values,7:10)
  expect_equal(validated$record_id_columns,0L)
  out<-find_sample_content_duplicates(x,validated)
  expect_equal(out$matches,list(c(1L,2L)))
  expect_equal(out$conflicts,list(c(1L,2L,4L,6L)))
  expect_length(out$insufficient,0L)
  expect_equal(out$summary$comparison_ready_rows,6L)
  expect_true(1L%in%out$incomplete_rows)
  x$note[2]<-"revised"
  expect_length(find_sample_content_duplicates(x,d)$matches,0)
})

test_that("automatic comparison completes a readable header-only table", {
  out<-find_sample_content_duplicates(sample_data()[FALSE,],sample_comparison())
  expect_equal(out$summary$assessed_rows,0L)
  expect_length(out$matches,0L);expect_length(out$insufficient,0L)
})
test_that("automatic comparison preserves replica identity and coordinate fallback", {
  x<-sample_data()[rep(1,5),];x$id<-letters[1:5]
  x$x<-c("12","12","13","","12");x$replica[5]<-"III"
  out<-find_sample_content_duplicates(x,sample_comparison())
  expect_true(any(vapply(out$matches,function(g)setequal(g,c(1,2,4)),logical(1))))
  expect_false(any(vapply(out$matches,function(g)all(c(1,3)%in%g)||5%in%g,logical(1))))
  expect_true("locality_only"%in%out$match_precisions)
  x$replica[1]<-""
  expect_true(1L%in%find_sample_content_duplicates(x,sample_comparison())$insufficient)
  expect_error(find_sample_content_duplicates(x,sample_comparison(),function()TRUE),"cancelled")
  d<-sample_comparison();d$constant_crs<-"NA";d$missing_markers<-list("NA")
  expect_equal(find_sample_content_duplicates(sample_data(),d)$match_precisions,"coordinates_datum_unknown")
})
test_that("automatic blanks remain literal and all-missing content is insufficient", {
  x<-sample_data()[c(1,2),];x$TaxonA<-c("0","")
  out<-find_sample_content_duplicates(x,sample_comparison())
  expect_length(out$matches,0);expect_equal(out$conflicts,list(c(1L,2L)))
  x[,8:11]<-""
  expect_equal(find_sample_content_duplicates(x,sample_comparison())$insufficient,c(1L,2L))
  d<-sample_comparison();d$record_id_columns<-3L
  expect_error(validate_sample_content_comparison(d,list(headers=as.list(names(x)))),"ID|context")
  d<-sample_comparison();d$columns$context<-7:10
  expect_error(validate_sample_content_comparison(d,list(headers=as.list(names(x)))),"remaining|content")
})
