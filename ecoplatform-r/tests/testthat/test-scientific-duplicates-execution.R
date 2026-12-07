test_that("scientific managed runs save distinct match/conflict/missing evidence and unique row totals", {
  repo <- new_test_repo();f <- full_fixture(repo,write_fixture(paste0('id,taxon,date,place,replicate,value\n',
    '1,Q,2020,A,1,5\n2,Q,2020,A,1,5\n3,Q,2020,A,1,7\n4,Q,2020,A,2,5\n5,Q,2020,,1,5\n')))
  expect_true(exists("save_scientific_duplicate_declarations",mode="function"))
  if(!exists("save_scientific_duplicate_declarations",mode="function"))return()
  req <- prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  cfg <- save_scientific_duplicate_declarations(repo,req,list(list(table_id=req$preparation$tables[[1]]$table_id,
    profile="abundance",assess_conflicts=TRUE,columns=list(taxon=1L,date=2L,location=3L,context=4L,values=5L),
    location_precision="locality")),"tester",TRUE)
  before <- get_input(repo,f$v$version_id)$resources$sha256
  expect_error(op <- submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","scientific",0L,
    families="scientific_duplicates"),NA)
  if(!exists("op"))return()
  execute_validation_run(repo$root,op$operation_id,"scientific-worker")
  result <- get_validation_result(repo,op$operation_id)$families$scientific_duplicates
  expect_equal(result$status,"completed",info=result$error)
  s <- get_validation_summary(repo,op$operation_id)$scientific_duplicate_counts
  expect_equal(s$matching_groups,1L);expect_equal(s$matching_rows,2L)
  expect_equal(s$conflicting_groups,1L);expect_equal(s$conflicting_rows,3L)
  expect_equal(s$affected_rows,3L);expect_equal(s$insufficient_rows,1L)
  expect_equal(query_validation_details(repo,op$operation_id,"scientific_duplicates",status="matching")$total,1L)
  expect_equal(query_validation_details(repo,op$operation_id,"scientific_duplicates",status="conflicting")$total,1L)
  d <- query_validation_details(repo,op$operation_id,"scientific_duplicates",status="insufficient")$records[[1]]
  expect_equal(unlist(d$row_numbers),5L)
  groups <- query_validation_details(repo,op$operation_id,"scientific_duplicates",status="matching")$records
  expect_equal(groups[[1]]$original_rows[[1]][[1]],"1")
  expect_equal(groups[[1]]$original_rows[[2]][[1]],"2")
  expect_equal(query_validation_details(repo,op$operation_id,"findings")$total,3L)
  expect_equal(get_input(repo,f$v$version_id)$resources$sha256,before)
  reopened <- open_repository(repo$root);on.exit(close_repository(reopened),add=TRUE)
  expect_equal(get_validation_summary(reopened,op$operation_id)$scientific_duplicate_counts$affected_rows,3L)
  expect_equal(nrow(list_configurations(repo,f$v$version_id)),2L)
})

test_that("unconfirmed tables are not clean results and scientific groups never cross tables", {
  repo <- new_test_repo();f <- full_fixture(repo,write_fixture('taxon,date,place,value\nQ,2020,A,5\nQ,2020,A,5\n'))
  expect_error(op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","scientific-unconfirmed",0L,
    families="scientific_duplicates"),NA)
  if(!exists("op"))return()
  execute_validation_run(repo$root,op$operation_id,"unconfirmed-worker")
  expect_equal(get_validation_run(repo,op$operation_id)$status,"completed_with_limitations")
  expect_equal(query_validation_details(repo,op$operation_id,"scientific_duplicates")$total,0L)
  expect_equal(get_validation_result(repo,op$operation_id)$families$scientific_duplicates$mappings[[1]]$status,"not_evaluated")
})
