# Superseded load/save/upload UI tests are replaced by test-category-flow.R.
# Retain the immutable-removal regression at its service boundary.
test_that("removing one categorical declaration preserves other stale decisions", {
  local_workspace_tasks()
  x<-unit_fixture("habitat,code\nmarine,01\n")
  cfg<-save_category_information(x$repo,x$f$v$version_id,list(new_category_mapping(x$table,0),new_category_mapping(x$table,1)),1,"tester")
  p<-cfg$parsers;p[[1]]$decimal_mark<-","
  stale<-save_configuration(x$repo,x$f$v$version_id,parsers=p,metadata=cfg$metadata,expected_revision=2,actor_id="tester")
  result<-remove_category_information(x$repo,x$f$v$version_id,category_mappings(stale)[[1]]$mapping_id,stale$revision,"tester")
  expect_length(category_mappings(result),1)
  expect_equal(category_mappings(result)[[1]],category_mappings(stale)[[2]])
  expect_equal(category_mappings(result)[[1]]$state,"stale")
})
test_that("categorical coverage records render and invalidated sources stay unassessed", {
  local_workspace_tasks()
  m<-list(table_id="table",mapping_id="cat",status="completed",population_count=2L,evaluated_rows=2L,reason="Assessed")
  records<-category_check(m,TRUE)
  frame<-function(r)data.frame(Rule=r$rule_id,Applicability=geographic_display(r$applicability),
    State=geographic_display(r$execution_state),Population=r$population_count,Evaluated=r$evaluated_count,
    Coverage=geographic_display(r$coverage),Explanation=r$reason)
  expect_equal(nrow(do.call(rbind,lapply(records,frame))),4)
  m$status<-"unreadable";m$evaluated_rows<-0L;m$population_count<-NULL
  expect_equal(category_check(m,FALSE)[[2]]$execution_state,"not_started")
  expect_equal(category_check(m,FALSE)[[2]]$coverage,"unknown")
})

test_that("categorical saved inventories and coverage render through the whole workspace", {
  local_workspace_tasks()
  x<-unit_fixture("habitat\nmarine\nMarine\n")
  cfg<-save_category_information(x$repo,x$f$v$version_id,list(new_category_mapping(x$table,0,
    new_category_dictionary("marine","v1"))),1,"tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","category-render",families="categories")
  execute_validation_run(x$repo$root,op$operation_id,"render-worker")
  shiny::testServer(workspace_server,args=list(repo=x$repo),{
    session$setInputs(actor="tester",resource=x$table$resource_id,config=cfg$config_id,
      validation_result=op$operation_id,validation_detail="categories",validation_page=1,validation_page_size="25")
    expect_match(output$results_navigator$html,"Categorical columns")
    expect_match(output$results_error_table$html,"Possible case variant")
    expect_match(output$results_records$html,"marine")
    session$setInputs(validation_detail="checks")
    expect_match(output$results_records$html,"Coverage")
    expect_match(output$validation_summary$html,"rows inventoried")
  })
})
