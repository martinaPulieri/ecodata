test_that("mixed cleaning preserves time, fractional precision and zones exactly", {
  cases<-c(' 2011-05-17T00:00:00'='2011-05-17T00:00:00',
    '17/05/2011'='2011-05-17','2011/05/17 14:30:45.120+02:00'='2011-05-17T14:30:45.120+02:00',
    '17/05/2011 10:30:00Z'='2011-05-17T10:30:00Z',
    '\t2011-5-7T12:30-00:00\u00a0'='2011-05-07T12:30-00:00')
  for(value in names(cases))expect_equal(cleaning_datetime_value(value,declared_pattern="timestamp-no-zone")$cleaned_value,unname(cases[[value]]),info=value)
  expect_equal(cleaning_datetime_value('2011/05/17T01:02:03.000000001-05:30')$canonical_value,'2011-05-17T01:02:03.000000001-05:30')
  expect_null(cleaning_datetime_value('2011-05-17T00:00:00')$cleaned_value)
  expect_equal(cleaning_datetime_value('03/04/2011',date_order="DMY")$cleaned_value,'2011-04-03')
  expect_equal(cleaning_datetime_value('2011/05/17T12:30+14:00')$cleaned_value,'2011-05-17T12:30+14:00')
  expect_equal(cleaning_datetime_value('04/04/2011')$cleaned_value,'2011-04-04')
})

test_that("invalid and ambiguous mixed values remain entirely unchanged", {
  for(value in c(' 03/04/2011 10:30:00 ','2011-02-31T00:00:00','2011-17-05T00:00:00',
    '2011/05/17T25:00:00','2011/05/17T12:60:00','2011/05/17T12:00:60',
    '2011/05/17T12:00:00+14:01','2011/05/17T12:00:00+02:60','2011/05/17T12:00:00+25:00',
    '2011/05/17\n','2011/05/17T12:00:00\r\n','17/05/11','2011-05',
    '2011-05-17/2011-05-18','2011-05-17T12:00:00garbage'))
    expect_null(cleaning_datetime_value(value)$cleaned_value,info=value)
})

timestamp_cleaning_fixture<-function(repo) {
  v<-register_input(write_fixture(paste0('id,date\n',
    '1,2011-02-31T00:00:00\n2,2011-17-05T00:00:00\n3," 2011-05-17T00:00:00"\n',
    '4,17/05/2011\n5,2011/05/17 14:30:45.120+02:00\n6,03/04/2011\n',
    '7,2011-05-17T00:00:00\n8,2011-05-17T25:00:00\n')),list(),repo)
  table<-new_validation_table(v$version_id,v$resource_ids[1],c("id","date"))
  m<-new_date_mapping(table,"date","sampling_date",c(value=1L),"user","tester","Confirmed timestamp field",TRUE,declared_pattern="timestamp-no-zone")
  cfg<-make_config(repo,v$version_id,validation_spec=new_validation_spec(list(m),pattern_version="date-patterns-1.3"))
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","timestamp-fixture",families="dates")
  execute_validation_run(repo$root,run$operation_id,"test")
  list(v=v,table=table,cfg=cfg,run=run$operation_id)
}

test_that("timestamp proposals include mixed dates and lexical-recognised calendar errors stay visible", {
  repo<-new_test_repo();f<-timestamp_cleaning_fixture(repo)
  p<-prepare_date_cleaning(repo,f$v$version_id,f$cfg$config_id,f$table$table_id,f$run)
  expect_equal(p$changes$row_number,c(3L,4L,5L))
  expect_equal(p$blocked$row_number,c(1L,2L,6L,8L))
  expect_match(p$blocked$reason[p$blocked$row_number==6L],"Ambiguous",fixed=TRUE)
  selected<-cleaning_select_findings(p,p$changes$finding_id[p$changes$row_number%in%c(3L,5L)])
  result<-apply_date_cleaning(repo,selected,"tester","timestamp-apply")
  values<-read_validation_tables(repo,result$version_id,result$config_id)$tables[[1]]$data$date
  expect_equal(values[3],'2011-05-17T00:00:00')
  expect_equal(values[5],'2011-05-17T14:30:45.120+02:00')
  expect_equal(values[4],'17/05/2011')
  execute_validation_run(repo$root,result$operation_id,"test")
  out<-get_validation_result(repo,result$operation_id)
  expect_equal(out$families$dates$mappings[[1]]$rows[[5]]$status,"recognised")
  expect_equal(out$families$calendar$mappings[[1]]$rows[[5]]$status,"valid_date_component")
  expect_equal(out$families$dates$mappings[[1]]$rows[[4]]$status,"unrecognised")
  expect_true(verify_input(repo,f$v$version_id)$ok)
  next_table<-read_validation_tables(repo,result$version_id,result$config_id)$tables[[1]]
  next_preview<-prepare_date_cleaning(repo,result$version_id,result$config_id,next_table$table_id,result$operation_id)
  expect_equal(next_preview$changes$row_number,4L)
  again<-apply_date_cleaning(repo,next_preview,"tester","timestamp-round-two")
  execute_validation_run(repo$root,again$operation_id,"test")
  final<-get_validation_result(repo,again$operation_id)
  expect_equal(final$families$dates$mappings[[1]]$rows[[5]]$status,"recognised")
  expect_equal(final$families$calendar$mappings[[1]]$rows[[5]]$status,"valid_date_component")
  expect_equal(final$families$dates$mappings[[1]]$rows[[4]]$status,"recognised")
})

test_that("the Venezia dataset has exactly two safe timestamp/mixed-date corrections", {
  path<-Sys.getenv("TIMESTAMP_CLEANING_TEST_DATA",file.path("..","..","..","..","..","data_examples","dati-macrozoobenthos-venezia_2011_ERROR.txt"))
  skip_if_not(file.exists(path))
  before_hash<-hash_file(path);repo<-new_test_repo()
  v<-register_input(path,list(),repo)
  headers<-names(utils::read.csv(path,check.names=FALSE,nrows=1,colClasses="character"))
  table<-new_validation_table(v$version_id,v$resource_ids[1],headers)
  m<-new_date_mapping(table,"date","sampling_date",c(value=6L),"user","tester","Confirmed timestamp field",TRUE,declared_pattern="timestamp-no-zone")
  cfg<-make_config(repo,v$version_id,validation_spec=new_validation_spec(list(m),pattern_version="date-patterns-1.3"))
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","venezia-timestamp",families="dates")
  execute_validation_run(repo$root,run$operation_id,"test")
  p<-prepare_date_cleaning(repo,v$version_id,cfg$config_id,table$table_id,run$operation_id)
  expect_equal(p$changes$row_number,c(17L,21L))
  expect_equal(p$blocked$row_number,c(1L,9L))
  result<-apply_date_cleaning(repo,p,"tester","venezia-cleaned")
  old<-read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]$data
  new<-read_validation_tables(repo,result$version_id,result$config_id)$tables[[1]]$data
  expect_equal(dim(new),c(471L,236L))
  expect_equal(new[[7]][17],"2011-05-17T00:00:00")
  expect_equal(new[[7]][21],"2011-05-17")
  old[[7]][17]<-new[[7]][17];old[[7]][21]<-new[[7]][21]
  expect_identical(new,old)
  expect_equal(hash_file(path),before_hash)
})

test_that("timestamp Cleaning exposes exclusions and spaces without changing the source", {
  repo<-new_test_repo();f<-timestamp_cleaning_fixture(repo)
  ctx<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,workspace_revision=0L,workspace_state="active",token="timestamp-ui")
  shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,validation_id=function()f$run),{
    session$setInputs(table=f$table$table_id,show_whitespace=TRUE)
    expect_match(output$heading$html,"Clean dates and timestamps",fixed=TRUE)
    expect_match(output$body$html,"Show invisible characters",fixed=TRUE)
    expect_match(output$preview_table$html,"<mark>",fixed=TRUE)
    expect_match(output$blocked_dates$html,"2011-02-31T00:00:00",fixed=TRUE)
    expect_match(output$blocked_dates$html,"2011-17-05T00:00:00",fixed=TRUE)
    expect_match(output$blocked_dates$html,'open=',fixed=TRUE)
  })
})

test_that("approved four-digit corrections do not reuse short-year century policies", {
  repo<-new_test_repo();v<-register_input(write_fixture('id,date\n1,2011/05/17T12:30+02:00\n2,17/05/11\n'),list(),repo)
  table<-new_validation_table(v$version_id,v$resource_ids[1],c("id","date"))
  m<-new_date_mapping(table,"date","sampling_date",c(value=1L),"user","tester","Confirmed format",TRUE,
    declared_pattern="dmy-slash-yy",century_policy=list(mode="fixed",century=2000))
  cfg<-make_config(repo,v$version_id,validation_spec=new_validation_spec(list(m),pattern_version="date-patterns-1.3"))
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","short-year-source",families="dates")
  execute_validation_run(repo$root,run$operation_id,"test")
  p<-prepare_date_cleaning(repo,v$version_id,cfg$config_id,table$table_id,run$operation_id)
  expect_equal(p$changes$row_number,1L)
  result<-apply_date_cleaning(repo,p,"tester","short-year-cleaned")
  execute_validation_run(repo$root,result$operation_id,"test")
  rows<-get_validation_result(repo,result$operation_id)$families$calendar$mappings[[1]]$rows
  expect_equal(rows[[1]]$status,"valid_date_component")
  expect_equal(rows[[2]]$assessment$year_resolution$interpreted_year,2011)
})

test_that("descriptor approval stays scoped to selected cells through further rounds", {
  repo<-new_test_repo();f<-full_fixture(repo,full_archive(core=paste0('id,occurrenceID,Date observed\n',
    '001,obs-a,2011/05/17T12:30:45.120+02:00\n002,obs-b,2011-05-17T12:30:45.120+02:00\n',
    '003,obs-c,17/05/2011\n')))
  expect_null(f$cfg$validation_spec)
  run<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","descriptor-timestamps",families="dates")
  execute_validation_run(repo$root,run$operation_id,"test")
  table<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)$tables[[1]]
  p<-prepare_date_cleaning(repo,f$v$version_id,f$cfg$config_id,table$table_id,run$operation_id)
  selected<-cleaning_select_findings(p,p$changes$finding_id[p$changes$row_number==1L])
  result<-apply_date_cleaning(repo,selected,"tester","descriptor-first")
  execute_validation_run(repo$root,result$operation_id,"test")
  rows<-get_validation_result(repo,result$operation_id)$families$dates$mappings[[1]]$rows
  expect_equal(rows[[1]]$status,"recognised")
  expect_equal(rows[[2]]$status,"unrecognised")
  table<-read_validation_tables(repo,result$version_id,result$config_id)$tables[[1]]
  p<-prepare_date_cleaning(repo,result$version_id,result$config_id,table$table_id,result$operation_id)
  expect_equal(p$changes$row_number,3L)
  again<-apply_date_cleaning(repo,p,"tester","descriptor-second")
  execute_validation_run(repo$root,again$operation_id,"test")
  rows<-get_validation_result(repo,again$operation_id)$families$dates$mappings[[1]]$rows
  expect_equal(rows[[1]]$status,"recognised")
  expect_equal(rows[[2]]$status,"unrecognised")
  expect_equal(rows[[3]]$status,"recognised")
})
