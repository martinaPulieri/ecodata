test_that("navigator retains selected families and all saved result views", {
  local_workspace_tasks()
  run <- list(request=list(families=list("dates","structure","duplicates","scientific_duplicates")))
  choices <- results_navigation_choices(run)
  expect_true(all(c("date_checks","structure","duplicate_check","duplicates","scientific_duplicates","findings") %in% unname(choices)))
  expect_false(any(c("dates","calendar") %in% unname(choices)))
  expect_false("geography" %in% unname(choices))
  expect_equal(sum(unname(choices)=="duplicate_check"),1L)
  expect_identical(choices[1],c("All findings"="findings"))
  expect_false("all_issues" %in% unname(choices))
  expect_equal(sum(unname(choices)=="findings"),1L)
  expect_false("checks" %in% unname(choices))
})

test_that("check status distinguishes execution and assessment from findings", {
  local_workspace_tasks()
  expect_equal(results_check_status(list(status="completed"), 0L),"Completed · no saved findings")
  expect_equal(results_check_status(list(status="failed"), 0L),"Failed")
  expect_equal(results_check_status(list(status="running"), 0L),"Running")
  expect_equal(results_check_status(list(status="cancelled"), 0L),"Cancelled")
  expect_equal(results_check_status(list(status="completed"), 3L),"3 saved findings")
  partial<-list(status="completed",mappings=list(list(status="not_evaluated",unclassified_rows=10)))
  expect_equal(results_check_status(partial,0L),"Incomplete assessment")
})

test_that("combined duplicate navigation stays queued until every family starts", {
  local_workspace_tasks()
  s<-list(run=list(request=list(families=list("duplicates","scientific_duplicates")),
    progress=data.frame(family=c("scientific_duplicates","duplicates"),status=c("queued","completed"))),mappings=list())
  counts<-data.frame(family=character(),count=integer())
  model<-results_navigation_model(s,counts)
  combined<-Filter(function(x)x$kind=="duplicate_check",model)[[1]]
  expect_equal(combined$status,"Queued")
})

test_that("record cards preserve all table fields and escape source markup", {
  local_workspace_tasks()
  row<-data.frame(Table="observations.csv",Row=42L,Rule="R-01",Severity="error",
    Original='<script>alert("source")</script>',Explanation="Invalid value",
    `Spatial evidence`="reference boundary",check.names=FALSE)
  html<-as.character(results_record_cards(row))
  expect_match(html,"observations.csv")
  expect_match(html,"42")
  expect_match(html,"R-01")
  expect_match(html,"Invalid value")
  expect_match(html,"Spatial evidence")
  expect_match(html,"reference boundary")
  expect_match(html,"&lt;script&gt;")
  expect_false(grepl("<script>",html,fixed=TRUE))
  expect_match(as.character(results_record_cards(data.frame(Information="No saved records"))),"No saved records")
})

test_that("mixed saved results remain reachable through the new Shiny layout", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,full_archive())
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","navigator-mixed",0L,families=c("linkage","dates","structure"))
  execute_validation_run(repo$root,op$operation_id,"navigator-worker")
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(actor="tester",resource=f$v$resource_ids[1],config=f$cfg$config_id,
      validation_result=op$operation_id,validation_detail="date_checks",validation_page=1,validation_page_size="1",validation_filter="")
    expect_match(output$results_navigator$html,"Dates format and validity")
    expect_match(output$results_navigator$html,"All findings")
    expect_match(output$results_records$html,"2020-03-15")
    session$setInputs(validation_page=2)
    expect_match(output$results_records$html,"03/04/2020")
    session$setInputs(validation_detail="findings",validation_page=1)
    expect_match(output$results_selected_heading$html,"All findings")
    expect_false(grepl("Check coverage",output$results_navigator$html,fixed=TRUE))
    expect_match(output$validation_context,"Source version")
    expect_match(output$validation_summary$html,"Coverage by table")
  })
})
