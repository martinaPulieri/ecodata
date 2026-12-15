test_that("registration works without the removed title and operator fields", {
  local_workspace_tasks()
  repo <- new_test_repo()
  path <- write_fixture()
  upload <- data.frame(name = "observations.csv", size = file.info(path)$size,
    type = "text/csv", datapath = path)
  shiny::testServer(workspace_server, args = list(repo = repo), {
    session$setInputs(upload = upload, register = 1)
    rows <- list_workspace_inputs(repo)
    expect_equal(nrow(rows), 1L)
    if (nrow(rows)) {
      manifest <- get_input(repo, rows$version_id)
      expect_equal(manifest$metadata$title, "observations.csv")
      expect_equal(manifest$metadata$registered_by, "local-reviewer")
      expect_equal(list_configurations(repo, rows$version_id)$actor_id, "local-reviewer")
    }
  })
})

test_that("File resolves its version and cannot save an old configuration to another file", {
  local_workspace_tasks()
  repo <- new_test_repo()
  a <- register_fixture(repo)
  b <- register_fixture(repo)
  ca <- make_config(repo, a$version_id)
  cb <- make_config(repo, b$version_id)
  shiny::testServer(workspace_server, args = list(repo = repo), {
    session$setInputs(resource = a$resource_ids[1], config = ca$config_id)
    expect_equal(current_context()$version_id, a$version_id)
    token <- current_context()$token
    session$setInputs(resource = b$resource_ids[1], form_context = token, save = 1)
    expect_equal(nrow(list_configurations(repo, a$version_id)), 1L)
    expect_equal(nrow(list_configurations(repo, b$version_id)), 1L)
    session$setInputs(config = cb$config_id)
    expect_equal(current_context()$version_id, b$version_id)
    session$setInputs(form_context = current_context()$token, delimiter = ",",
      encoding = "UTF-8", decimal_mark = ".", quote = '"', save = 2)
    expect_equal(nrow(list_configurations(repo, b$version_id)), 2L)
    expect_equal(tail(list_configurations(repo, b$version_id)$actor_id, 1), "local-reviewer")
  })
})

test_that("the file menu distinguishes duplicate names and excludes removed versions", {
  local_workspace_tasks()
  repo <- new_test_repo()
  a <- register_input(write_fixture(), list(), repo, original_names = "same.csv")
  b <- register_input(write_fixture(), list(), repo, original_names = "same.csv")
  rows <- workspace_file_inventory(repo)
  expect_setequal(rows$resource_id, c(a$resource_ids, b$resource_ids))
  expect_equal(length(unique(rows$label)), 2L)
  set_workspace_state(repo, a$version_id, "removed", 0L, "controls-remove", "tester")
  expect_equal(workspace_file_inventory(repo)$resource_id, b$resource_ids)
})

test_that("file-only removal preserves multi-file originals and Undo restores them", {
  local_workspace_tasks()
  repo <- new_test_repo()
  v <- register_input(c(write_fixture(), write_fixture()), list(title = "Pair"), repo,
    original_names = c("one.csv", "two.csv"))
  shiny::testServer(workspace_server, args = list(repo = repo), {
    session$setInputs(resource = v$resource_ids[2], remove = 1)
    expect_equal(state$pending_removal$version_id, v$version_id)
    session$setInputs(confirm_remove = state$pending_removal$request_id)
    expect_equal(get_workspace_state(repo, v$version_id)$state, "removed")
    expect_equal(nrow(workspace_file_inventory(repo)), 0L)
    expect_true(verify_input(repo, v$version_id)$ok)
    session$setInputs(undo_remove = list(version_id = v$version_id, revision = 1L))
    expect_equal(nrow(workspace_file_inventory(repo)), 2L)
    expect_equal(get_workspace_state(repo, v$version_id)$state, "active")
  })
})
