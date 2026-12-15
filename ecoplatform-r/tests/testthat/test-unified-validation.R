test_that("guided Run requires explicit check families before any writes", {
  local_workspace_tasks()
  repo <- new_test_repo(); f <- full_fixture(repo, write_fixture("date\n2020-02-29\n"))
  request <- prepare_date_information(repo, f$v$version_id, f$cfg$config_id)
  shiny::testServer(workspace_server, args = list(repo = repo), {
    session$setInputs(resource = f$v$resource_ids[1], config = f$cfg$config_id)
    session$setInputs(form_context = current_context()$token)
    date_information$local$request <- request; date_information$local$status <- "ready"
    session$flushReact()
    click <- list(token = current_context()$token, request_id = date_information$local$request_id)
    session$setInputs(date_run = click)
    expect_match(state$notice, "[Ss]elect.*check")
    expect_equal(nrow(list_configurations(repo, f$v$version_id)), 1L)
    expect_equal(nrow(list_operations(repo)), 0L)
    session$setInputs(validation_families = "unknown", date_run = click)
    expect_match(state$notice, "Unsupported check")
    expect_equal(nrow(list_configurations(repo, f$v$version_id)), 1L)
    expect_equal(nrow(list_operations(repo)), 0L)
  })
})

test_that("linkage-only ignores unselected drafts and completion opens its results once", {
  local_workspace_tasks()
  repo <- new_test_repo(); f <- full_fixture(repo, write_fixture("date\n2020-02-29\n"))
  request <- prepare_date_information(repo, f$v$version_id, f$cfg$config_id)
  f$cfg <- save_date_declarations(repo, request, list(list(table_id = request$preparation$tables[[1]]$table_id,
    columns = c(value = 0), pattern_id = "ymd-dash")), "tester")
  request <- prepare_date_information(repo, f$v$version_id, f$cfg$config_id)
  navigation <- character()
  testthat::with_mocked_bindings({
    testthat::with_mocked_bindings({
      shiny::testServer(workspace_server, args = list(repo = repo), {
        session$setInputs(resource = f$v$resource_ids[1], config = f$cfg$config_id)
        session$setInputs(form_context = current_context()$token)
        date_information$local$request <- request; date_information$local$status <- "ready"
        session$flushReact()
        state$geography_collect <- function(...) stop("Unselected geography must not be collected")
        session$setInputs(info_structure_1 = "single", validation_families = "linkage",
          date_run = list(token = current_context()$token, request_id = date_information$local$request_id))
        id <- date_information$local$operation
        expect_false(is.null(id))
        if (is.null(id)) stop(state$notice)
        expect_equal(unlist(get_validation_run(repo, id)$request$families), "linkage")
        expect_equal(nrow(list_configurations(repo, f$v$version_id)), 2L)
        expect_identical(get_validation_run(repo, id)$frozen$configuration$validation_spec, f$cfg$validation_spec)
        validation$refresh()
        expect_match(output$validation_panel$html, "progressbar")
        expect_false("results" %in% navigation)
        execute_validation_run(repo$root, id, "unified-test")
        validation$refresh(); validation$refresh()
        expect_equal(sum(navigation == "results"), 1L)
        expect_equal(state$validation_preferred, id)
        expect_true(get_validation_run(repo, id)$status %in% c("completed", "completed_with_limitations"))
      })
    }, updateTabsetPanel = function(session, inputId, selected = NULL, ...) {
      navigation <<- c(navigation, selected)
    }, .package = "shiny")
  }, start_validation_worker = function(...) NULL, .package = "ecodata")
})

test_that("completion of a different file cannot steal navigation", {
  local_workspace_tasks()
  repo <- new_test_repo(); a <- full_fixture(repo, write_fixture()); b <- full_fixture(repo, write_fixture())
  op <- submit_validation_run(repo, a$v$version_id, a$cfg$config_id, "tester", "unified-other", 0L, families = "linkage")
  navigation <- character()
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server, args = list(repo = repo), {
      session$setInputs(resource = a$v$resource_ids[1], config = a$cfg$config_id)
      watch_validation_run(state, current_context(), op$operation_id)
      session$setInputs(resource = b$v$resource_ids[1], config = b$cfg$config_id)
      execute_validation_run(repo$root, op$operation_id, "unified-other-worker")
      validation$refresh()
      expect_null(state$validation_watch)
      expect_false("results" %in% navigation)
      expect_equal(current_context()$version_id, b$v$version_id)
    })
  }, updateTabsetPanel = function(session, inputId, selected = NULL, ...) {
    navigation <<- c(navigation, selected)
  }, .package = "shiny")
})

test_that("a file round trip expires navigation before the browser echoes a configuration", {
  local_workspace_tasks()
  repo <- new_test_repo(); a <- full_fixture(repo, write_fixture()); b <- full_fixture(repo, write_fixture())
  op <- submit_validation_run(repo, a$v$version_id, a$cfg$config_id, "tester", "unified-roundtrip", 0L, families = "linkage")
  navigation <- character()
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server, args = list(repo = repo), {
      session$setInputs(resource = a$v$resource_ids[1], config = a$cfg$config_id)
      watch_validation_run(state, current_context(), op$operation_id)
      session$setInputs(resource = b$v$resource_ids[1])
      expect_null(state$validation_watch)
      session$setInputs(resource = a$v$resource_ids[1])
      execute_validation_run(repo$root, op$operation_id, "roundtrip-worker")
      validation$refresh()
      expect_false("results" %in% navigation)
    })
  }, updateTabsetPanel = function(session, inputId, selected = NULL, ...) {
    navigation <<- c(navigation, selected)
  }, .package = "shiny")
})

test_that("date-only survives its configuration save and never collects geography", {
  local_workspace_tasks()
  repo <- new_test_repo(); f <- full_fixture(repo, write_fixture("date\n2020-02-30\n"))
  request <- prepare_date_information(repo, f$v$version_id, f$cfg$config_id)
  navigation <- character()
  testthat::with_mocked_bindings({
    testthat::with_mocked_bindings({
      shiny::testServer(workspace_server, args = list(repo = repo), {
        session$setInputs(resource = f$v$resource_ids[1], config = f$cfg$config_id)
        session$setInputs(form_context = current_context()$token)
        date_information$local$request <- request; date_information$local$status <- "ready"
        session$flushReact()
        state$geography_collect <- function(...) stop("Unselected geography must not be collected")
        session$setInputs(info_structure_1 = "single", info_fields_1 = "0", validation_families = "dates")
        do.call(session$setInputs, stats::setNames(list("ymd-dash"), date_information$format_id(1, 0)))
        session$setInputs(date_run = list(token = current_context()$token, request_id = date_information$local$request_id))
        id <- date_information$local$operation
        expect_false(is.null(id)); if (is.null(id)) stop(state$notice)
        run <- get_validation_run(repo, id)
        expect_equal(unlist(run$request$families), "dates")
        session$setInputs(config = run$frozen$config_id)
        expect_false("results" %in% navigation)
        execute_validation_run(repo$root, id, "unified-dates")
        validation$refresh()
        expect_equal(sum(navigation == "results"), 1L)
        expect_equal(get_validation_summary(repo, id)$calendar_counts$impossible_date, 1L)
      })
    }, updateTabsetPanel = function(session, inputId, selected = NULL, ...) {
      navigation <<- c(navigation, selected)
    }, .package = "shiny")
  }, start_validation_worker = function(...) NULL, .package = "ecodata")
})

test_that("cancellation and historical runs do not automatically open Results", {
  local_workspace_tasks()
  repo <- new_test_repo(); f <- full_fixture(repo, write_fixture())
  op <- submit_validation_run(repo, f$v$version_id, f$cfg$config_id, "tester", "unified-cancel", 0L, families = "linkage")
  navigation <- character()
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server, args = list(repo = repo), {
      session$setInputs(resource = f$v$resource_ids[1], config = f$cfg$config_id)
      state$validation_watch <- list(operation_id = op$operation_id, version_id = f$v$version_id, resource_id = f$v$resource_ids[1])
      cancel_validation_run(repo, op$operation_id, "tester")
      validation$refresh()
      expect_false("results" %in% navigation)
      expect_null(state$validation_watch)
      validation$refresh()
      expect_false("results" %in% navigation)
    })
  }, updateTabsetPanel = function(session, inputId, selected = NULL, ...) {
    navigation <<- c(navigation, selected)
  }, .package = "shiny")
})
