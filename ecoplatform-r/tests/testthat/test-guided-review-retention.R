test_that("read-only review keeps navigation while blocking confirmations and Run", {
  shiny::testServer(function(input,output,session){
    locked<-shiny::reactiveVal(FALSE);calls<-0L
    items<-shiny::reactive(lapply(c("a","b"),function(id)guided_review_item(id,"dates",id,"example.csv",
      list(family="dates"),function()list(format="dmy-slash"),automatic=TRUE,confirm=function(){calls<<-calls+1L})))
    review<-guided_review_controller(input,output,session,items,shiny::reactive("review-token"),shiny::reactive(TRUE),locked=locked)
  },{
    session$flushReact();expect_true(review$ready())
    locked(TRUE);session$flushReact()
    expect_false(review$ready())
    expect_true(all(vapply(review$model(),`[[`,logical(1),"ready")))
    session$setInputs(review_select=list(token="review-token",id="b"))
    expect_equal(review$active(),"b")
    session$setInputs(review_confirm=list(token="review-token",id="b",signature=review$model()[[2]]$signature))
    expect_equal(calls,0L)
    expect_match(output$guided_review_actions$html,"read-only")
  })
})

test_that("retained review survives only the expected submission revision and releases on a new review", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('eventDate\n03/04/2020\n29/02/2020\n'))
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
    click<-prepare_guided_test_run(session,repo,current_context(),date_information,"dates")
    date_information$local$started<-TRUE
    session$setInputs(info_structure_1="single",info_fields_1="0")
    do.call(session$setInputs,stats::setNames(list("dmy-slash"),date_information$format_id(1,0)))
    item<-guided_review$selected();old_token<-current_context()$token
    session$setInputs(review_confirm=list(token=old_token,id=item$id,signature=item$signature))
    expect_true(guided_review$ready())
    state$guided_review_freeze();session$flushReact()
    captured<-guided_review$retained()$items[[1]]$display
    expect_true(guided_review$locked())
    expect_false(guided_review$ready())
    expect_match(output$guided_review_retained_editor$html,"03/04/2020",fixed=TRUE)
    state$guided_review_release(new_review=TRUE);session$flushReact()
    expect_false(guided_review$locked())
    expect_false(guided_review$ready())
    expect_match(output$date_information_fields$html,"Date field",fixed=TRUE)
    item<-guided_review$selected()
    session$setInputs(review_confirm=list(token=old_token,id=item$id,signature=item$signature))
    state$guided_review_freeze();session$flushReact()
    saved<-save_configuration(repo,f$v$version_id,actor_id="tester",expected_revision=current_context()$config$revision)
    state$guided_review_submitted(saved$config_id,"retained-test-run")
    session$setInputs(config=saved$config_id);session$flushReact()
    expect_true(guided_review$locked())
    expect_true(guided_review$available())
    expect_identical(guided_review$retained()$items[[1]]$display,captured)
    session$setInputs(review_select=list(token=old_token,id=item$id))
    expect_equal(guided_review$active(),item$id)
    # A later manual revision is not the run's expected save transition.
    other<-save_configuration(repo,f$v$version_id,actor_id="tester",expected_revision=saved$revision)
    session$setInputs(config=other$config_id);session$flushReact()
    expect_false(guided_review$locked())
    expect_false(guided_review$available())
  })
})

test_that("reviewed date snapshots preserve literal examples and declared format", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('eventDate\n03/04/2020\n29/02/2020\n'))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="dates")
  t<-request$preparation$tables[[1]]
  item<-guided_review_item("dates:1:0","dates","eventDate","example.csv",list(family="dates"),
    function()list(list(table_id=t$table_id,columns=c(value=0),pattern_id="dmy-slash")))
  rows<-guided_review_display_rows(item,request)
  expect_match(paste(rows$Value,collapse=" "),"DD/MM/YYYY",fixed=TRUE)
  expect_match(paste(rows$Value,collapse=" "),"03/04/2020",fixed=TRUE)
  expect_match(paste(rows$Value,collapse=" "),"eventDate",fixed=TRUE)
})

test_that("no-save submissions do not authorize a later membership context change", {
  shiny::testServer(function(input,output,session){
    ctx<-shiny::reactiveVal(list(token="first",version_id="v1",resource_id="r1",workspace_revision=0L,
      workspace_state="active",config=list(config_id="c1"),resource=list(original_name="example.csv")))
    state<-shiny::reactiveValues()
    state$validation_information_request<-function()list(information_families=list("structure"),preparation=list(tables=list()))
    information<-list(local=shiny::reactiveValues(started=TRUE,status="ready"))
    guided_review<-workspace_guided_review(input,output,session,shiny::reactive(ctx()),state,information)
  },{
    session$setInputs(validation_families="structure")
    expect_true(guided_review$ready())
    state$guided_review_freeze()
    state$guided_review_submitted("c1","run-1")
    expect_null(guided_review$retained()$target_config)
    updated<-ctx();updated$token<-"second";updated$workspace_revision<-1L;ctx(updated);session$flushReact()
    expect_false(guided_review$locked())
    state$guided_review_freeze()
    state$guided_review_submitted("c2","run-2")
    updated<-ctx();updated$token<-"third";updated$config$config_id<-"c2";updated$workspace_revision<-2L;ctx(updated);session$flushReact()
    expect_false(guided_review$locked())
  })
})

test_that("completion redirects once and preserves the retained review on return to Validation", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-calendar_fixture(repo);navigation<-character();scrolls<-list()
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      root_session<-session$rootScope();send_message<-root_session$sendCustomMessage
      root_session$sendCustomMessage<-function(type,message){
        if(identical(type,"ecodata-results-top"))scrolls[[length(scrolls)+1L]]<<-message
        send_message(type,message)
      }
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      prepare_guided_test_run(session,repo,current_context(),date_information,"dates")
      date_information$local$started<-TRUE;session$flushReact()
      item<-guided_review$selected();token<-current_context()$token
      session$setInputs(review_confirm=list(token=token,id=item$id,signature=item$signature))
      state$guided_review_freeze();session$flushReact()
      captured<-guided_review$retained()$items[[1]]$display
      op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","retained-redirect",families="dates")
      state$guided_review_submitted(f$cfg$config_id,op$operation_id)
      watch_validation_run(state,current_context(),op$operation_id)
      validation$refresh()
      expect_true(guided_review$locked())
      expect_false("results"%in%navigation)
      expect_length(scrolls,0L)
      execute_validation_run(repo$root,op$operation_id,"retained-redirect-worker")
      validation$refresh();validation$refresh()
      session$flushReact()
      expect_equal(sum(navigation=="results"),1L)
      expect_length(scrolls,1L)
      if(length(scrolls))expect_identical(scrolls[[1]]$tabset,session$ns("view"))
      expect_true(guided_review$locked())
      expect_identical(guided_review$retained()$items[[1]]$display,captured)
      session$setInputs(view="results")
      session$setInputs(view="clarifications",review_select=list(token=token,id=item$id))
      expect_match(output$guided_review_retained_editor$html,"readonly",fixed=TRUE)
      expect_match(output$guided_review_retained_editor$html,"DD/MM/YYYY",fixed=TRUE)
      expect_false(guided_review$ready())
    })
  },updateTabsetPanel=function(session,inputId,selected=NULL,...){navigation<<-c(navigation,selected)},.package="shiny")
})
