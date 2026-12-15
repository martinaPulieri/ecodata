mixed_unit_text <- paste0("eventID,eventDurationValue,eventDurationUnit,organismQuantity,organismQuantityType,abundanceFlux,biomass,biomassFlux\n",
  "A,24,day,1,individual,0.83,0.005,0.004\nB,NA,NA,2,individual,1.66,NA,NA\n")

test_that("mixed measurement proposals pair only related unit columns", {
  local_workspace_tasks()
  x<-unit_fixture(mixed_unit_text);p<-unit_overview_plan(x$table,x$f$cfg)
  expect_equal(p$positions,c(1,3,5,6,7))
  expect_equal(p$unit_columns,c(2,4))
  expect_equal(p$all_rows[["1"]]$source,list(kind="column",position=2))
  expect_equal(p$all_rows[["3"]]$source,list(kind="column",position=4))
  expect_equal(unname(vapply(p$all_rows[c("5","6","7")],function(r)r$source$kind,character(1))),rep("unknown",3))
  maps<-unit_overview_mappings(x$table,p,p$positions,list(),"tester")
  r<-resolve_unit_sources(x$table,maps)
  expect_equal(r$records$unit_expression[r$records$value_position==1],c("day","NA"))
  expect_true(all(r$records$status[r$records$value_position%in%c(5,6,7)]=="unknown"))
  expect_equal(x$table$data$biomass,c("0.005","NA"))
})

test_that("named units cannot spread to unrelated numeric measurements", {
  local_workspace_tasks()
  x<-unit_fixture("organismQuantity,organismQuantityType,biomass\n1,individual,2\n")
  p<-unit_overview_plan(x$table,x$f$cfg)
  expect_equal(p$positions,c(0,2))
  expect_equal(p$all_rows[["0"]]$source$position,1)
  expect_equal(p$all_rows[["2"]]$source$kind,"unknown")
})

test_that("numeric proposals tolerate missing markers without rewriting them", {
  local_workspace_tasks()
  x<-unit_fixture("stationID,biomass,biomassFlux,empty,category\n1,NA,N/A,NA,A\n2,2.4,0.4,NA,B\n")
  p<-unit_overview_plan(x$table,x$f$cfg)
  expect_equal(p$positions,c(1,2))
  expect_equal(x$table$data$biomass,c("NA","2.4"))
})

test_that("duplicate name matches and header-column conflicts require a choice", {
  local_workspace_tasks()
  x<-unit_fixture("temperatureValue,temperatureUnit,temperatureUnit\n1,C,K\n")
  p<-unit_overview_plan(x$table,x$f$cfg)
  expect_equal(p$positions,0)
  expect_null(p$all_rows[["0"]]$source$kind)
  expect_error(unit_overview_mappings(x$table,p,0,list(),"tester"),"Choose.*source")
  y<-unit_fixture("temperatureValue (C),temperatureUnit\n1,K\n")
  q<-unit_overview_plan(y$table,y$f$cfg)
  expect_null(q$all_rows[["0"]]$source$kind)
})

test_that("mixed overview renders separate source editors and keeps edits independent", {
  local_workspace_tasks()
  x<-unit_fixture(mixed_unit_text)
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=x$f$cfg,token="mixed-overview",workspace_revision=0L))
  shiny::testServer(unit_overview_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(enabled=TRUE,prepare=1)
    markup<-xml2::read_html(output$overview$html)
    expect_length(xml2::xml_find_all(markup,"//table[contains(@class,'unit-overview-table')]/tbody/tr"),5)
    expect_false(grepl("Shared unit for measurement columns",output$overview$html,fixed=TRUE))
    expect_match(output$overview$html,"Unit and source",fixed=TRUE)
    p<-field_prefix(current_table(),6)
    do.call(session$setInputs,stats::setNames(list("manual","mg"),paste0(p,c("kind","manual_expression"))))
    maps<-collect()$mappings
    at<-function(pos)Filter(function(m)pos%in%vapply(m$value_columns,`[[`,numeric(1),"position"),maps)[[1]]$source
    expect_equal(at(1)$position,2)
    expect_equal(at(3)$position,4)
    expect_equal(at(5)$kind,"unknown")
    expect_equal(at(6)$expression,"mg")
    expect_equal(at(7)$kind,"unknown")
    id<-paste0(field_prefix(current_table(),6),"summary")
    expect_match(output[[id]]$html,"mg",fixed=TRUE)
    expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
  })
})

test_that("Run checks saves mixed associations and leaves unknown units unassessed", {
  local_workspace_tasks()
  x<-unit_fixture(mixed_unit_text)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=x$repo),{
      session$setInputs(actor="tester",resource=x$table$resource_id,config=x$f$cfg$config_id)
      ctx<-current_context();session$setInputs(form_context=ctx$token,validation_families="units")
      date_information$local$request<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,0L,families="units")
      date_information$local$status<-"ready";session$flushReact()
      session$setInputs(date_run=list(token=ctx$token,request_id=date_information$local$request_id))
      id<-date_information$local$operation
      expect_false(is.null(id),info=state$notice)
      frozen<-get_validation_run(x$repo,id)$frozen$configuration
      maps<-unit_source_mappings(frozen)
      expect_equal(sum(vapply(maps,function(m)length(m$value_columns),integer(1))),5)
      expect_equal(frozen$revision,2)
      counts<-get_validation_summary(x$repo,id)$unit_counts
      expect_equal(counts$listed,3)
      expect_equal(counts$not_found,1)
      expect_equal(counts$not_assessed,6)
      expect_equal(counts$missing,0)
      expect_true(verify_input(x$repo,x$f$v$version_id)$ok)
    })
  },start_validation_worker=function(repo,id){execute_validation_run(repo$root,id,"mixed-worker");list(operation_id=id)},.package="ecodata")
})
