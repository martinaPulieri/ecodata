user_duplicate_fixture<-function(repo){
  f<-full_fixture(repo,write_fixture('id,site,replica,value\n1,A,I,3\n2,A,I,3\n3,A,II,3\n4,B,I,0\n4,B,I,0\n'))
  r<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="duplicate_check")
  defs<-list(list(comparison_id="id",name="Repeated IDs",mode="selected",columns=0L,blank_policy="literal",display_id_columns=0L),
    list(comparison_id="sample",name="Sample content",mode="selected",columns=1:3,blank_policy="literal",display_id_columns=0L),
    list(comparison_id="entire",name="Entire rows",mode="entire",blank_policy="literal",display_id_columns=0L))
  cfg<-save_user_duplicate_declarations(repo,r,list(list(table_id=r$preparation$tables[[1]]$table_id,comparisons=defs)),"tester")
  list(v=f$v,cfg=cfg,request=r,definitions=defs)
}
test_that("multiple user comparisons persist independently with original rows and IDs",{
  repo<-new_test_repo();f<-user_duplicate_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","user-checks",0L,families="duplicates")
  execute_validation_run(repo$root,op$operation_id,"user-worker")
  expect_equal(get_validation_run(repo,op$operation_id)$status,"completed")
  s<-get_validation_summary(repo,op$operation_id)
  expect_equal(length(s$mappings),3L);expect_equal(s$user_duplicate_unique_rows,4L)
  g<-query_validation_details(repo,op$operation_id,"duplicate_check")$records
  expect_length(g,4L)
  copy<-Filter(function(x)x$comparison$name=="Sample content"&&length(x$row_numbers)==2L&&x$row_numbers[[1]]==1L,g)[[1]]
  expect_equal(unlist(copy$row_numbers),1:2);expect_equal(unlist(copy$original_rows[[2]]),c("2","A","I","3"))
  expect_match(duplicate_original_display(copy),'id="2"',fixed=TRUE)
  expect_equal(query_validation_details(repo,op$operation_id,"duplicate_check",status="user_match")$total,4L)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})
test_that("user comparison budgets retain whole groups and frozen schemas are checked",{
  repo<-new_test_repo();f<-user_duplicate_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","limited-user",0L,families="duplicates",max_output_rows=2L)
  frozen<-get_validation_run(repo,op$operation_id)$frozen
  result<-run_duplicate_family(repo,frozen,list(max_output_rows=2L),function()FALSE)
  expect_equal(sum(vapply(result$mappings,function(m)m$summary$saved_members,numeric(1))),2L)
  expect_equal(sum(vapply(result$mappings,function(m)m$summary$omitted_groups,numeric(1))),3L)
  expect_error(run_duplicate_family(repo,frozen,list(max_output_rows=2L),function()TRUE),"cancelled")
  frozen$configuration$metadata$user_duplicate_comparisons$tables[[1]]$reading_hash<-"changed"
  stale<-run_duplicate_family(repo,frozen,list(max_output_rows=2L),function()FALSE)
  expect_true(all(vapply(stale$mappings,function(m)m$status=="not_evaluated",logical(1))))
})

test_that("missing comparison data are saved separately and source invalidation clears union counts",{
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id,value\n1,\n2,\n3,0\n4,0\n'))
  r<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="duplicate_check")
  d<-list(comparison_id="values",name="Values",mode="selected",columns=1L,blank_policy="literal",display_id_columns=0L)
  tables<-list(list(table_id=r$preparation$tables[[1]]$table_id,comparisons=list(d)))
  cfg<-save_user_duplicate_declarations(repo,r,tables,"tester")
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","missing-user",0L,families="duplicates")
  execute_validation_run(repo$root,op$operation_id,"missing-user-worker")
  expect_equal(query_validation_details(repo,op$operation_id,"duplicate_check",status="user_missing")$records[[1]]$row_numbers,list(1L,2L))
  expect_equal(get_validation_summary(repo,op$operation_id)$user_duplicate_unique_rows,2L)
  result<-get_validation_result(repo,op$operation_id)$families$duplicates
  invalid<-invalidate_duplicate_sources(result,f$v$resource_ids)
  expect_equal(invalid$mappings[[1]]$user_unique_rows,0L);expect_length(invalid$mappings[[1]]$findings,0L)
  expect_equal(invalid$mappings[[1]]$evaluated_rows,0L)
  bad<-tables;bad[[1]]$comparisons<-list(d,d)
  expect_error(user_duplicate_draft_metadata(f$cfg,list(request=r,tables=bad),"tester"),"unique")
})

test_that("changing comparisons in one table retains separately configured tables",{
  repo<-new_test_repo();f<-full_fixture(repo,full_archive(core='id,occurrenceID\n1,a\n2,b\n',extension='coreid,value\n1,3\n2,3\n'))
  r<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="duplicate_check")
  d<-list(comparison_id="values",name="Values",mode="selected",columns=1L,blank_policy="literal")
  defs<-lapply(r$preparation$tables,function(t)list(table_id=t$table_id,comparisons=list(d)))
  cfg<-save_user_duplicate_declarations(repo,r,defs,"tester")
  request<-prepare_date_information(repo,f$v$version_id,cfg$config_id,families="duplicate_check")
  cfg2<-save_user_duplicate_declarations(repo,request,defs[1],"tester")
  expect_length(user_duplicate_settings(cfg2)$tables,2L)
})
