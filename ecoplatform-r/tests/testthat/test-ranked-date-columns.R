date_rank_fields<-function(headers,values)lapply(seq_along(headers),function(i)
  c(list(position=i-1L,header=headers[[i]]),infer_date_format(values[[i]])))

test_that("column ranking combines independent clues without confusing format ambiguity and column evidence", {
  local_workspace_tasks()
  fields<-date_rank_fields(c("id","sampling_date","mystery","eventDate","metadata","month_bucket","date_other","year"),
    list(c("2011","2012"),c("bad","NA"),c("2011-04-03","2011-05-04"),
      c("03/04/2011","05/06/2011"),c("notes","notes"),c("2011-04","2011-05"),
      c("2011-04-03","bad"),c("2011","2012")))
  ranked<-rank_date_columns(fields)
  expect_equal(vapply(ranked,`[[`,numeric(1),"position"),c(3,7,6,2,5,1,0))
  expect_equal(vapply(ranked,`[[`,integer(1),"rank"),1:7)
  expect_equal(ranked[[1]]$evidence_kind,"header_and_values")
  expect_null(ranked[[1]]$selected)
  expect_setequal(unlist(ranked[[1]]$candidates),c("dmy-slash","mdy-slash"))
  expect_equal(ranked[[4]]$evidence_kind,"values")
  expect_equal(ranked[[6]]$evidence_kind,"header")
  expect_true(ranked[[7]]$year_like)
  expect_equal(ranked[[7]]$header,"id")
  expect_identical(fields[[1]]$sample$values,list("2011","2012"))
})

test_that("ranking uses sample support and stable positional ties while preserving duplicate and blank headers", {
  local_workspace_tasks()
  fields<-date_rank_fields(c("","duplicate","duplicate","elsewhere"),
    list(c("2011-04-03","bad"),c("2011-04-03","2011-05-04"),
      c("2011-04-03","2011-05-04"),c("2011-04-03","","")))
  ranked<-rank_date_columns(fields)
  expect_equal(vapply(ranked,`[[`,numeric(1),"position"),c(1,2,3,0))
  expect_identical(ranked[[4]]$header,"")
  expect_identical(ranked[[4]]$examples,list("2011-04-03","bad"))
  expect_identical(ranked[[4]]$example_row_numbers,list(1L,2L))
  expect_equal(vapply(rank_date_columns(rev(fields)),`[[`,numeric(1),"position"),c(1,2,3,0))
  expect_length(rank_date_columns(date_rank_fields("notes",list(c("text","NA")))),0)
})

test_that("prepared suggestions reach Shiny in ranked groups with all columns selectable and no automatic declaration", {
  local_workspace_tasks()
  repo<-new_test_repo()
  f<-full_fixture(repo,write_fixture("notes,col_17,sampling_date,id\nalpha,2011-04-03,03/04/2011,001\nbeta,2011-05-04,05/06/2011,002\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  expect_equal(vapply(request$date_fields[[1]]$suggestions,`[[`,numeric(1),"position"),c(2,1))
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id)
    before<-list_configurations(repo,f$v$version_id)
    date_information$local$request<-request;date_information$local$status<-"ready"
    session$flushReact()
    session$setInputs(validation_families="dates")
    doc<-xml2::read_html(output$date_information_fields$html)
    selector<-xml2::xml_find_first(doc,"//select[contains(@id,'info_fields_1')]")
    options<-xml2::xml_find_all(selector,".//option")
    expect_equal(xml2::xml_attr(options,"value"),c("","2","1","0","3"))
    expect_equal(xml2::xml_attr(xml2::xml_find_all(selector,"./optgroup"),"label"),c("Suggested columns","Other columns"))
    expect_length(xml2::xml_find_all(selector,".//option[@selected and @value!='']"),0)
    expect_length(xml2::xml_find_all(doc,"//table"),0)
    session$setInputs(info_structure_1="single",info_fields_1="0")
    expect_match(output$info_formats_1$html,"Date format: notes",fixed=TRUE)
    do.call(session$setInputs,stats::setNames(list("ymd-dash"),date_information$format_id(1,0)))
    session$setInputs(info_fields_1=c("0","1"))
    formats<-xml2::read_html(output$info_formats_1$html)
    chosen<-xml2::xml_attr(xml2::xml_find_first(formats,paste0("//select[@id='",session$ns(date_information$format_id(1,0)),"']/option[@selected]")),"value")
    expect_equal(chosen,"ymd-dash")
    expect_equal(list_configurations(repo,f$v$version_id),before)
    expect_equal(nrow(list_validation_runs(repo)),0)
    expect_true(verify_input(repo,f$v$version_id)$ok)
  })
})

test_that("ranked choices restore a saved manual field even when it is not suggested", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("notes,eventDate\nnot a date,2011-04-03\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  saved<-save_date_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    columns=c(value=0),pattern_id="dmy-slash")),"tester")
  request<-prepare_date_information(repo,f$v$version_id,saved$config_id)
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=saved$config_id)
    date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
    session$setInputs(validation_families="dates")
    doc<-xml2::read_html(output$date_information_fields$html)
    selected<-xml2::xml_attr(xml2::xml_find_all(doc,"//select[contains(@id,'info_fields_1')]//option[@selected]"),"value")
    expect_equal(selected,"0")
    session$setInputs(info_structure_1="single",info_fields_1="0")
    doc<-xml2::read_html(output$info_formats_1$html)
    selected<-xml2::xml_attr(xml2::xml_find_all(doc,"//option[@selected]"),"value")
    expect_equal(selected,"dmy-slash")
  })
})
