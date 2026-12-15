test_that("saved geographic edge cases reconcile across summaries, pages and findings", {
  local_workspace_tasks()
  repo <- new_test_repo()
  source <- paste0("lat,lon,code,habitat,u,datum\n",
    "bad,2,AA,land,100,EPSG:4326\n",
    "NaN,2,AA,land,100,EPSG:4326\n",
    "2,,AA,land,100,EPSG:4326\n",
    ",,AA,land,100,EPSG:4326\n",
    "90,180,,sea,100,EPSG:4326\n",
    "-90,-180,,sea,100,EPSG:4326\n",
    "0,180,,sea,100,EPSG:4326\n",
    "0,-180,,sea,100,EPSG:4326\n",
    "0,0,AA,land,100,EPSG:4326\n",
    "2,2,AA,land,100,EPSG:32633\n",
    "2,12,AA,land,100,EPSG:4326\n",
    "2,24.99,,land,100,EPSG:4326\n",
    "5,5,,land,100,EPSG:4326\n",
    "90.000000000000000001,0,,sea,100,EPSG:4326\n",
    "0,180.000000000000000001,,sea,100,EPSG:4326\n",
    "2e0,+2,AA,land,100,EPSG:4326\n")
  f <- full_fixture(repo, write_fixture(source))
  request <- prepare_geographic_information(repo, f$v$version_id, f$cfg$config_id)
  declaration <- list(table_id=request$preparation$tables[[1]]$table_id,
    group_id="sampling", columns=c(latitude=0,longitude=1,country_code=2,environment=3,uncertainty=4,crs=5),
    crs=list(mode="column",value="",evidence="Synthetic source datum column"),
    evidence="Synthetic acceptance roles",environment_values=list(marine="sea",terrestrial="land"))
  cfg <- save_geographic_declarations(repo,request,list(declaration),"tester",TRUE)
  ref <- geography_reference_fixture()
  owned <- get_input(repo,f$v$version_id)$resources$owned_path[[1]]
  bytes <- readBin(owned,"raw",n=file.info(owned)$size)
  op <- submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","geo-matrix",
    families="geography",reference_root=ref$root,reference_manifest=ref$path)
  execute_validation_run(repo$root,op$operation_id,"matrix-worker")
  pages <- lapply(seq_len(4), function(page)
    query_validation_details(repo,op$operation_id,"geography",page=page,page_size=5))
  rows <- unlist(lapply(pages,`[[`,"records"),recursive=FALSE)
  expect_equal(vapply(pages,`[[`,numeric(1),"total"),rep(16,4))
  expect_equal(vapply(rows,`[[`,integer(1),"row_number"),seq_len(16))
  outcome <- function(row,id) rows[[row]]$checks[[id]]$outcome
  expect_equal(outcome(1,"GEO-03"),"finding")
  expect_equal(outcome(2,"GEO-03"),"finding")
  expect_equal(outcome(3,"GEO-02"),"finding")
  expect_equal(outcome(4,"GEO-03"),"not_evaluated")
  expect_equal(vapply(5:9,function(i)outcome(i,"GEO-04"),character(1)),rep("pass",5))
  expect_equal(outcome(10,"GEO-03"),"pass")
  expect_equal(outcome(10,"GEO-04"),"not_evaluated")
  expect_equal(outcome(10,"GEO-05"),"pass")
  expect_equal(outcome(11,"GEO-06"),"finding")
  expect_equal(outcome(12,"GEO-07"),"uncertain")
  expect_equal(outcome(13,"GEO-07"),"uncertain")
  expect_equal(outcome(14,"GEO-04"),"finding")
  expect_equal(outcome(15,"GEO-04"),"finding")
  expect_equal(outcome(16,"GEO-03"),"pass")
  expect_equal(rows[[14]]$coordinate$original_values$latitude,"90.000000000000000001")
  expect_equal(rows[[16]]$coordinate$original_values$latitude,"2e0")
  expect_equal(rows[[16]]$coordinate$original_values$longitude,"+2")

  summary <- get_validation_summary(repo,op$operation_id)
  checks <- query_validation_details(repo,op$operation_id,"checks")$records
  statuses <- c("pass","finding","uncertain","not_evaluated","not_applicable")
  for(id in names(summary$geography_counts)) {
    expected <- as.list(stats::setNames(vapply(statuses,function(status)
      sum(vapply(rows,function(row)row$checks[[id]]$outcome==status,logical(1))),integer(1)),statuses))
    expect_equal(summary$geography_counts[[id]][statuses],expected,info=id)
    saved <- Filter(function(check)check$rule_id==id,checks)
    expect_length(saved,1)
    expect_equal(saved[[1]]$counts[statuses],expected,info=id)
    expect_equal(saved[[1]]$population_count,16,info=id)
  }
  expected_findings <- sum(vapply(rows,function(row)
    sum(vapply(row$checks,function(check)check$outcome=="finding",logical(1))),integer(1)))
  expect_equal(query_validation_details(repo,op$operation_id,"findings")$total,expected_findings)
  for(status in statuses)expect_equal(
    query_validation_details(repo,op$operation_id,"geography",status=status)$total,
    sum(vapply(rows,function(row)row$status==status,logical(1))),info=status)
  expect_identical(readBin(owned,"raw",n=file.info(owned)$size),bytes)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("queued and historical geographic runs retain their exact configuration", {
  local_workspace_tasks()
  repo <- new_test_repo()
  f <- geography_execution_fixture(repo,"lat,lon,code,habitat,u\n-999,2,AA,land,100\n")
  ref <- geography_reference_fixture()
  submit <- function(cfg,key)submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester",key,
    families="geography",reference_root=ref$root,reference_manifest=ref$path)
  first <- submit(f$cfg,"geo-before-change")
  request <- prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  declaration <- list(table_id=request$preparation$tables[[1]]$table_id,group_id="sampling",
    columns=c(latitude=0,longitude=1,country_code=2,environment=3,uncertainty=4),
    crs=list(mode="table",value="EPSG:4326",evidence="Source datum"),evidence="Confirmed geographic roles",
    environment_values=list(marine="sea",terrestrial="land"),missing_markers=list(latitude="-999"))
  second_cfg <- save_geographic_declarations(repo,request,list(declaration),"tester",TRUE)
  second <- submit(second_cfg,"geo-after-change")
  execute_validation_run(repo$root,first$operation_id,"before-worker")
  execute_validation_run(repo$root,second$operation_id,"after-worker")
  before <- query_validation_details(repo,first$operation_id,"geography")$records[[1]]
  after <- query_validation_details(repo,second$operation_id,"geography")$records[[1]]
  expect_equal(before$checks[["GEO-04"]]$outcome,"finding")
  expect_equal(after$checks[["GEO-02"]]$outcome,"finding")
  expect_equal(after$checks[["GEO-04"]]$outcome,"not_evaluated")
  expect_equal(before$coordinate$original_values$latitude,after$coordinate$original_values$latitude)
  expect_equal(get_validation_run(repo,first$operation_id)$frozen$config_id,f$cfg$config_id)
  expect_equal(get_validation_run(repo,second$operation_id)$frozen$config_id,second_cfg$config_id)
  expect_false(identical(get_validation_run(repo,first$operation_id)$frozen$config_hash,
    get_validation_run(repo,second$operation_id)$frozen$config_hash))
  saved <- get_validation_result(repo,first$operation_id)
  root <- repo$root
  close_repository(repo)
  reopened <- open_repository(root)
  on.exit(close_repository(reopened),add=TRUE)
  expect_equal(get_validation_result(reopened,first$operation_id),saved)
  expect_equal(query_validation_details(reopened,first$operation_id,"geography")$records[[1]],before)
  expect_equal(query_validation_details(reopened,second$operation_id,"geography")$records[[1]],after)
  expect_equal(nrow(list_configurations(reopened,f$v$version_id)),3)
  expect_true(verify_input(reopened,f$v$version_id)$ok)
})

test_that("coordinate prerequisite limitations reach the saved geographic run status", {
  local_workspace_tasks()
  repo <- new_test_repo()
  f <- full_fixture(repo,write_fixture("lat,lon,u\n2,2,100\n"))
  request <- prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  cfg <- save_geographic_declarations(repo,request,list(list(
    table_id=request$preparation$tables[[1]]$table_id,group_id="sampling",
    columns=c(latitude=0,longitude=1,uncertainty=2),
    crs=list(mode="unknown",value="",evidence="Source datum not supplied"),evidence="Confirmed roles")),"tester",TRUE)
  op <- submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","geo-status",families="geography")
  execute_validation_run(repo$root,op$operation_id,"status-worker")
  result <- get_validation_result(repo,op$operation_id)
  expect_equal(result$families$geography$mappings[[1]]$rows[[1]]$checks[["GEO-04"]]$outcome,"not_evaluated")
  expect_equal(result$families$geography$mappings[[1]]$status,"completed_with_limitations")
  expect_equal(result$families$geography$status,"completed_with_limitations")
  expect_equal(get_validation_run(repo,op$operation_id)$status,"completed_with_limitations")
})

test_that("saved geographic summaries and detail bindings are independent of installed catalogues", {
  local_workspace_tasks()
  repo <- new_test_repo()
  f <- full_fixture(repo,write_fixture("lat,lon\n95,2\n"))
  request <- prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  declarations <- lapply(c("sampling","analysis"),function(group)list(
    table_id=request$preparation$tables[[1]]$table_id,group_id=group,columns=c(latitude=0,longitude=1),
    crs=list(mode="table",value="EPSG:4326",evidence="Source datum"),evidence="Confirmed roles"))
  cfg <- save_geographic_declarations(repo,request,declarations,"tester",TRUE)
  op <- submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","geo-bindings",families="geography")
  original_prepare <- prepare_validation_batches
  # Simulate normalized records saved before bindings were added. Their existing
  # immutable mapping rows contain enough evidence to recover the binding.
  testthat::with_mocked_bindings({
    execute_validation_run(repo$root,op$operation_id,"bindings-worker")
  },prepare_validation_batches=function(result){
    batches <- original_prepare(result)
    for(table in c("validation_checks","validation_findings"))
      batches$tables[[table]]$record_json <- vapply(batches$tables[[table]]$record_json,function(text){
        record <- decode_json(text)
        record[c("table_id","mapping_id","group_id")] <- NULL
        json_text(record)
      },character(1))
    batches
  },.package="ecodata")
  stored <- get_validation_result(repo,op$operation_id)$families$geography$mappings
  expect_equal(stored[[1]]$checks[[1]]$group_id,"sampling")
  expect_equal(stored[[2]]$findings[[1]]$group_id,"analysis")
  for(kind in c("checks","findings")) {
    records <- query_validation_details(repo,op$operation_id,kind)$records
    expect_equal(sort(unique(as.character(unlist(lapply(records,`[[`,"group_id"))))),c("analysis","sampling"))
    expect_true(all(vapply(records,function(record)identical(record$table_id,declarations[[1]]$table_id),logical(1))))
    expect_true(all(vapply(records,function(record)!is.null(record$mapping_id)&&nzchar(record$mapping_id),logical(1))))
  }
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=cfg$config_id,
        validation_result=op$operation_id,validation_detail="findings",validation_page=1,validation_page_size="25",validation_filter="")
      validation$refresh()
      expect_match(output$validation_summary$html,"Mapping and CRS readiness",fixed=TRUE)
      expect_match(output$validation_details,"sampling",fixed=TRUE)
      expect_match(output$validation_details,"analysis",fixed=TRUE)
      session$setInputs(validation_detail="checks")
      expect_match(output$validation_details,"sampling",fixed=TRUE)
      expect_match(output$validation_details,"analysis",fixed=TRUE)
    })
  },coordinate_rules=function(...)stop("Current coordinate catalogue unavailable"),
    geographic_rules=function(...)stop("Current geographic catalogue unavailable"),.package="ecodata")
})

test_that("reopened geographic forms preserve intentionally unassigned optional roles", {
  local_workspace_tasks()
  repo <- new_test_repo()
  f <- full_fixture(repo,write_fixture("lat,lon,countryCode\n2,2,AA\n"))
  request <- prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  cfg <- save_geographic_declarations(repo,request,list(list(
    table_id=request$preparation$tables[[1]]$table_id,group_id="sampling",columns=c(latitude=0,longitude=1),
    crs=list(mode="table",value="EPSG:4326",evidence="Source datum"),evidence="Confirmed roles")),"tester",TRUE)
  immediate <- function(repo,context){result<-prepare_date_information(repo,context$version_id,context$config$config_id,context$workspace_revision)
    list(is_alive=function()FALSE,get_result=function()result,kill=function()NULL)}
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1)
      session$setInputs(validation_families="geography");session$setInputs(date_next=list(token=current_context()$token));date_information$poll();session$flushReact()
      table_id <- request$preparation$tables[[1]]$table_id
      session$setInputs(geo_table=table_id)
      html <- output$geographic_group_fields$html
      field_id <- session$ns(paste0(geography_information$prefix(table_id),"1_country_code"))
      select <- regmatches(html,regexpr(paste0('(?s)<select[^>]*id="',field_id,'"[^>]*>.*?</select>'),html,perl=TRUE))
      expect_length(select,1)
      expect_match(select,'value="" selected',fixed=TRUE)
      expect_false(grepl('value="2" selected',select,fixed=TRUE))
    })
  },start_date_information_worker=immediate,.package="ecodata")
})
