test_that("category inventories retain exact codes, counts and source rows", {
  r <- profile_categories(c("01", "1", "01", "", "  ", "NA", "é", "É"))
  expect_equal(vapply(r$inventory, `[[`, character(1), "original_value"), c("01","1","","  ","NA","é","É"))
  expect_equal(vapply(r$inventory, `[[`, numeric(1), "count"), c(2,1,1,1,1,1,1))
  expect_equal(unlist(r$inventory[[1]]$example_rows), c(1,3))
  expect_equal(r$inventory[[1]]$proportion, 0.25)
  expect_equal(r$counts$blank, 1)
  expect_equal(r$counts$whitespace_only, 1)
  expect_equal(r$counts$not_assessed, 6)
  expect_equal(r$inventory[[5]]$classification, "not_assessed")
})

test_that("membership stays exact while formatting matches remain diagnostics", {
  d <- new_category_dictionary(c("marine","terrestrial","A","a"), "Protocol v1")
  r <- profile_categories(c("marine","Marine","marine "," MARINE ","marien","","\t"," a ","NA"), d)
  expect_equal(vapply(r$inventory, `[[`, character(1), "classification"),
    c("allowed","case_variant","whitespace_variant","case_whitespace_variant","unlisted","blank","whitespace_only","whitespace_variant","unlisted"))
  expect_equal(r$counts$allowed, 1)
  expect_equal(unlist(r$inventory[[8]]$candidates), "a")
  ambiguous <- profile_categories(" aA ", new_category_dictionary(c("AA","aa"), "Codes"))
  expect_equal(unlist(ambiguous$inventory[[1]]$candidates), c("AA","aa"))
  expect_equal(ambiguous$counts$allowed, 0)
  expect_equal(profile_categories("É",new_category_dictionary("é","Names"))$counts$unlisted,1)
})

test_that("inventories without dictionaries diagnose variants without claiming validity", {
  r <- profile_categories(c("marine","Marine","marine ","rare"))
  expect_equal(r$counts$not_assessed,4)
  expect_equal(r$counts$allowed,0)
  expect_true(r$inventory[[2]]$case_diagnostic)
  expect_true(r$inventory[[3]]$whitespace_diagnostic)
  expect_false(r$inventory[[4]]$case_diagnostic)
})

test_that("dictionary import preserves values and rejects malformed declarations", {
  expect_error(new_category_dictionary(c("a","a"),"v1"),"duplicate")
  expect_error(new_category_dictionary(c("a",""),"v1"),"blank")
  expect_error(new_category_dictionary(character(),"v1"),"empty")
  expect_error(new_category_dictionary("a",""),"source")
  expect_equal(unlist(category_dictionary_text("01\r\n1\r\n", "codes")$values), c("01","1"))
  expect_error(category_dictionary_text("a\n\nb", "codes"),"blank")
  expect_error(profile_categories(NA_character_),"decoded")
  expect_error(profile_categories("a",cancelled=function()TRUE),"cancelled")
})

test_that("categorical declarations are positional, immutable and stale after parser edits", {
  x <- unit_fixture("habitat,habitat\nmarine,01\nMarine,1\n")
  m <- new_category_mapping(x$table,0,new_category_dictionary("marine","Protocol v1"))
  saved <- save_category_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  expect_equal(saved$revision,2)
  expect_null(x$f$cfg$metadata$category_information)
  expect_equal(category_mappings(saved)[[1]]$column$position,0)
  expect_error(save_category_information(x$repo,x$f$v$version_id,list(m),1,"tester"),"stale")
  p <- saved$parsers;p[[1]]$decimal_mark <- ","
  changed <- save_configuration(x$repo,x$f$v$version_id,parsers=p,metadata=saved$metadata,
    expected_revision=2,actor_id="tester")
  expect_equal(category_mappings(changed)[[1]]$state,"stale")
  expect_equal(unlist(category_mappings(saved)[[1]]$dictionary$values),"marine")
  expect_true(verify_input(x$repo,x$f$v$version_id)$ok)
})

test_that("categorical runs save inventories, diagnostics and frozen dictionary provenance", {
  x <- unit_fixture("habitat,code\nmarine,01\nMarine,1\nmarine ,01\nmarien,1\n,NA\n")
  cfg <- save_category_information(x$repo,x$f$v$version_id,list(
    new_category_mapping(x$table,0,new_category_dictionary(c("marine","terrestrial"),"Protocol v1")),
    new_category_mapping(x$table,1)),1,"tester")
  op <- submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","category-run",families="categories")
  result <- execute_validation_run(x$repo$root,op$operation_id,"category-worker")
  expect_equal(result$status,"completed")
  records <- query_validation_details(x$repo,op$operation_id,"categories",page_size=200)
  expect_equal(records$total,8)
  expect_equal(records$records[[1]]$original_value,"marine")
  expect_equal(records$records[[2]]$classification,"case_variant")
  expect_equal(query_results_issues(x$repo,op$operation_id,"categories")$total,4)
  s <- get_validation_summary(x$repo,op$operation_id)
  ms <- Filter(function(m)m$family=="categories",s$mappings)
  expect_equal(ms[[1]]$summary$counts$allowed,1)
  expect_equal(ms[[2]]$summary$counts$not_assessed,5)
  expect_equal(ms[[1]]$population_count,5)
  expect_equal(unlist(s$run$frozen$configuration$metadata$category_information$mappings[[1]]$dictionary$values),c("marine","terrestrial"))
  expect_equal(query_validation_details(x$repo,op$operation_id,"categories",page=2,page_size=1)$records[[1]]$original_value,"Marine")
  expect_true(verify_input(x$repo,x$f$v$version_id)$ok)
  close_repository(x$repo)
  repo <- open_repository(x$repo$root);on.exit(close_repository(repo),add=TRUE)
  expect_equal(query_validation_details(repo,op$operation_id,"categories",page_size=200)$records,records$records)
})

test_that("category quotas and stale declarations never appear as complete assessments", {
  x <- unit_fixture("habitat\nmarine\nMarine\nmarien\n")
  cfg <- save_category_information(x$repo,x$f$v$version_id,list(new_category_mapping(x$table,0,
    new_category_dictionary("marine","v1"))),1,"tester")
  op <- submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","limited-cat",families="categories",max_output_rows=1)
  expect_equal(execute_validation_run(x$repo$root,op$operation_id,"worker")$status,"completed_with_limitations")
  m <- get_validation_summary(x$repo,op$operation_id)$mappings[[1]]
  expect_equal(m$summary$distinct_values,3)
  expect_equal(m$summary$omitted_inventory,2)
  expect_equal(m$summary$detected_findings,2)
  expect_equal(m$summary$omitted_findings,2)
  expect_equal(m$evaluated_rows,3)
  p<-cfg$parsers;p[[1]]$decimal_mark<-","
  changed<-save_configuration(x$repo,x$f$v$version_id,parsers=p,metadata=cfg$metadata,expected_revision=2,actor_id="tester")
  stale<-submit_validation_run(x$repo,x$f$v$version_id,changed$config_id,"tester","stale-cat",families="categories")
  expect_equal(execute_validation_run(x$repo$root,stale$operation_id,"worker")$status,"completed_with_limitations")
  expect_equal(get_validation_summary(x$repo,stale$operation_id)$mappings[[1]]$evaluated_rows,0)
  cancelled<-submit_validation_run(x$repo,x$f$v$version_id,changed$config_id,"tester","cancel-cat",families="categories")
  expect_equal(cancel_validation_run(x$repo,cancelled$operation_id,"tester")$status,"cancelled")
  expect_equal(query_validation_details(x$repo,cancelled$operation_id,"categories")$total,0)
  invalid<-invalidate_category_sources(list(status="completed",mappings=list(m)),x$table$resource_id)
  expect_length(invalid$mappings[[1]]$rows,0)
  expect_null(invalid$mappings[[1]]$summary)
})

test_that("categorical-only information preparation requests no date or linkage inference", {
  x <- unit_fixture("habitat\nmarine\n")
  r <- prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families="categories")
  expect_null(r$date_fields)
  expect_true(validation_information_covers(r,"categories"))
  expect_error(submit_validation_run(x$repo,x$f$v$version_id,x$f$cfg$config_id,"tester","no-columns",families="categories"),"categorical column")
  expect_equal(nrow(list_validation_runs(x$repo)),0)
})

test_that("cancellation is cooperative and bounded across high-cardinality batches", {
  calls<-0L
  r<-profile_categories(as.character(seq_len(3000)),cancelled=function(){calls<<-calls+1L;FALSE})
  expect_equal(r$distinct_values,3000)
  expect_lt(calls,30)
})
