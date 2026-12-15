test_that("a context reset cannot clear snapshots refreshed by an earlier queued watch update", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,full_archive())
  a<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","context-date",0L,families="dates")
  b<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","context-structure",0L,families="structure")
  cfg2<-save_configuration(repo,f$v$version_id,parsers=f$cfg$parsers,metadata=f$cfg$metadata,
    schema=f$cfg$schema,expected_revision=f$cfg$revision,actor_id="tester")
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,validation_result=a$operation_id)
    validation$refresh();session$flushReact();session$elapse(1700)
    state$validation_watch<-list(operation_id=b$operation_id,version_id=f$v$version_id,resource_id=f$v$resource_ids[1])
    session$setInputs(config=cfg2$config_id)
    expect_false(is.null(validation$local$active_run))
    expect_false(is.null(validation$local$selected_run))
    expect_equal(validation$summary()$run$operation_id,a$operation_id)
  })
})
