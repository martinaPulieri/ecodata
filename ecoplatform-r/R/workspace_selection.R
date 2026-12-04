# File selection spans all active registered versions. Resource IDs remain the
# values; duplicate original names are qualified so distinct copies stay visible.
workspace_file_inventory <- function(repo, state = "active") {
  versions <- list_workspace_inputs(repo, state)
  rows <- data.frame(resource_id = character(), version_id = character(), label = character())
  for (version in rev(versions$version_id)) {
    resources <- get_input(repo, version)$resources
    rows <- rbind(rows, data.frame(resource_id = resources$resource_id,
      version_id = version, label = resources$original_name))
  }
  duplicate <- duplicated(rows$label) | duplicated(rows$label, fromLast = TRUE)
  rows$label[duplicate] <- paste0(rows$label[duplicate], " - ", rows$resource_id[duplicate])
  rows
}

# Resolve ownership on the server rather than accepting a separate version choice.
# Removed resources still resolve for history/read-only guards and removal Undo.
workspace_resource_version <- function(repo, resource_id) {
  if (is.null(resource_id) || length(resource_id) != 1L || !nzchar(resource_id)) return(NULL)
  rows <- DBI::dbGetQuery(repo$con, "SELECT version_id FROM resources WHERE resource_id = ?",
    params = list(resource_id))
  if (nrow(rows) == 1L) rows$version_id[[1]] else NULL
}

# The local UI has no operator form. Internal callers may still supply a label;
# this label records local provenance and is not an authenticated user identity.
workspace_actor <- function(input) {
  actor <- input$actor
  if (is.null(actor) || !is.character(actor) || length(actor) != 1L || is.na(actor) || !nzchar(trimws(actor))) "local-reviewer" else actor
}
