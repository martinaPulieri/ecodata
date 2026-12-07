# UI submission must always name its families, even when saved declarations exist.
# Validate before configuration writes so an incomplete Run is side-effect free.
validation_selected_families <- function(families) {
  if (!length(families)) stop("Select at least one check to run")
  if (!is.character(families) || anyNA(families) || anyDuplicated(families) ||
      any(!families %in% c("linkage", "dates", "geography", "structure", "duplicate_check", "duplicates", "scientific_duplicates"))) stop("Unsupported check selection")
  unique(unlist(lapply(families,function(f)if(f=="duplicate_check")c("duplicates","scientific_duplicates") else f),use.names=FALSE))
}

# Track the exact run across the guided form's own saved-configuration transition.
# File/version binding prevents an old worker from navigating a different dataset.
watch_validation_run <- function(state, context, operation_id) {
  state$validation_watch <- list(operation_id = operation_id,
    version_id = context$version_id, resource_id = context$resource_id)
  state$validation_preferred <- operation_id
}
