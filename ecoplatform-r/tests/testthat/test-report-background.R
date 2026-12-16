await_report_promise<-function(p){
  answer<-NULL;done<-FALSE
  promises::then(p,function(value){answer<<-value;done<<-TRUE;NULL},function(e){answer<<-e;done<<-TRUE;NULL})
  deadline<-Sys.time()+60
  while(!done&&Sys.time()<deadline)later::run_now(.05)
  if(!done)stop("Report promise did not settle")
  if(inherits(answer,"error"))stop(answer)
  answer
}

test_that("report rendering reuses only the exact saved report model and format", {
  repo<-new_test_repo();f<-cleaning_fixture(repo,'id,place\n1, coast \n')
  selection<-list(version_id=f$v$version_id,config_id=f$cfg$config_id,validation_id=f$run)
  cache<-tempfile("report-cache-");dir.create(cache)
  withr::defer(unlink(cache,recursive=TRUE))
  a<-render_cached_report(repo$root,selection,"html",cache)
  expect_false(a$cached)
  expect_match(paste(readLines(a$path,warn=FALSE),collapse="\n"),"coast",fixed=TRUE)
  b<-render_cached_report(repo$root,selection,"html",cache)
  expect_true(b$cached)
  expect_identical(a$path,b$path)
  writeLines("corrupt",b$path)
  repaired<-render_cached_report(repo$root,selection,"html",cache)
  expect_false(repaired$cached)
  expect_gt(file.info(repaired$path)$size,100)
  next_cfg<-save_configuration(repo,f$v$version_id,actor_id="tester",expected_revision=f$cfg$revision)
  selection$config_id<-next_cfg$config_id;selection$validation_id<-NULL
  next_report<-render_cached_report(repo$root,selection,"html",cache)
  expect_false(next_report$cached)
  expect_false(identical(next_report$path,a$path))
})

test_that("an outstanding report allows the main event loop to keep running", {
  repo<-new_test_repo();cache<-tempfile();dir.create(cache)
  barrier<-tempfile();artifact<-tempfile(fileext=".html")
  withr::defer(unlink(c(barrier,artifact,cache),recursive=TRUE))
  p<-callr::r_bg(function(barrier,path){
    deadline<-Sys.time()+15
    while(!file.exists(barrier)&&Sys.time()<deadline)Sys.sleep(.02)
    if(!file.exists(barrier))stop("Event-loop barrier was not released")
    writeLines("ready",path);list(path=path)
  },args=list(barrier,artifact),supervise=TRUE)
  withr::defer(if(p$is_alive())p$kill())
  testthat::with_mocked_bindings({
    promise<-report_artifact_async(repo,list(),"html",cache)
    ticked<-FALSE
    later::later(function(){ticked<<-TRUE;writeLines("release",barrier)},.05)
    result<-await_report_promise(promise)
    expect_true(ticked)
    expect_identical(readLines(result$path),"ready")
  },start_report_worker=function(...)p)
})

test_that("report worker errors reject without publishing a fake file", {
  repo<-new_test_repo()
  p<-callr::r_bg(function()stop("Synthetic converter failed"),supervise=TRUE)
  withr::defer(if(p$is_alive())p$kill())
  testthat::with_mocked_bindings({
    expect_error(await_report_promise(report_artifact_async(repo,list(),"pdf",tempfile())),"Synthetic converter failed")
  },start_report_worker=function(...)p)
})

test_that("cleaning option counts preserve saved finding counts without reading source tables", {
  repo<-new_test_repo();f<-cleaning_fixture(repo,'id,place\n1, coast \n2,plain\n')
  testthat::with_mocked_bindings({
    expect_identical(cleaning_result_counts(repo,f$run),list(flagged=1L,date_count=0L,control_count=0L))
  },read_validation_tables=function(...)stop("Results counts must not reread source files"))
})

test_that("a real counts worker keeps excluded-only character findings reviewable", {
  repo<-new_test_repo();f<-cleaning_fixture(repo,'id,note\n1,North\u200bSea\n')
  before<-get_validation_result(repo,f$run);operations<-nrow(list_operations(repo))
  context<-list(version_id=f$v$version_id,config=f$cfg,workspace_revision=0L)
  p<-start_workspace_task(repo,"cleaning_counts",list(context=context,operation_id=f$run))
  withr::defer(if(p$is_alive())p$kill())
  deadline<-Sys.time()+60
  while(!p$ready()&&Sys.time()<deadline)Sys.sleep(.05)
  expect_true(p$ready())
  expect_identical(p$get_result(),list(flagged=1L,date_count=0L,control_count=1L))
  expect_identical(get_validation_result(repo,f$run),before)
  expect_equal(nrow(list_operations(repo)),operations)
})
