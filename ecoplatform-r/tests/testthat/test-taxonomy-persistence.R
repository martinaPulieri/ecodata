test_that("taxonomy family is implemented without invented row classifications", {
  expect_true(exists("run_taxonomy_family",mode="function"))
  expect_true(exists("invalidate_taxonomy_sources",mode="function"))
})

test_that("header-only duplicate labels retain exact column targets after reopen", {
  x<-taxonomy_execution_fixture("quercus Robur,quercus Robur\n", "headers",c(0L,1L))
  id<-taxonomy_execute(x)
  m<-get_validation_result(x$repo,id)$families$taxonomy$mappings[[1]]
  expect_equal(m$summary$assessed_items,2)
  expect_equal(m$summary$distinct_labels,1)
  expect_equal(m$summary$flagged_labels,1)
  expect_equal(m$status,"completed")
  expect_length(m$rows,0)
  fs<-query_validation_details(x$repo,id,"taxonomy")
  expect_gt(fs$total,0)
  f<-fs$records[[1]]
  expect_equal(f$original_value,"quercus Robur")
  expect_equal(unlist(f$row_locators),paste0(x$table$table_id,":column:",0:1))
  expect_true(all(vapply(f$targets,function(t)is.null(t$row_number),logical(1))))
  expect_equal(DBI::dbGetQuery(x$repo$con,"SELECT count(*) n FROM validation_rows WHERE operation_id=?",params=list(id))$n,0)
  root<-x$repo$root;close_repository(x$repo);repo<-open_repository(root);on.exit(close_repository(repo))
  expect_equal(query_validation_details(repo,id,"taxonomy")$records,fs$records)
})

test_that("repeated values preserve originals and distinct flagged counts", {
  original<-" quercus Robur "
  x<-taxonomy_execution_fixture(paste0("name\n",original,"\n",original,"\nQuercus robur\n"))
  id<-taxonomy_execute(x,families=c("taxonomy","structure","duplicates"))
  m<-get_validation_result(x$repo,id)$families$taxonomy$mappings[[1]]
  expect_equal(m$summary$assessed_items,3)
  expect_equal(m$summary$distinct_labels,2)
  expect_equal(m$summary$flagged_labels,1)
  expect_equal(m$summary$no_issues,1)
  expect_gt(m$summary$detected_findings,1)
  f<-query_validation_details(x$repo,id,"taxonomy")$records[[1]]
  expect_identical(f$original_value,original)
  expect_equal(f$affected_items,2)
  expect_equal(unlist(f$row_locators),paste0(x$table$table_id,":row:",1:2,":column:0"))
  expect_equal(query_validation_details(x$repo,id,"taxonomy",status="warning")$total,m$summary$saved_findings)
  expect_equal(get_validation_summary(x$repo,id)$taxonomy_counts$assessed_items,3)
  expect_true(all(c("taxonomy","structure","duplicates")%in%names(get_validation_result(x$repo,id)$families)))
})

test_that("taxonomy evidence budget preserves aggregate counts and reports omissions", {
  x<-taxonomy_execution_fixture("name\nquercus Robur\nquercus Robur\n")
  id<-taxonomy_execute(x,budget=1L)
  m<-get_validation_result(x$repo,id)$families$taxonomy$mappings[[1]]
  expect_equal(m$status,"completed_with_limitations")
  expect_equal(m$summary$assessed_items,2)
  expect_equal(m$summary$flagged_labels,1)
  expect_equal(m$summary$detected_findings,m$summary$saved_findings+m$summary$omitted_findings)
  expect_gt(m$summary$omitted_locations,0)
  checks<-query_validation_details(x$repo,id,"checks")$records
  whitespace_check<-Filter(function(c)c$rule_id=="TAX-02",checks)[[1]]
  expect_equal(whitespace_check$rule_version,taxonomy_rules()$rules[["TAX-02"]]$version)
  expect_equal(whitespace_check$coverage,"complete")
  expect_lte(length(m$findings)+sum(vapply(m$findings,function(f)length(f$targets),integer(1))),1)
  invalid<-invalidate_validation_family(list(status="completed",mappings=list(m)),"taxonomy",x$table$resource_id)
  expect_length(invalid$mappings[[1]]$findings,0)
  expect_null(invalid$mappings[[1]]$summary)
})

test_that("cross-column consistency requires explicit evidence", {
  x<-taxonomy_execution_fixture("name,genus,rank\nQuercus robur,Pinus,genus\nQuercus robur,Quercus,species\n",
    genus_position=1L,rank_position=2L)
  id<-taxonomy_execute(x)
  fs<-Filter(function(f)f$rule_id=="TAX-10",query_validation_details(x$repo,id,"taxonomy")$records)
  expect_length(fs,1)
  expect_equal(fs[[1]]$affected_items,1)
  expect_equal(fs[[1]]$targets[[1]]$row_number,1)
  expect_match(fs[[1]]$reason,"genus|rank")
})

test_that("taxonomy omission and cancellation save no taxonomy output", {
  x<-taxonomy_execution_fixture("name\nquercus Robur\n")
  id<-taxonomy_execute(x,families="structure")
  expect_null(get_validation_result(x$repo,id)$families$taxonomy)
  op<-submit_validation_run(x$repo,x$f$v$version_id,x$cfg$config_id,"tester","cancel-taxonomy",families="taxonomy")
  cancel_validation_run(x$repo,op$operation_id,"tester")
  expect_equal(execute_validation_run(x$repo$root,op$operation_id,"worker")$status,"cancelled")
  expect_equal(query_validation_details(x$repo,op$operation_id,"taxonomy")$total,0)
})

test_that("partial taxonomy input and unsupported structures disclose coverage", {
  x<-taxonomy_execution_fixture("name\nQuercus robur\nCandidatus Liberibacter asiaticus\n")
  frozen<-list(configuration=x$cfg,version_id=x$f$v$version_id,config_id=x$cfg$config_id,
    workspace_revision=0L,taxonomy_rules=freeze_taxonomy_rules())
  prep<-read_validation_tables(x$repo,frozen$version_id,frozen$config_id)
  prep$tables[[1]]$status<-"limited";prep$tables[[1]]$population_count<-NULL
  testthat::local_mocked_bindings(read_validation_tables=function(...)prep,.package="ecodata")
  result<-run_taxonomy_family(x$repo,frozen,list(max_output_rows=100L),function()FALSE)
  m<-result$mappings[[1]]
  expect_equal(m$status,"completed_with_limitations")
  expect_null(m$population_count)
  expect_equal(m$summary$unassessed_structures,1)
  expect_equal(m$summary$no_issues,1)
  expect_match(m$reason,"readable prefix")
  expect_equal(Filter(function(c)c$rule_id=="TAX-03",m$checks)[[1]]$coverage,"limited")
  expect_error(run_taxonomy_family(x$repo,frozen,list(max_output_rows=100L),function()TRUE),"cancelled")
})

test_that("species precision and explicitly declared botanical ranks stay independent", {
  x<-taxonomy_execution_fixture("name,rank\nQuercus robur subsp. broteroana,subspecies\nQuercus robur broteroana,subspecies\nQuercus,genus\n",
    rank_position=1L,precision="species")
  id<-taxonomy_execute(x)
  fs<-query_validation_details(x$repo,id,"taxonomy")$records
  expect_length(Filter(function(f)f$rule_id=="TAX-10",fs),0)
})

test_that("abbreviated genera do not claim a full-genus conflict while rank evidence still applies", {
  x<-taxonomy_execution_fixture("name,genus,rank\nQ. robur,Quercus,species\nQ. robur,Pinus,genus\n",
    genus_position=1L,rank_position=2L)
  id<-taxonomy_execute(x)
  fs<-query_validation_details(x$repo,id,"taxonomy")$records
  expect_length(Filter(function(f)f$rule_id=="TAX-04",fs),1)
  conflicts<-Filter(function(f)f$rule_id=="TAX-10",fs)
  expect_length(conflicts,1)
  expect_equal(conflicts[[1]]$affected_items,1)
  expect_equal(conflicts[[1]]$targets[[1]]$row_number,2)
  expect_null(conflicts[[1]]$targets[[1]]$consistency_evidence$genus)
  expect_equal(conflicts[[1]]$targets[[1]]$consistency_evidence$rank$original_value,"genus")
  expect_equal(conflicts[[1]]$original_value,"Q. robur")
})
