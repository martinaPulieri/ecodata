date_receipt_fixture<-function(request,declarations,actor="tester",request_id="receipt-test") {
  list(contract_version="date-session-confirmations-1.0",request_id=request_id,
    base_config_id=request$config_id,base_config_hash=request$config_hash,
    workspace_revision=request$workspace_revision,actor_id=actor,
    entries=lapply(declarations,function(d)list(table_id=d$table_id,columns=as.list(d$columns),pattern_id=d$pattern_id,
      column_confirmation=list(binding_stamp=paste(rep("a",64),collapse=""),confirmed=TRUE,confirmed_at="2026-12-03T10:00:00.000001Z"),
      format_confirmation=list(binding_stamp=paste(rep("b",64),collapse=""),confirmed=TRUE,confirmed_at="2026-12-03T10:01:00.000001Z"))))
}

test_that("confirmed positional columns and exact formats persist with separate events and source identity", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("date,date,month,year\n03/04/2011,2011-04-03,04,2011\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id);tid<-request$preparation$tables[[1]]$table_id
  declarations<-list(list(table_id=tid,columns=c(value=0),pattern_id="dmy-slash"),
    list(table_id=tid,columns=c(value=1),pattern_id="ymd-dash"),
    list(table_id=tid,columns=c(month=2,year=3),pattern_id="split-month-year"))
  events<-date_receipt_fixture(request,declarations)
  saved<-save_date_declarations(repo,request,declarations,"tester",confirmations=events)
  selection<-get_configuration(repo,saved$config_id)$metadata$date_format_selection
  expect_equal(selection$contract_version,"date-selection-1.0")
  expect_length(selection$mapping_ids,3);expect_length(selection$confirmations,3)
  for(i in 1:3) {
    receipt<-selection$confirmations[[i]]
    expect_equal(receipt$contract_version,"date-confirmation-1.0")
    expect_equal(receipt$actor_id,"tester")
    expect_equal(receipt$base_config_id,f$cfg$config_id)
    expect_equal(receipt$base_config_hash,f$cfg$context_hash)
    expect_equal(receipt$request_id,"receipt-test")
    expect_equal(receipt$table$table_id,tid)
    expect_equal(receipt$resource_sha256,get_input(repo,f$v$version_id)$resources$sha256[[1]])
    expect_equal(receipt$pattern_id,declarations[[i]]$pattern_id)
    expect_equal(receipt$pattern_catalogue_version,"date-patterns-1.3")
    expect_equal(receipt$column_confirmation,events$entries[[i]]$column_confirmation)
    expect_equal(receipt$format_confirmation,events$entries[[i]]$format_confirmation)
  }
  expect_equal(selection$confirmations[[1]]$columns$value$position,0)
  expect_equal(selection$confirmations[[2]]$columns$value$position,1)
  expect_equal(selection$confirmations[[1]]$columns$value$original_header,"date")
  expect_equal(selection$confirmations[[2]]$columns$value$original_header,"date")
  expect_setequal(names(selection$confirmations[[3]]$columns),c("month","year"))
  expect_null(selection$confirmations[[3]]$columns$day)
  expect_null(get_configuration(repo,f$cfg$config_id)$metadata$date_format_selection)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("mismatched or incomplete confirmation evidence is rejected without creating a revision", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("first,second\n03/04/2011,2011-04-03\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  ds<-list(list(table_id=request$preparation$tables[[1]]$table_id,columns=c(value=0),pattern_id="dmy-slash"))
  valid<-date_receipt_fixture(request,ds)
  invalid<-list()
  bad<-valid;bad$entries[[1]]$columns$value<-1;invalid[[1]]<-bad
  bad<-valid;bad$entries[[1]]$pattern_id<-"mdy-slash";invalid[[2]]<-bad
  bad<-valid;bad$entries[[1]]$format_confirmation$confirmed<-FALSE;invalid[[3]]<-bad
  bad<-valid;bad$entries[[1]]$column_confirmation<-NULL;invalid[[4]]<-bad
  bad<-valid;bad$base_config_hash<-"wrong";invalid[[5]]<-bad
  bad<-valid;bad$actor_id<-"another-operator";invalid[[6]]<-bad
  bad<-valid;bad$entries<-list();invalid[[7]]<-bad
  bad<-valid;bad$entries[[1]]$format_confirmation$confirmed_at<-"";invalid[[8]]<-bad
  for(evidence in invalid) {
    expect_error(save_date_declarations(repo,request,ds,"tester",confirmations=evidence),"confirmation|Confirmation")
    expect_equal(nrow(list_configurations(repo,f$v$version_id)),1)
  }
})

test_that("editing one table preserves other saved selections and removes deselected receipts", {
  local_workspace_tasks()
  repo<-new_test_repo();v<-register_input(c(write_fixture("first,second\n2011-04-03,03/04/2011\n"),
    write_fixture("date\n15/03/2011\n")),list(title="Two saved sources"),repo)
  cfg<-make_config(repo,v$version_id);request<-prepare_date_information(repo,v$version_id,cfg$config_id)
  tids<-vapply(request$preparation$tables,`[[`,character(1),"table_id")
  ds<-list(list(table_id=tids[[1]],columns=c(value=0),pattern_id="ymd-dash"),
    list(table_id=tids[[1]],columns=c(value=1),pattern_id="dmy-slash"),
    list(table_id=tids[[2]],columns=c(value=0),pattern_id="dmy-slash"))
  first<-save_date_declarations(repo,request,ds,"tester",confirmations=date_receipt_fixture(request,ds))
  request<-prepare_date_information(repo,v$version_id,first$config_id)
  replacement<-list(list(table_id=tids[[1]],columns=c(value=1),pattern_id="mdy-slash"))
  second<-save_date_declarations(repo,request,replacement,"tester",replace_table_ids=tids[[1]],
    confirmations=date_receipt_fixture(request,replacement,request_id="replacement"))
  scope<-second$metadata$date_format_selection
  expect_length(scope$mapping_ids,2);expect_length(scope$confirmations,2)
  expect_equal(sort(vapply(scope$confirmations,`[[`,character(1),"pattern_id")),sort(c("dmy-slash","mdy-slash")))
  retained<-Filter(function(r)r$table$table_id==tids[[2]],scope$confirmations)
  expect_equal(retained,first$metadata$date_format_selection$confirmations[3])
  expect_false(first$validation_spec$date_mappings[[1]]$mapping_id%in%unlist(scope$mapping_ids))
  expect_length(run_date_validation(repo,v$version_id,second$config_id)$mappings,2)
  expect_length(get_configuration(repo,first$config_id)$metadata$date_format_selection$confirmations,3)
  # Older programmatic declarations still work and do not invent two UI events.
  request<-prepare_date_information(repo,v$version_id,second$config_id)
  third<-save_date_declarations(repo,request,replacement,"tester",replace_table_ids=tids[[1]])
  expect_length(third$metadata$date_format_selection$confirmations,1)
  expect_equal(third$metadata$date_format_selection$confirmations[[1]]$table$table_id,tids[[2]])
})

test_that("guided Run saves selected formats without inventing legacy confirmation events", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("date\n03/04/2011\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  launch<-function(repo,id)execute_validation_run(repo$root,id,"saved-date-confirmation-test")
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token)
      date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
      session$setInputs(info_structure_1="single",info_fields_1="0")
      do.call(session$setInputs,stats::setNames(list("mdy-slash"),date_information$format_id(1,0)))
      session$setInputs(validation_families="dates",date_run=list(token=current_context()$token,request_id=date_information$local$request_id))
      id<-date_information$local$operation
      if(is.null(id))stop(state$notice)
      run<-get_validation_run(repo,id)
      saved<-get_configuration(repo,run$frozen$config_id)
      expect_length(saved$metadata$date_format_selection$confirmations,0)
      expect_equal(saved$validation_spec$date_mappings[[1]]$declared_pattern,"mdy-slash")
      expect_equal(run$frozen$configuration$metadata$date_format_selection,saved$metadata$date_format_selection)
      request2<-prepare_date_information(repo,f$v$version_id,saved$config_id)
      newer<-save_date_declarations(repo,request2,list(list(table_id=request2$preparation$tables[[1]]$table_id,
        columns=c(value=0),pattern_id="dmy-slash")),"tester")
      expect_equal(get_validation_run(repo,id)$frozen$configuration$metadata$date_format_selection,saved$metadata$date_format_selection)
      expect_equal(newer$validation_spec$date_mappings[[1]]$declared_pattern,"dmy-slash")
      expect_true(verify_input(repo,f$v$version_id)$ok)
    })
  },start_validation_worker=launch,.package="ecodata")
})

test_that("a new session reloads durable manual choices as editable unconfirmed drafts", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("notes,date\ntext,03/04/2011\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  ds<-list(list(table_id=request$preparation$tables[[1]]$table_id,columns=c(value=1),pattern_id="mdy-slash"))
  saved<-save_date_declarations(repo,request,ds,"tester",confirmations=date_receipt_fixture(request,ds))
  reopened<-open_repository(repo$root);withr::defer(close_repository(reopened))
  expect_equal(get_configuration(reopened,saved$config_id)$metadata$date_format_selection,saved$metadata$date_format_selection)
  request2<-prepare_date_information(reopened,f$v$version_id,saved$config_id)
  shiny::testServer(workspace_server,args=list(repo=reopened),{
    session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=saved$config_id)
    date_information$local$request<-request2;date_information$local$status<-"ready";session$flushReact()
    session$setInputs(validation_families="dates")
    doc<-xml2::read_html(output$date_information_fields$html)
    expect_equal(xml2::xml_attr(xml2::xml_find_all(doc,"//select[contains(@id,'info_fields_1')]//option[@selected]"),"value"),"1")
    expect_match(xml2::xml_text(doc),"Previously saved",fixed=TRUE)
    session$setInputs(info_structure_1="single",info_fields_1="1")
    formats<-xml2::read_html(output$info_formats_1$html)
    expect_equal(xml2::xml_attr(xml2::xml_find_all(formats,"//option[@selected]"),"value"),"mdy-slash")
    expect_false(grepl("Confirm date",output$date_information_fields$html,fixed=TRUE))
    expect_equal(nrow(list_configurations(reopened,f$v$version_id)),2)
    expect_true(verify_input(reopened,f$v$version_id)$ok)
  })
})

test_that("explicitly clearing the last table selection removes mappings and receipts without altering history", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("date\n03/04/2011\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id);tid<-request$preparation$tables[[1]]$table_id
  ds<-list(list(table_id=tid,columns=c(value=0),pattern_id="dmy-slash"))
  first<-save_date_declarations(repo,request,ds,"tester",confirmations=date_receipt_fixture(request,ds))
  request2<-prepare_date_information(repo,f$v$version_id,first$config_id)
  cleared<-save_date_declarations(repo,request2,list(),"tester",replace_table_ids=tid,
    confirmations=date_receipt_fixture(request2,list()))
  expect_length(cleared$validation_spec$date_mappings,0)
  expect_length(cleared$metadata$date_format_selection$mapping_ids,0)
  expect_length(cleared$metadata$date_format_selection$confirmations,0)
  expect_length(run_date_validation(repo,f$v$version_id,cleared$config_id)$mappings,0)
  expect_length(get_configuration(repo,first$config_id)$metadata$date_format_selection$confirmations,1)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("geography-only Run preserves unselected saved dates while saving geography", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("latitude,longitude,date\n45.5,12.5,03/04/2011\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id);tid<-request$preparation$tables[[1]]$table_id
  ds<-list(list(table_id=tid,columns=c(value=2),pattern_id="dmy-slash"))
  first<-save_date_declarations(repo,request,ds,"tester",confirmations=date_receipt_fixture(request,ds))
  request2<-prepare_date_information(repo,f$v$version_id,first$config_id)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=first$config_id)
      session$setInputs(form_context=current_context()$token)
      date_information$local$request<-request2;date_information$local$status<-"ready";session$flushReact()
      session$setInputs(info_structure_1="none",info_fields_1=character(),geo_table=tid)
      prefix<-geography_information$prefix(tid)
      values<-list(count=1,`1_label`="sampling",`1_latitude`="0",`1_longitude`="1",`1_crs_value`="EPSG:4326")
      do.call(session$setInputs,stats::setNames(values,paste0(prefix,names(values))))
      session$setInputs(validation_families="geography",date_run=list(token=current_context()$token,request_id=date_information$local$request_id))
      id<-date_information$local$operation;if(is.null(id))stop(state$notice)
      run<-get_validation_run(repo,id);saved<-run$frozen$configuration
      expect_equal(unlist(run$request$families),"geography")
      expect_identical(saved$metadata$date_format_selection,first$metadata$date_format_selection)
      expect_identical(saved$validation_spec$date_mappings,first$validation_spec$date_mappings)
      expect_length(geographic_groups(saved),1)
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),3)
      expect_length(get_configuration(repo,first$config_id)$metadata$date_format_selection$confirmations,1)
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"clear-date-geography"),.package="ecodata")
})

test_that("saving confirmation evidence rejects request headers that disagree with source bytes", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("date\n03/04/2011\n05/06/2011\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  ds<-list(list(table_id=request$preparation$tables[[1]]$table_id,columns=c(value=0),pattern_id="dmy-slash"))
  changed<-request;changed$preparation$tables[[1]]$schema$headers[[1]]<-"fabricated header"
  expect_error(save_date_declarations(repo,changed,ds,"tester",confirmations=date_receipt_fixture(changed,ds)),"table context|headers")
  expect_equal(nrow(list_configurations(repo,f$v$version_id)),1)
})
