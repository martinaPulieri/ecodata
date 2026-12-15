capture_field_count_error <- function(text, header=TRUE, parser=default_parser("sample.csv"), limit=100L) {
  tryCatch(parse_preview(charToRaw(text),parser,limit,"resource","table",header=header),error=identity)
}

test_that("field-count errors identify the first bad record and its expected width", {
  local_workspace_tasks()
  error <- capture_field_count_error('id,value\n001,ok\nBzs_F6,1,91\nsecond,extra,value\n')
  expect_s3_class(error,"ecodata_field_count_error")
  expect_equal(error$line_start,3L)
  expect_equal(error$line_end,3L)
  expect_equal(error$data_record,2L)
  expect_equal(error$expected_fields,2L)
  expect_equal(error$found_fields,3L)
  expect_match(conditionMessage(error),'first field: "Bzs_F6"',fixed=TRUE)
  expect_match(conditionMessage(error),'Expected fields: 2',fixed=TRUE)
  expect_match(conditionMessage(error),'found: 3',fixed=TRUE)
  expect_match(conditionMessage(error),'File line: 3',fixed=TRUE)
  expect_match(conditionMessage(error),'data record: 2',fixed=TRUE)
  short <- capture_field_count_error('id,value\nonly_one\n')
  expect_equal(short$found_fields,1L)
  expect_equal(short$expected_fields,2L)
  earlier <- capture_field_count_error('id,value\nbad,one,extra\nlater,"unclosed')
  expect_s3_class(earlier,"ecodata_field_count_error")
  expect_equal(earlier$line_start,2L)
})

test_that("physical line ranges distinguish quoted multiline fields from data records", {
  local_workspace_tasks()
  for(separator in c("\n","\r\n","\r")) {
    text <- paste0('id,value',separator,'001,"line1',separator,'line2"',separator,
      'bad,"three',separator,'lines",extra',separator)
    error <- capture_field_count_error(text)
    expect_equal(error$line_start,4L)
    expect_equal(error$line_end,5L)
    expect_equal(error$data_record,2L)
    expect_match(conditionMessage(error),'File lines: 4-5',fixed=TRUE)
  }
  error <- capture_field_count_error('id,value\n001,"a""b"\nlast,one,extra')
  expect_equal(error$line_start,3L)
  expect_equal(error$line_end,3L)
  expect_equal(error$found_fields,3L)
})

test_that("headerless width and first-field previews are explicit and safely bounded", {
  local_workspace_tasks()
  error <- capture_field_count_error('001,ok\nbad\n',header=FALSE)
  expect_equal(error$data_record,2L)
  expect_equal(error$line_start,2L)
  expect_match(conditionMessage(error),'from first data record',fixed=TRUE)
  long <- capture_field_count_error(paste0('a,b\n"',strrep("x",500),'",2,3\n'))
  expect_lt(nchar(conditionMessage(long)),500L)
  expect_match(conditionMessage(long),'truncated',fixed=TRUE)
  controls <- capture_field_count_error('a,b\n"tab\tvalue",2,3\n')
  expect_match(conditionMessage(controls),'tab\\tvalue',fixed=TRUE)
})

test_that("UTF16 and non-BMP text retain accurate error line numbers", {
  local_workspace_tasks()
  text <- 'id,value\r\n001,"caf\u00e9\U0001F41F\r\nsecond"\r\nbad,one,extra'
  bytes <- iconv(text,from="UTF-8",to="UTF-16LE",toRaw=TRUE)[[1]]
  parser <- default_parser("sample.csv"); parser$encoding <- "UTF-16LE"
  error <- tryCatch(parse_preview(bytes,parser,100L,"resource","table"),error=identity)
  expect_equal(error$line_start,4L)
  expect_equal(error$line_end,4L)
  expect_equal(error$data_record,2L)
  expect_equal(error$found_fields,3L)
  # A preview still does not inspect records beyond its existing lookahead.
  preview <- capture_field_count_error('id,value\n001,ok\n002,ok\nbad,one,extra',limit=1L)
  expect_equal(nrow(preview$preview),1L)
  expect_true(preview$truncated)
})

test_that("the same diagnostic reaches preview, validation coverage and Shiny safely", {
  local_workspace_tasks()
  repo <- new_test_repo(); f <- full_fixture(repo,write_fixture('id,value\n<script>,1,2\n'))
  before <- get_input(repo,f$v$version_id)$resources$sha256
  preview <- inspect_input(f$v$version_id,f$cfg$config_id,repo)
  diagnostic <- preview$resources[[1]]$diagnostic
  expect_match(diagnostic,'File line: 2',fixed=TRUE)
  expect_match(diagnostic,'found: 3',fixed=TRUE)
  full <- read_validation_tables(repo,f$v$version_id,f$cfg$config_id)$tables[[1]]
  expect_equal(full$reason,diagnostic)
  op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","bad-fields",0L,families="structure")
  execute_validation_run(repo$root,op$operation_id,"field-count-worker")
  m <- get_validation_summary(repo,op$operation_id)$mappings[[1]]
  expect_equal(m$reason,diagnostic)
  expect_equal(m$status,"not_evaluated")
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
    state$inspection <- preview; state$inspection_operation <- "test-preview"; session$flushReact()
    expect_match(output$preview_summary$html,'File line: 2',fixed=TRUE)
    expect_match(output$preview_summary$html,'&lt;script&gt;',fixed=TRUE)
    session$setInputs(validation_result=op$operation_id)
    expect_match(output$validation_summary$html,'File line: 2',fixed=TRUE)
    expect_equal(length(xml2::xml_find_all(xml2::read_html(output$validation_summary$html),"//script")),0L)
  })
  expect_equal(get_input(repo,f$v$version_id)$resources$sha256,before)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})
