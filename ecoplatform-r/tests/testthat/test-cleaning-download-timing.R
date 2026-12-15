test_that("reopening a cleaned version waits for its latest validation before offering download", {
  repo<-new_test_repo();f<-cleaning_fixture(repo,'id,place\n1," coast "\n')
  saved<-apply_whitespace_cleaning(repo,cleaning_test_preview(repo,f),"tester","download-timing")
  manifest<-get_input(repo,saved$version_id)
  ctx<-list(version_id=saved$version_id,resource_id=manifest$resources$resource_id[1],config=get_configuration(repo,saved$config_id),
    workspace_revision=0L,workspace_state="active",token="saved-cleaned")
  check_download<-function(expected)shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx),{
    session$flushReact()
    expect_identical(grepl("Download cleaned dataset",output$workflow$html,fixed=TRUE),expected)
  })
  check_download(FALSE)
  cancel_validation_run(repo,saved$operation_id,"tester")
  check_download(FALSE)
  run<-submit_validation_run(repo,saved$version_id,saved$config_id,"tester","download-complete",families="structure")
  execute_validation_run(repo$root,run$operation_id,"download-test")
  check_download(TRUE)
  submit_validation_run(repo,saved$version_id,saved$config_id,"tester","download-new-pending",families="structure")
  check_download(FALSE)
})
