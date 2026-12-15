test_that("legacy scientific API results remain readable through the current workspace",{
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id,date,place,lat,lon,datum,value\na,2020,A,1,2,D,5\nb,2020,A,1,2,D,5\nc,2020,A,,,D,5\nd,2020,A,9,8,D,5\n'))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="scientific_duplicates")
  cfg<-save_scientific_duplicate_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    profile="environmental_measurement",columns=list(date=1L,location=2L,latitude=3L,longitude=4L,datum=5L,values=6L))),"tester",TRUE)
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","historical-scientific-cleanup",0L,families="scientific_duplicates")
  execute_validation_run(repo$root,op$operation_id,"historical-scientific-worker")
  count<-nrow(list_validation_runs(repo));revisions<-nrow(list_configurations(repo,f$v$version_id))
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=cfg$config_id,validation_result=op$operation_id,
      validation_detail="duplicate_check",validation_filter="matching",validation_page=1,validation_page_size="25")
    expect_match(output$validation_details,"Less precise: locality only",fixed=TRUE)
    expect_match(output$validation_details,"Locality and coordinates",fixed=TRUE)
    expect_match(output$validation_summary$html,"Matches using locality only",fixed=TRUE)
    expect_equal(nrow(list_validation_runs(repo)),count)
    expect_equal(nrow(list_configurations(repo,f$v$version_id)),revisions)
  })
})
