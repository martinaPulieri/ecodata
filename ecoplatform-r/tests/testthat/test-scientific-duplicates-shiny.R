


test_that("wide missing-field previews are bounded while full saved evidence remains", {
  local_workspace_tasks()
  repo<-new_test_repo()
  headers<-c("date","place",paste0("missing_",1:24),"missing_last")
  f<-full_fixture(repo,write_fixture(paste0(paste(headers,collapse=","),"\n",
    paste(c("2020","A",rep("",25)),collapse=","),"\n")))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_scientific_duplicate_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    profile="environmental_measurement",columns=list(date=0L,location=1L,values=2:26))),"tester",TRUE)
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","scientific-wide-missing",0L,families="scientific_duplicates")
  execute_validation_run(repo$root,op$operation_id,"scientific-wide-missing-worker")
  record<-query_validation_details(repo,op$operation_id,"scientific_duplicates")$records[[1]]
  expect_length(record$missing_columns,25L)
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=cfg$config_id,validation_result=op$operation_id,
      validation_detail="scientific_duplicates",validation_filter="insufficient",validation_page=1,validation_page_size="25")
    html<-output$validation_details
    expect_false(grepl("missing_last",html,fixed=TRUE))
    expect_match(html,"first 20 of 25",fixed=TRUE)
  })
})
