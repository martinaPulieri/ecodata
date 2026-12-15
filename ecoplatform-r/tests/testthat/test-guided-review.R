test_that("guided confirmation advances, preserves independent items and rejects stale events", {
  shiny::testServer(function(input,output,session){
    context<-shiny::reactiveVal("source-1")
    drafts<-shiny::reactiveVal(list(a="dmy",b="",c="ready"))
    items<-shiny::reactive(lapply(names(drafts()),function(id)
      guided_review_item(id,if(id=="c")"structure" else "dates",id,"example.csv",
        list(family=if(id=="c")"structure" else "dates"),function(){
          value<-drafts()[[id]];if(!nzchar(value))stop("Choose a format");value
        },automatic=id=="c")))
    review<-guided_review_controller(input,output,session,items,context,shiny::reactive(TRUE))
  },{
    session$flushReact()
    expect_equal(review$active(),"a")
    expect_false(review$ready())
    a<-review$model()[[1]]
    session$setInputs(review_confirm=list(token="source-1",id="a",signature=a$signature))
    expect_equal(review$active(),"b")
    expect_true(review$model()[[1]]$ready)
    expect_true(review$model()[[3]]$ready)
    session$setInputs(review_confirm=list(token="source-1",id="b",signature=review$model()[[2]]$signature))
    expect_false(review$ready())
    drafts(list(a="dmy",b="ymd",c="ready"));session$flushReact()
    session$setInputs(review_confirm=list(token="source-1",id="b",signature=review$model()[[2]]$signature))
    expect_true(review$ready())
    stale<-review$model()[[1]]$signature
    drafts(list(a="mdy",b="ymd",c="ready"));session$flushReact()
    expect_false(review$model()[[1]]$ready)
    expect_true(review$model()[[2]]$ready)
    drafts(list(a="dmy",b="ymd",c="ready"));session$flushReact()
    expect_false(review$model()[[1]]$ready)
    session$setInputs(review_confirm=list(token="source-1",id="a",signature=stale))
    expect_false(review$ready())
    context("source-2");session$flushReact()
    expect_false(review$model()[[2]]$ready)
    expect_true(review$model()[[3]]$ready)
    drafts(list(c="ready"));session$flushReact()
    expect_true(review$ready())
    expect_equal(review$active(),"c")
  })
})

test_that("real guided review separates date fields and confirms checks without saving revisions", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('eventDate,startDate,value\n03/04/2020,2020-05-01,2\n29/02/2020,2020-05-02,3\n'))
  immediate<-function(repo,context){
    result<-prepare_date_information(repo,context$version_id,context$config$config_id,context$workspace_revision,families=context$information_families)
    list(is_alive=function()FALSE,get_result=function()result,kill=function()NULL)
  }
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1,validation_families=c("dates","structure","duplicate_check"))
      session$setInputs(date_next=list(token=current_context()$token))
      date_information$poll();session$flushReact()
      session$setInputs(info_structure_1="single",info_fields_1=c("0","1"))
      do.call(session$setInputs,stats::setNames(list("dmy-slash","ymd-dash"),c(date_information$format_id(1,0),date_information$format_id(1,1))))
      expect_true(guided_review$available())
      expect_equal(vapply(Filter(function(x)x$family=="dates",guided_review$model()),`[[`,character(1),"label"),c("eventDate","startDate"))
      expect_false(guided_review$ready())
      before<-nrow(list_configurations(repo,f$v$version_id))
      session$setInputs(date_run=list(token=current_context()$token,request_id=date_information$local$request_id))
      expect_equal(nrow(list_validation_runs(repo)),0L)
      for(step in 1:4){
        item<-guided_review$selected();if(is.null(item)||item$ready)break
        expect_true(item$valid)
        session$setInputs(review_confirm=list(token=current_context()$token,id=item$id,signature=item$signature))
      }
      expect_true(guided_review$ready())
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),before)
      do.call(session$setInputs,stats::setNames(list("mdy-slash"),date_information$format_id(1,0)))
      expect_false(guided_review$ready())
      expect_true(Filter(function(x)x$id=="dates:1:1",guided_review$model())[[1]]$ready)
      session$setInputs(validation_families="structure")
      expect_true(guided_review$ready())
    })
  },start_date_information_worker=immediate,.package="ecodata")
})
