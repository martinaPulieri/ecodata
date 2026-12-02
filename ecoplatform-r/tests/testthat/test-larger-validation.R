test_that("default budgets cover the monitoring dataset and explicit smaller budgets remain binding", {
  for(fn in list(submit_validation_run,run_date_validation,run_coordinate_validation,run_geographic_consistency))
    expect_equal(eval(formals(fn)$max_output_rows),100000L)
  expect_equal(validation_row_batches(0),list())
  batches<-validation_row_batches(2001)
  expect_equal(lengths(batches),c(1000L,1000L,1L))
  expect_equal(unlist(batches,use.names=FALSE),seq_len(2001))
})

test_that("coordinate batches report progress, reuse station checks and preserve every row identity", {
  repo<-new_test_repo()
  text<-paste0("lat,lon\n",paste(rep("40.21147,18.4424",1001),collapse="\n"),"\n")
  f<-full_fixture(repo,write_fixture(text));r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  f$cfg<-save_geographic_declarations(repo,r,list(list(table_id=r$preparation$tables[[1]]$table_id,
    group_id="stations",columns=c(latitude=0,longitude=1),crs=list(mode="table",value="EPSG:4326",evidence="Source"),
    evidence="Selected coordinates")),"tester",TRUE)
  messages<-character();assess<-coordinate_pair_assessment;calls<-0L
  testthat::with_mocked_bindings({
    out<-run_coordinate_validation(repo,f$v$version_id,f$cfg$config_id,progress=function(x)messages<<-c(messages,x))
  },coordinate_pair_assessment=function(...){calls<<-calls+1L;assess(...)},.package="ecodata")
  expect_equal(calls,1L)
  rows<-out$groups[[1]]$rows
  expect_length(rows,1001)
  expect_equal(rows[[1001]]$row_number,1001)
  expect_equal(rows[[1001]]$original_values$latitude,"40.21147")
  expect_false(identical(rows[[1]]$row_locator,rows[[1001]]$row_locator))
  expect_true(any(grepl("1000 / 1001",messages,fixed=TRUE)))
  expect_true(any(grepl("1001 / 1001",messages,fixed=TRUE)))
  stop_requested<-FALSE
  cancelled<-run_coordinate_validation(repo,f$v$version_id,f$cfg$config_id,
    cancelled=function()stop_requested,progress=function(x)stop_requested<<-TRUE)
  expect_equal(cancelled$status,"cancelled")
  expect_length(cancelled$groups[[1]]$rows,0)
  limited<-run_coordinate_validation(repo,f$v$version_id,f$cfg$config_id,max_output_rows=1000)
  expect_equal(limited$groups[[1]]$evaluated_rows,0)
  expect_equal(limited$groups[[1]]$status,"limited")
})

test_that("date batches retain month precision and emit real row counts", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture(paste0("year,month\n",paste(rep("2008,5",1001),collapse="\n"),"\n")))
  r<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_date_declarations(repo,r,list(list(table_id=r$preparation$tables[[1]]$table_id,
    columns=c(month=1,year=0),pattern_id="split-month-year")),"tester")
  messages<-character()
  out<-run_date_validation(repo,f$v$version_id,cfg$config_id,progress=function(x)messages<<-c(messages,x))
  expect_equal(out$mappings[[1]]$summary$counts$recognised,1001)
  expect_equal(out$mappings[[1]]$rows[[1001]]$date_precision,"month")
  expect_true(any(grepl("1000 / 1001",messages,fixed=TRUE)))
  stop_requested<-FALSE
  cancelled<-run_date_validation(repo,f$v$version_id,cfg$config_id,
    cancelled=function()stop_requested,progress=function(x)stop_requested<<-TRUE)
  expect_equal(cancelled$status,"cancelled")
  expect_length(cancelled$mappings[[1]]$rows,0)
})

test_that("normalised output appends in bounded batches without changing row order", {
  calls<-list()
  testthat::with_mocked_bindings({
    append_validation_batches(NULL,"validation_rows",data.frame(row_number=seq_len(2001)))
  },dbAppendTable=function(conn,name,value,...){calls[[length(calls)+1L]]<<-value;nrow(value)},.package="DBI")
  expect_equal(vapply(calls,nrow,integer(1)),c(1000L,1000L,1L))
  expect_equal(do.call(rbind,calls)$row_number,seq_len(2001))
  repo<-new_test_repo();DBI::dbExecute(repo$con,"CREATE TABLE batch_rollback (row_number INTEGER)")
  append<-DBI::dbAppendTable;count<-0L
  testthat::with_mocked_bindings({
    expect_error(with_write(repo$con,function()append_validation_batches(repo$con,"batch_rollback",
      data.frame(row_number=seq_len(2001)))),"batch failure")
  },dbAppendTable=function(conn,name,value,...){count<<-count+1L
    if(count==2L)stop("batch failure");append(conn,name,value,...)},.package="DBI")
  expect_equal(DBI::dbGetQuery(repo$con,"SELECT count(*) AS n FROM batch_rollback")$n,0)
})

test_that("blank locality and country skip comparisons even when uncertainty is invalid", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("lat,lon,country,locality,u\n40,18,,,0\n"))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_geographic_declarations(repo,r,list(list(table_id=r$preparation$tables[[1]]$table_id,
    columns=c(latitude=0,longitude=1,country=2,locality=3,uncertainty=4),group_id="places",
    crs=list(mode="table",value="EPSG:4326",evidence="Source"),evidence="Selected fields")),"tester",TRUE)
  out<-run_geographic_consistency(repo,f$v$version_id,cfg$config_id)
  checks<-out$groups[[1]]$rows[[1]]$checks
  expect_equal(checks$`GEO-05`$outcome,"not_applicable")
  expect_equal(checks$`GEO-06`$outcome,"not_applicable")
  expect_equal(checks$`GEO-10`$outcome,"not_applicable")
  expect_equal(checks$`GEO-10`$reason,"locality_not_supplied")
  expect_equal(checks$`GEO-08`$outcome,"finding")
  cfg<-save_geographic_declarations(repo,prepare_geographic_information(repo,f$v$version_id,cfg$config_id),
    list(list(table_id=r$preparation$tables[[1]]$table_id,group_id="places",columns=c(latitude=0,longitude=1),
      crs=list(mode="table",value="EPSG:4326",evidence="Source"),evidence="Only coordinates")),"tester",TRUE)
  testthat::with_mocked_bindings({
    out<-run_geographic_consistency(repo,f$v$version_id,cfg$config_id)
  },geographic_place_assessment=function(...)stop("No place comparison should run"),.package="ecodata")
  checks<-out$groups[[1]]$rows[[1]]$checks
  expect_null(checks$`GEO-10`)
  expect_equal(checks$`GEO-05`$outcome,"not_applicable")
  expect_equal(checks$`GEO-06`$outcome,"not_applicable")
})
