test_that("workspace errors identify the attempted button", {
  repo <- new_test_repo()
  shiny::testServer(workspace_server, args = list(repo = repo), {
    session$setInputs(register = 1)
    expect_match(state$notice, "Select at least one file")
    expect_identical(state$notice_target, "register")
    expect_match(output$notice$html, paste0('data-feedback-for="', session$ns("register"), '"'), fixed = TRUE)
  })
})

test_that("detection and saving retain their feedback origin after form replacement", {
  local_workspace_tasks()
  repo <- new_test_repo()
  shiny::testServer(workspace_server, args = list(repo = repo), {
    path <- write_fixture("id,value\n001,2\n")
    session$setInputs(upload = data.frame(name = "feedback.csv", size = file.info(path)$size,
      type = "text/csv", datapath = path), register = 1)
    expect_identical(state$notice_target, "register")
    vid <- list_inputs(repo)$version_id[[1]]
    rid <- get_input(repo, vid)$resources$resource_id[[1]]
    cid <- tail(list_configurations(repo, vid)$config_id, 1)
    session$setInputs(resource = rid, config = cid)
    session$setInputs(form_context = current_context()$token, detect = 1)
    expect_identical(state$notice_target, "detect")
    expect_match(state$notice, "Detection proposals updated")
    session$setInputs(form_context = parser_form_token(current_context()), save = 1)
    expect_identical(state$notice_target, "save")
    expect_match(state$notice, "saved")
  })
})

test_that("background errors keep their origin after another action reports feedback", {
  repo <- new_test_repo()
  pending <- new.env(parent = emptyenv())
  pending$ready <- FALSE
  testthat::local_mocked_bindings(start_workspace_task = function(...) list(
    is_alive = function() !pending$ready, ready = function() pending$ready,
    kill = function() NULL, get_result = function() stop("background registration failed")), .package = "ecodata")
  shiny::testServer(workspace_server, args = list(repo = repo), {
    path <- write_fixture()
    session$setInputs(upload = data.frame(name = "feedback.csv", size = file.info(path)$size,
      type = "text/csv", datapath = path), register = 1)
    attempt(function() stop("another action failed"), target = "detect")
    expect_identical(state$notice_target, "detect")
    pending$ready <- TRUE
    jobs$poll()
    expect_match(state$notice, "background registration failed")
    expect_identical(state$notice_target, "register")
  })
})
