test_that("century controls default to unspecified and place the range alongside the policy", {
  local_workspace_tasks()
  html<-as.character(date_century_policy_ui(identity,"date-format"))
  doc<-xml2::read_html(html)
  expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,"//select[@id='date-format_century_mode']/option[@selected]"),"value"),"unspecified")
  expect_length(xml2::xml_find_all(doc,"//div[contains(@class,'date-century-row')]/div//select[@id='date-format_century_mode']"),1)
  expect_length(xml2::xml_find_all(doc,"//div[contains(@class,'date-century-row')]/div//select[@id='date-format_century_base']"),1)
  expect_false(grepl("Interpretation preview",html,fixed=TRUE))
  restored<-xml2::read_html(as.character(date_century_policy_ui(identity,"date-format",list(mode="fixed",century=1900))))
  expect_equal(xml2::xml_attr(xml2::xml_find_first(restored,"//select[@id='date-format_century_base']/option[@selected]"),"value"),"1900")
})

test_that("rebuilding controls retains invalid and inactive century drafts", {
  local_workspace_tasks()
  doc<-xml2::read_html(as.character(date_century_policy_ui(identity,"format",NULL,
    draft=list(mode="cutoff",base="1900",cutoff=99))))
  expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,"//input[@id='format_century_cutoff']"),"value"),"99")
  expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,"//select[@id='format_century_mode']/option[@selected]"),"value"),"cutoff")
  expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,"//select[@id='format_century_base']/option[@selected]"),"value"),"1900")
  doc<-xml2::read_html(as.character(date_century_policy_ui(identity,"format",NULL,
    draft=list(mode="unspecified",base="1900",cutoff=25))))
  expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,"//input[@id='format_century_cutoff']"),"value"),"25")
  expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,"//select[@id='format_century_base']/option[@selected]"),"value"),"1900")
})

test_that("draft collection binds century choices to the exact selected field and format", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("date,other\n24/05/11,2011-05-24\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  tables<-request$preparation$tables;fid<-function(i,j)paste0("format_",i,"_",j)
  input<-list(info_structure_1="single",info_fields_1=c("0","1"),format_1_0="dmy-slash-yy",format_1_1="ymd-dash",
    format_1_0_century_mode="cutoff",format_1_0_century_cutoff=49)
  d<-collect_date_selections(input,tables,fid)
  expect_equal(d[[1]]$century_policy,list(mode="cutoff",cutoff=49))
  expect_null(d[[2]]$century_policy)
  input$format_1_0_century_cutoff<-99
  before<-nrow(list_configurations(repo,f$v$version_id))
  expect_error(collect_date_selections(input,tables,fid),"cutoff")
  expect_equal(nrow(list_configurations(repo,f$v$version_id)),before)
  input$format_1_0_century_mode<-NULL
  expect_equal(collect_date_selections(input,tables,fid)[[1]]$century_policy,list(mode="unspecified"))
})

test_that("saved policies reload in Shiny with date format beside date field", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("date,other\n24/05/11,17/06/12\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_date_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    columns=c(value=0),pattern_id="dmy-slash-yy",century_policy=list(mode="cutoff",cutoff=49))),"tester")
  request<-prepare_date_information(repo,f$v$version_id,cfg$config_id)
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(actor="tester",resource=f$v$resource_ids[1],config=cfg$config_id)
    date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
    session$setInputs(validation_families="dates",info_structure_1="single",info_fields_1="0")
    doc<-xml2::read_html(output$date_information_fields$html)
    expect_length(xml2::xml_find_all(doc,"//div[contains(@class,'date-selection-row')]/div//select[contains(@id,'info_fields_1')]"),1)
    expect_length(xml2::xml_find_all(doc,"//div[contains(@class,'date-selection-row')]/div[contains(@class,'date-format-cell')]//div[contains(@id,'info_formats_1')]"),1)
    html<-output$info_centuries_1$html
    expect_match(html,"Explicit cutoff",fixed=TRUE)
    doc<-xml2::read_html(html)
    expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,"//select[contains(@id,'_century_mode')]/option[@selected]"),"value"),"cutoff")
    expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,"//input[contains(@id,'_century_cutoff')]"),"value"),"49")
    id<-date_information$format_id(1,0)
    do.call(session$setInputs,stats::setNames(list("cutoff",99),c(date_century_input_id(id,"mode"),date_century_input_id(id,"cutoff"))))
    session$setInputs(info_fields_1=c("0","1"))
    doc<-xml2::read_html(output$info_centuries_1$html)
    expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,paste0("//input[@id='",session$ns(date_century_input_id(id,"cutoff")),"']")),"value"),"99")
  })
})

test_that("Run checks rejects an invalid cutoff then saves and executes the reviewed policy", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("date\n24/05/11\n29/02/00\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token)
      date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
      session$setInputs(validation_families="dates",info_structure_1="single",info_fields_1="0")
      id<-date_information$format_id(1,0)
      do.call(session$setInputs,stats::setNames(list("dmy-slash-yy","cutoff",99),c(id,
        date_century_input_id(id,"mode"),date_century_input_id(id,"cutoff"))))
      click<-list(token=current_context()$token,request_id=date_information$local$request_id)
      session$setInputs(date_run=click)
      expect_match(state$notice,"cutoff")
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),1)
      expect_equal(nrow(list_validation_runs(repo)),0)
      do.call(session$setInputs,stats::setNames(list("fixed","2000"),c(
        date_century_input_id(id,"mode"),date_century_input_id(id,"base"))))
      # Changing only the policy does not rebuild the format dropdown.
      format_html<-output$info_formats_1$html
      session$setInputs(validation_families=c("dates","structure"))
      expect_identical(output$info_formats_1$html,format_html)
      session$setInputs(validation_families="dates",date_run=click)
      op<-date_information$local$operation
      expect_false(is.null(op),info=state$notice)
      if(!is.null(op)) {
        expect_equal(get_validation_run(repo,op)$frozen$configuration$validation_spec$date_mappings[[1]]$century_policy,
          list(century=2000,mode="fixed"))
        expect_equal(get_validation_summary(repo,op)$calendar_counts$valid_date,2)
        expect_equal(query_validation_details(repo,op,"calendar")$records[[2]]$original_values$value,"29/02/00")
        session$setInputs(validation_result=op,calendar_page_size="25",calendar_page=1)
        expect_match(output$calendar_saved_details,"Century policy",fixed=TRUE)
        expect_match(output$calendar_saved_details,"2011",fixed=TRUE)
      }
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"century-ui-worker"),.package="ecodata")
})

test_that("historical calendar rules retain their original two-digit-year limitation", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-calendar_fixture(repo,"date\n24/05/11\n","dmy-slash-yy")
  old_rules<-catalogue_snapshot(read_validation_catalogue("calendar-rules-1.0","calendar-rules-1.0"))
  testthat::with_mocked_bindings({id<-calendar_run(repo,f,"legacy-century")},
    freeze_calendar_rules=function()old_rules,.package="ecodata")
  row<-query_validation_details(repo,id,"calendar")$records[[1]]
  expect_equal(row$status,"not_fully_assessable")
  expect_equal(row$assessment$policy_version,"CAL-1.0")
  expect_equal(row$assessment$engine_version,"calendar-dates-core-0.2")
  expect_null(row$assessment$year_resolution)
})
