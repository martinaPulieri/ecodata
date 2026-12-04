test_that("legacy candidates expose agreement and allow independent separator evidence", {
  path <- tempfile(fileext=".txt")
  writeBin(iconv('name;value\ncaf\u00e9;"1,5"\nplain;"2,6"\n',from="UTF-8",to="windows-1252",toRaw=TRUE)[[1]],path)
  before <- hash_file(path); d <- detect_parser(path)
  expect_equal(d$detector_version,"parser-detection-1.1")
  expect_equal(d$encoding$status,"compatible")
  expect_setequal(as.character(unlist(d$encoding$candidates)),c("windows-1252","latin1"))
  expect_equal(d$delimiter$status,"detected")
  expect_equal(d$delimiter$value,";")
  expect_equal(d$parser$encoding,"UTF-8")
  expect_false(d$status=="detected")
  expect_equal(d$decimal_mark$value,",")
  expect_equal(hash_file(path),before)
  writeBin(c(charToRaw('name,value\n'),as.raw(128),charToRaw(',1\n')),path)
  expect_equal(detect_parser(path)$encoding$status,"ambiguous")
})

test_that("manual encoding and settings drive detection without overwriting choices", {
  expect_true("settings"%in%names(formals(detect_parser)))
  if(!"settings"%in%names(formals(detect_parser)))return()
  path <- tempfile(fileext=".txt")
  writeBin(iconv('name;value\ncaf\u00e9;"1,5"\nplain;"2,6"\n',from="UTF-8",to="windows-1252",toRaw=TRUE)[[1]],path)
  p <- list(delimiter=",",encoding="windows-1252",decimal_mark=".",quote='"')
  d <- detect_parser(path,settings=p,manual_fields=c("encoding","decimal_mark"))
  expect_equal(d$encoding$status,"manual")
  expect_equal(d$parser$encoding,p$encoding)
  expect_equal(d$parser$delimiter,";")
  expect_equal(d$parser$decimal_mark,".")
  expect_equal(d$decimal_mark$suggested,",")
  bad <- p; bad$encoding <- "UTF-8"
  d <- detect_parser(path,settings=bad,manual_fields="encoding")
  expect_equal(d$encoding$status,"incompatible")
  expect_equal(d$parser$encoding,"UTF-8")
  expect_false(d$status=="detected")
  wrong <- detect_parser(path,settings=p,manual_fields=c("encoding","delimiter"))
  expect_equal(wrong$parser$delimiter,",")
  expect_equal(wrong$delimiter$status,"incompatible")
  expect_false(wrong$status=="detected")
  expect_equal(unname(unlist(parser_dropdown_choices("delimiter",wrong)[[1]])),";")
})

test_that("partial previews identify readable and unreadable tables", {
  repo<-new_test_repo()
  f<-full_fixture(repo,full_archive(core='id,occurrenceID,Date observed\n001,obs-a,2020\n',extension='coreid,value\n001,1,extra\n'))
  preview<-inspect_input(f$v$version_id,f$cfg$config_id,repo)
  resource<-preview$resources[[1]]
  expect_length(resource$tables,1L)
  expect_equal(resource$status,"limited")
  expect_length(resource$table_outcomes,2L)
  feedback<-preview_feedback(preview,f$v$resource_ids[1],"Saved.")
  expect_equal(feedback$kind,"warning")
  expect_match(feedback$message,"Partial preview",fixed=TRUE)
})

test_that("unsupported member settings retain independently readable archive tables", {
  repo<-new_test_repo()
  descriptor<-paste0('<archive xmlns="http://rs.tdwg.org/dwc/text/">',
    '<core fieldsTerminatedBy="," ignoreHeaderLines="1"><files><location>core.csv</location></files></core>',
    '<extension encoding="UTF-32" fieldsTerminatedBy="," ignoreHeaderLines="1"><files><location>measurements.csv</location></files></extension></archive>')
  f<-full_fixture(repo,full_archive(descriptor=descriptor))
  resource<-inspect_input(f$v$version_id,f$cfg$config_id,repo)$resources[[1]]
  expect_length(resource$tables,1L)
  expect_equal(resource$status,"limited")
  expect_length(resource$table_outcomes,2L)
  expect_match(resource$table_outcomes[[2]]$reason,"encoding",ignore.case=TRUE)
})

test_that("stale controls cannot save while a new detection draft is being bound", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id;value\n001;1,5\n'))
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
    token<-current_context()$token
    session$setInputs(form_context=token,detect=1)
    session$setInputs(form_context=token,encoding="UTF-8",delimiter=",",decimal_mark=".",quote='"',save=1)
    expect_equal(nrow(list_configurations(repo,f$v$version_id)),1L)
    expect_match(state$notice,"context",fixed=TRUE)
  })
})

test_that("decimal evidence distinguishes mixed, ambiguous and integer-only values", {
  d <- detect_parser(write_fixture('id;value\n001;1,5\n002;2.5\n'))
  expect_equal(d$decimal_mark$status,"mixed")
  expect_equal(d$decimal_mark$counts$comma,1L)
  expect_equal(d$decimal_mark$counts$dot,1L)
  expect_equal(d$parser$decimal_mark,".")
  d <- detect_parser(write_fixture('id;value\n001;1,234\n002;2,345\n'))
  expect_equal(d$decimal_mark$status,"ambiguous")
  expect_equal(detect_parser(write_fixture('id;value\n001;2\n002;3\n'))$decimal_mark$status,"unresolved")
})

test_that("Detect format uses a draft and saves no revision until explicit save", {
  repo <- new_test_repo(); path <- tempfile(fileext=".txt")
  writeBin(iconv('name;value\ncaf\u00e9;"1,5"\nplain;"2,6"\n',from="UTF-8",to="windows-1252",toRaw=TRUE)[[1]],path)
  f <- full_fixture(repo,path)
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
    session$setInputs(form_context=current_context()$token,encoding="windows-1252",delimiter=",",decimal_mark=",",quote='"',detect=1)
    expect_equal(nrow(list_configurations(repo,f$v$version_id)),1L)
    expect_equal(state$parser_proposal$parser$encoding,"windows-1252")
    expect_equal(state$parser_proposal$parser$delimiter,";")
    expect_equal(state$parser_proposal$parser$decimal_mark,",")
    expect_match(state$notice,"not saved",fixed=TRUE)
    session$setInputs(form_context=state$parser_proposal$form_token,delimiter=";",save=1)
    expect_equal(nrow(list_configurations(repo,f$v$version_id)),2L)
    expect_equal(state$inspection$resources[[1]]$status,"ready")
    expect_identical(state$inspection$resources[[1]]$tables[[1]]$preview[[1]][1],"caf\u00e9")
    expect_identical(state$inspection$resources[[1]]$tables[[1]]$preview[[2]][1],"1,5")
    expect_true(verify_input(repo,f$v$version_id)$ok)
    latest<-utils::tail(list_configurations(repo,f$v$version_id)$config_id,1)
    saved<-get_configuration(repo,latest)
    expect_equal(saved$parser_detection[[f$v$resource_ids[1]]]$detector_version,"parser-detection-1.1")
    expect_equal(saved$parser_detection[[f$v$resource_ids[1]]]$encoding$status,"manual")
  })
})

test_that("public redetection also preserves explicitly confirmed manual settings", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id;value\n001;1,5\n'))
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
    session$setInputs(form_context=current_context()$token,encoding="latin1",delimiter=";",decimal_mark=".",quote="",save=1)
  })
  saved<-get_configuration(repo,utils::tail(list_configurations(repo,f$v$version_id)$config_id,1))
  again<-redetect_configuration(repo,saved$config_id,f$v$resource_ids[1],"tester")
  expect_identical(again$parsers,saved$parsers)
})

test_that("saving an unreadable preview never emits a success notification", {
  repo <- new_test_repo(); f <- full_fixture(repo,write_fixture('id,value\n001,2,3\n'))
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
    session$setInputs(form_context=current_context()$token,encoding="UTF-8",delimiter=",",decimal_mark=".",quote='"',save=1)
    expect_equal(state$inspection$resources[[1]]$status,"unreadable")
    expect_equal(state$notice_kind,"warning")
    expect_match(state$notice,"preview could not be generated",fixed=TRUE)
    expect_false(grepl("then select Next",state$notice,fixed=TRUE))
    expect_match(output$preview_summary$html,"UTF-8",fixed=TRUE)
    expect_match(output$preview_summary$html,"Expected fields",fixed=TRUE)
  })
})
