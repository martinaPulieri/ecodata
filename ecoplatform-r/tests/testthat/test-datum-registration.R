test_that("datum suggestions distinguish declarations, projected headers and absent evidence", {
  local_workspace_tasks()
  expect_equal(datum_suggestion(c("GAUSS BOAGA OVEST X","GAUSS BOAGA OVEST Y"))$value,"EPSG:3003")
  expect_equal(datum_suggestion(c("lat","lon"))$value,"")
  expect_equal(datum_suggestion(c("x","y"),list(geodeticDatum="EPSG:32633"))$value,"EPSG:32633")
  expect_equal(datum_suggestion(c("EPSG:3003","EPSG:3004"))$value,"")
  expect_length(datum_choices(),13)
})

test_that("projected numeric checks never convert source coordinates or apply degree bounds", {
  local_workspace_tasks()
  result <- projected_coordinate_assessment("1761998,2","4996281,44","EPSG:3003",",")
  expect_equal(result$checks[["GEO-01"]]$outcome,"pass")
  expect_equal(result$checks[["GEO-03"]]$outcome,"pass")
  expect_equal(result$checks[["GEO-04"]]$outcome,"not_applicable")
  expect_equal(result$original_values,list(x="1761998,2",y="4996281,44"))
  expect_equal(result$components$x$value,1761998.2)
  expect_null(result$components$latitude)
  expect_equal(projected_coordinate_assessment("bad","2","EPSG:3003")$checks[["GEO-03"]]$outcome,"finding")
})

test_that("locality screening uses only exact same-system references and preserves ambiguity", {
  local_workspace_tasks()
  layer <- sf::st_sf(kind="locality",name="Caleri",code="",geometry=sf::st_sfc(
    geographic_square(1760000,4990000,1770000,5000000),crs=3003))
  reference <- list(layers=list(places_3003=layer),available=list(places_3003=TRUE))
  point <- projected_coordinate_assessment("1765000","4995000","EPSG:3003")
  expect_equal(geographic_place_assessment(point,"Caleri",reference,"locality",100)$outcome,"pass")
  outside <- projected_coordinate_assessment("1780000","4995000","EPSG:3003")
  expect_equal(geographic_place_assessment(outside,"Caleri",reference,"locality",100)$outcome,"finding")
  near <- projected_coordinate_assessment("1760001","4995000","EPSG:3003")
  expect_equal(geographic_place_assessment(near,"Caleri",reference,"locality",100)$outcome,"uncertain")
  reference$layers$places_3003 <- rbind(layer,layer)
  expect_equal(geographic_place_assessment(point,"Caleri",reference,"locality",100)$outcome,"uncertain")
  reference$layers$places_3003 <- suppressWarnings(sf::st_set_crs(layer,32632))
  expect_equal(geographic_place_assessment(point,"Caleri",reference,"locality",100)$outcome,"not_evaluated")
  expect_equal(geographic_place_assessment(point,"Caleri",NULL,"locality",100)$outcome,"not_evaluated")
})

test_that("projected registrations persist with independent locality coverage", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("GAUSS BOAGA OVEST X,GAUSS BOAGA OVEST Y,LAGUNA\n1761998.2,4996281.44,Caleri\n"))
  request<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_geographic_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    group_id="sampling",columns=c(x=0,y=1,locality=2),crs=list(mode="table",value="EPSG:3003",evidence="Registered datum"),
    evidence="Run selections")),"tester",TRUE)
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","projected-locality",families="geography")
  execute_validation_run(repo$root,op$operation_id,"worker")
  rows<-query_validation_details(repo,op$operation_id,"geography")$records
  expect_length(rows,1)
  expect_equal(rows[[1]]$coordinate$original_values$x,"1761998.2")
  expect_equal(rows[[1]]$checks[["GEO-10"]]$outcome,"not_evaluated")
  expect_equal(get_validation_summary(repo,op$operation_id)$geography_counts[["GEO-10"]]$not_evaluated,1)
  expect_false(grepl("Nine|nine",get_validation_result(repo,op$operation_id)$families$geography$mappings[[1]]$reason))
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("one Run action registers geographic drafts without evidence fields or a save button", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("GAUSS BOAGA OVEST X,GAUSS BOAGA OVEST Y,LAGUNA\n1761998.2,4996281.44,Caleri\n"))
  immediate<-function(repo,context){r<-prepare_date_information(repo,context$version_id,context$config$config_id,context$workspace_revision)
    list(is_alive=function()FALSE,get_result=function()r,kill=function()NULL)}
  launch<-function(repo,operation_id)execute_validation_run(repo$root,operation_id,"shiny-worker")
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1)
      session$setInputs(validation_families="geography");session$setInputs(date_next=list(token=current_context()$token));date_information$poll();session$flushReact()
      tid<-date_information$local$request$preparation$tables[[1]]$table_id
      session$setInputs(geo_table=tid)
      prefix<-geography_information$prefix(tid)
      values<-list(count=1,`1_label`="sampling",`1_x`="0",`1_y`="1",`1_locality`="2",`1_crs_value`="EPSG:3003")
      do.call(session$setInputs,stats::setNames(values,paste0(prefix,names(values))))
      html<-output$geographic_group_fields$html
      expect_match(html,"Geodetic Datum",fixed=TRUE)
      expect_false(grepl("CRS evidence|Field confirmation evidence|Exact source category",html))
      expect_false(grepl("Save geographic|I confirm these geographic",output$geographic_table_form$html))
      expect_false(grepl("Only the date field",output$date_information_panel$html,fixed=TRUE))
      session$setInputs(info_structure_1="none")
      item<-guided_review$selected()
      session$setInputs(review_confirm=list(token=current_context()$token,id=item$id,signature=item$signature))
      session$setInputs(validation_families="geography",date_run=list(token=current_context()$token,request_id=date_information$local$request_id))
      runs<-list_validation_runs(repo)
      expect_equal(nrow(runs),1)
      if(nrow(runs)) {
        run<-get_validation_run(repo,runs$operation_id[1])
        expect_equal(unlist(run$request$families),"geography")
        expect_equal(query_validation_details(repo,run$operation_id,"geography")$total,1)
      }
    })
  },start_date_information_worker=immediate,start_validation_worker=launch,.package="ecodata")
})
