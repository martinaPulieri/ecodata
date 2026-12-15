layout_document <- function(id = "workspace") {
  xml2::read_html(as.character(workspace_ui(id)))
}

test_that("application pages contain the existing Validation workspace", {
  doc <- layout_document()
  pages <- xml2::xml_find_all(doc, "//*[@id='workspace-page']/li/a")
  expect_equal(trimws(xml2::xml_text(pages)),
    c("Validation", "Harmonisation", "Integration", "Report"))
  expect_equal(xml2::xml_attr(pages, "data-value"),
    c("validation", "harmonisation", "integration", "report"))
  validation <- xml2::xml_find_first(doc, "//*[@data-value='validation' and contains(@class,'tab-pane')]")
  expect_length(xml2::xml_find_all(validation, ".//*[@id='workspace-view']"), 1L)
  tabs <- xml2::xml_find_all(validation, ".//*[@id='workspace-view']/li/a")
  expect_equal(xml2::xml_text(tabs), c("Configuration", "Validation", "Results", "Cleaning", "Dataset selection", "History"))
  expect_equal(xml2::xml_attr(tabs, "data-value"), c("config", "clarifications", "results", "cleaning", "selection", "history"))
  for (page in c("integration", "report")) {
    panel <- xml2::xml_find_first(doc, sprintf("//*[@data-value='%s' and contains(@class,'tab-pane')]", page))
    expect_match(xml2::xml_text(panel), "Not yet implemented")
    expect_length(xml2::xml_find_all(panel, ".//input | .//select"), 0L)
  }
  expect_false(grepl("INPUT AND TRACEABILITY|Your workspace|Register files, configure how they are read", xml2::xml_text(doc)))
})

test_that("data registration and selection live only at the top of Configuration", {
  doc <- layout_document("custom")
  config <- xml2::xml_find_first(doc, "//*[@data-value='config' and contains(@class,'tab-pane')]")
  cards <- xml2::xml_find_first(config, "./div[contains(@class,'configuration-data')]")
  expect_false(inherits(cards, "xml_missing"))
  expect_equal(xml2::xml_text(xml2::xml_find_all(cards, ".//h3")), c("Add data", "Registered data"))
  for (id in c("upload_control", "register", "resource", "workspace_actions")) {
    expect_length(xml2::xml_find_all(cards, sprintf(".//*[@id='custom-%s']", id)), 1L)
  }
  expect_match(xml2::xml_attr(xml2::xml_find_first(config, "./*[1]"), "class"), "configuration-data")
  ids <- xml2::xml_attr(xml2::xml_find_all(doc, "//*[@id]"), "id")
  expect_equal(anyDuplicated(ids), 0L)
  expect_length(xml2::xml_find_all(doc, "//*[contains(@class,'workspace-sidebar')]"), 0L)
})
