test_that("Configuration has no visible saved revision selector", {
  local_workspace_tasks()
  doc <- xml2::read_html(as.character(workspace_ui()))
  control <- xml2::xml_find_first(doc, "//*[@id='workspace-config']")
  expect_length(xml2::xml_find_all(control, "ancestor::*[@hidden or contains(@style,'display:none')]"), 1L)
  expect_false(grepl("Saved revision", xml2::xml_text(doc), fixed = TRUE))
  config <- xml2::xml_find_first(doc, "//*[@data-value='config' and contains(@class,'tab-pane')]")
  expect_length(xml2::xml_find_all(config, ".//*[@id='workspace-resource_summary']"), 1L)
  expect_false(grepl("Data as read", xml2::xml_text(config), fixed = TRUE))
})

test_that("reading heading names the file and successful preview has no summary chrome", {
  local_workspace_tasks()
  repo <- new_test_repo()
  v <- register_input(write_fixture(), list(), repo, original_names = "<survey>.csv")
  cfg <- make_config(repo, v$version_id)
  shiny::testServer(workspace_server, args = list(repo = repo), {
    session$setInputs(resource = v$resource_ids[1], config = cfg$config_id)
    heading <- output$resource_summary$html
    expect_match(heading, "Reading configuration for &lt;survey&gt;.csv", fixed = TRUE)
    expect_false(grepl("Acquisition:|Original values preserved|Identifiers|SHA-256", heading))
    expect_null(output$preview_summary)
    session$setInputs(form_context = current_context()$token, inspect = 1)
    expect_false(is.null(state$inspection))
    expect_null(output$preview_summary)
    expect_match(output$table_selector$html, "Table", fixed = TRUE)
    expect_match(output$preview_table, "001", fixed = TRUE)
  })
})
