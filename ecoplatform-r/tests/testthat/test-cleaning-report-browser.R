test_that("browser preview is a normal new-tab link to a session-scoped endpoint", {
  filter<-NULL
  session<-list(ns=shiny::NS("clean"),registerDataObj=function(name,data,filterFunc){
    expect_equal(name,"clean-report_browser")
    filter<<-filterFunc
    "session/example/dataobj/report?nonce=test"
  })
  selected<-"first"
  testthat::with_mocked_bindings({
    link<-as.character(cleaning_report_browser_link(session,function()selected))
    expect_match(link,"View report in browser",fixed=TRUE)
    expect_match(link,'target="_blank"',fixed=TRUE)
    expect_match(link,'rel="noopener noreferrer"',fixed=TRUE)
    expect_match(link,"session/example/dataobj/report?nonce=test",fixed=TRUE)
    expect_equal(filter(NULL,NULL)$body,"first")
    selected<-"second"
    expect_equal(filter(NULL,NULL)$body,"second")
  },cleaning_report_browser_response=function(model_fn)list(body=model_fn()))
  ui<-as.character(cleaning_ui("clean"))
  expect_match(ui,"clean-report_browser_link",fixed=TRUE)
  for(format in c("pdf","html","docx"))expect_match(ui,paste0("clean-report_",format),fixed=TRUE)
})

test_that("browser preview serves inline HTML and removes temporary files", {
  generated<-NULL
  testthat::with_mocked_bindings({
    response<-cleaning_report_browser_response(function()list(title="Selected report"))
    expect_equal(response$status,200L)
    expect_equal(response$headers[["Content-Type"]],"text/html; charset=utf-8")
    expect_equal(response$headers[["Content-Disposition"]],"inline")
    expect_equal(response$headers[["Cache-Control"]],"no-store")
    expect_match(rawToChar(response$body),"Selected report",fixed=TRUE)
    expect_false(file.exists(generated))
  },write_cleaning_report=function(model,destination,format){
    expect_equal(format,"html")
    generated<<-destination
    writeLines(paste0("<!doctype html><html><body>",model$title,"</body></html>"),destination)
  })
  testthat::with_mocked_bindings({
    response<-cleaning_report_browser_response(function()list())
    expect_equal(response$status,500L)
    expect_equal(response$headers[["Content-Type"]],"text/plain; charset=utf-8")
    expect_match(rawToChar(response$body),"Unable to show report: Converter unavailable",fixed=TRUE)
    expect_false(file.exists(generated))
  },write_cleaning_report=function(model,destination,format){
    generated<<-destination;writeLines("incomplete",destination);stop("Converter unavailable")
  })
})
