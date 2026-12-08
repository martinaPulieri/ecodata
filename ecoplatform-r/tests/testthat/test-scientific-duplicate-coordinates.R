coordinate_columns <- function() list(taxon=0L,date=1L,location=2L,latitude=3L,longitude=4L,datum=5L,values=6L)

test_that("coordinates distinguish known sites and missing rows only produce flagged fallback groups", {
  x<-data.frame(taxon=rep("Q",5),date=rep("2020",5),place=rep("A",5),
    lat=c("1","1","2","",""),lon=c("3","3","4","",""),datum=rep("WGS84",5),value=rep("5",5))
  for(profile in c("abundance","biological_measurement","environmental_measurement")){
    cols<-coordinate_columns();if(profile=="environmental_measurement")cols$taxon<-NULL
    expect_error(out<-find_scientific_duplicates(x,profile,cols,assess_conflicts=FALSE),NA)
    if(!exists("out"))next
    precise<-out$matches[out$match_precisions=="coordinates"]
    fallback<-out$matches[out$match_precisions=="locality_only"]
    expect_equal(precise,list(1:2))
    expect_equal(fallback,list(c(1L,2L,4L,5L),3:5))
    expect_false(any(vapply(out$matches,function(g)1L%in%g&&3L%in%g,logical(1))))
    expect_equal(out$summary$affected_rows,5L)
    expect_equal(out$summary$coordinate_matching_groups,1L)
    expect_equal(out$summary$locality_only_matching_groups,2L)
    expect_length(out$insufficient,0L)
    rm(out)
  }
})

test_that("partial and declared missing coordinates fall back but missing locality stays insufficient", {
  x<-data.frame(taxon=rep("Q",5),date=rep("2020",5),place=c("A","A","A","","A"),
    lat=c("0","0","NA","0","0"),lon=c("0","","0","0","0"),datum=c("D","D","D","D","E"),value=rep("5",5))
  before<-x
  expect_error(out<-find_scientific_duplicates(x,"abundance",coordinate_columns(),"NA"),NA)
  if(exists("out")){
    expect_equal(out$insufficient,4L)
    expect_equal(out$matches,list(c(1L,2L,3L),c(2L,3L,5L)))
    expect_true(all(out$match_precisions=="locality_only"))
    expect_equal(out$summary$coordinate_ready_rows,2L)
    expect_equal(out$summary$locality_fallback_rows,2L)
  }
  expect_identical(x,before)
  cols<-coordinate_columns();cols$longitude<-NULL
  expect_error(find_scientific_duplicates(x,"abundance",cols),"latitude and longitude")
  cols<-coordinate_columns();cols$latitude<-2L
  expect_error(find_scientific_duplicates(x,"abundance",cols),"reused")
})

test_that("coordinate matching stays exact, location is conjunctive and conflicts respect coordinates", {
  x<-data.frame(taxon=rep("Q",4),date=rep("2020",4),place=c("A","A","B","A"),
    lat=c("1","1.0","1","1"),lon=rep("2",4),datum=rep("D",4),value=c("5","5","5","7"))
  expect_error(out<-find_scientific_duplicates(x,"abundance",coordinate_columns()),NA)
  if(exists("out")){
    expect_length(out$matches,0L);expect_equal(out$conflicts,list(c(1L,4L)))
    expect_equal(out$conflict_precisions,"coordinates")
  }
  expect_error(find_scientific_duplicates(x,"abundance",coordinate_columns(),cancelled=function()TRUE),"cancelled")
})

test_that("a missing datum cannot discard available contradictory coordinates", {
  x<-data.frame(taxon=rep("Q",3),date=rep("2020",3),place=rep("A",3),
    lat=c("1","9","1"),lon=c("2","8","2"),datum=c("D","",""),value=rep("5",3))
  out<-find_scientific_duplicates(x,"abundance",coordinate_columns())
  expect_equal(out$matches,list(c(1L,3L)))
  expect_equal(out$match_precisions,"coordinates_datum_unknown")
  expect_equal(out$summary$coordinate_ready_rows,3L)
  expect_equal(out$summary$locality_fallback_rows,0L)
  expect_equal(out$summary$datum_unknown_rows,2L)
  x$value[[2]]<-"7"
  expect_length(find_scientific_duplicates(x,"abundance",coordinate_columns())$conflicts,0L)
})

test_that("coordinate fields and fallback precision survive saved runs, queries and restart", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id,taxon,date,place,lat,lon,datum,value\na,Q,2020,A,1,2,D,5\nb,Q,2020,A,1,2,D,5\nc,Q,2020,A,,,D,5\nd,Q,2020,A,9,8,D,5\n'))
  req<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  expect_error(cfg<-save_scientific_duplicate_declarations(repo,req,list(list(table_id=req$preparation$tables[[1]]$table_id,
    profile="abundance",record_id_columns=0L,columns=lapply(coordinate_columns(),function(p)p+1L))),"tester",TRUE),NA)
  if(!exists("cfg"))return()
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","coordinate-candidates",0L,families=c("duplicates","scientific_duplicates"))
  execute_validation_run(repo$root,op$operation_id,"coordinate-worker")
  expect_equal(get_validation_run(repo,op$operation_id)$frozen$scientific_duplicate_rules$version,"scientific-duplicates-1.5")
  s<-get_validation_summary(repo,op$operation_id)$scientific_duplicate_counts
  expect_equal(s$coordinate_matching_groups,1L);expect_equal(s$locality_only_matching_groups,2L)
  expect_equal(s$affected_rows,4L)
  groups<-query_validation_details(repo,op$operation_id,"duplicate_check",status="matching")$records
  expect_equal(vapply(groups,`[[`,character(1),"spatial_precision"),c("coordinates","locality_only","locality_only"))
  expect_match(groups[[2]]$reason,"Less precise",fixed=TRUE)
  expect_equal(unlist(groups[[2]]$row_numbers),1:3)
  expect_equal(groups[[2]]$original_rows[[3]][[5]],"")
  reopened<-open_repository(repo$root);on.exit(close_repository(reopened),add=TRUE)
  expect_equal(get_validation_summary(reopened,op$operation_id)$scientific_duplicate_counts$locality_only_matching_groups,2L)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("fallback expansion is bounded and coordinate groups keep whole-group budgets", {
  x<-data.frame(taxon=rep("Q",4),date=rep("2020",4),place=rep("A",4),
    lat=c("1","2","",""),lon=c("3","4","",""),datum=rep("D",4),value=rep("5",4))
  expect_error(scientific_spatial_groups(x,1:4,c(0L,1L,2L,6L),3:5,c(TRUE,TRUE,FALSE,FALSE),function()FALSE,max_members=5L),"membership quota")
  paired<-x[1:2,];paired$lat<-c("1","1");paired$lon<-c("2","2");paired$datum<-c("D","")
  expect_error(two<-scientific_spatial_groups(paired,1:2,c(0L,1L,2L,6L),3:5,c(TRUE,TRUE),function()FALSE,
    max_members=2L,datum_ready=c(TRUE,FALSE)),NA)
  if(exists("two"))expect_equal(two$groups,list(1:2))
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('taxon,date,place,lat,lon,datum,value\nQ,2020,A,1,2,D,5\nQ,2020,A,1,2,D,5\nQ,2020,A,,,D,5\n'))
  req<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_scientific_duplicate_declarations(repo,req,list(list(table_id=req$preparation$tables[[1]]$table_id,
    profile="abundance",columns=coordinate_columns())),"tester",TRUE)
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","coordinate-budget",0L,families="scientific_duplicates",max_output_rows=2L)
  execute_validation_run(repo$root,op$operation_id,"coordinate-budget-worker")
  s<-get_validation_summary(repo,op$operation_id)$scientific_duplicate_counts
  expect_equal(s$matching_groups,2L);expect_equal(s$affected_rows,3L)
  expect_equal(s$saved_findings,1L);expect_equal(s$omitted_findings,1L);expect_equal(s$omitted_members,3L)
})

test_that("Shiny collects coordinates, displays precision and invalidates coordinate edits", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id,date,place,lat,lon,datum,value\na,2020,A,1,2,D,5\nb,2020,A,1,2,D,5\nc,2020,A,,,D,5\nd,2020,A,9,8,D,5\n'))
  req<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo,duplicate_settings=workspace_scientific_duplicates),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token)
      date_information$local$request<-req;date_information$local$status<-"ready";session$flushReact()
      t<-req$preparation$tables[[1]]
      session$setInputs(validation_families="duplicate_check",sd_table=t$table_id)
      p<-scientific_duplicate_input_prefix(current_context()$token,t$table_id)
      draft<-stats::setNames(list("environmental_measurement","1","2","3","4","5","6","locality"),
        paste0(p,c("profile","date","location","latitude","longitude","datum","values","precision")))
      do.call(session$setInputs,draft)
      expect_match(output$scientific_duplicate_fields$html,"Latitude column",fixed=TRUE)
      expect_match(output$scientific_duplicate_fields$html,"Longitude column",fixed=TRUE)
      do.call(session$setInputs,stats::setNames(list(TRUE),paste0(p,"confirmed")))
      do.call(session$setInputs,stats::setNames(list(character()),paste0(p,"datum")))
      click<-list(token=current_context()$token,request_id=date_information$local$request_id)
      session$setInputs(date_run=click)
      expect_equal(nrow(list_validation_runs(repo)),0L)
      expect_match(state$notice,"confirm",ignore.case=TRUE)
      do.call(session$setInputs,stats::setNames(list("5"),paste0(p,"datum")))
      do.call(session$setInputs,stats::setNames(list(TRUE),paste0(p,"confirmed")))
      session$setInputs(date_run=click)
      id<-date_information$local$operation;expect_false(is.null(id));if(is.null(id))stop(state$notice)
      run<-get_validation_run(repo,id)
      expect_equal(unlist(scientific_duplicate_comparisons(run$frozen$configuration)[[1]]$columns$latitude),3L)
      session$setInputs(config=run$frozen$config_id,validation_result=id,validation_detail="duplicate_check",validation_filter="matching",validation_page=1,validation_page_size="25")
      expect_match(output$validation_details,"Less precise: locality only",fixed=TRUE)
      expect_match(output$validation_details,"Locality and coordinates",fixed=TRUE)
      expect_match(output$validation_summary$html,"Matches using locality only",fixed=TRUE)
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"coordinate-shiny-worker"),.package="ecodata")
})
