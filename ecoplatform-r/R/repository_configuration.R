#' Append a complete configuration snapshot
#'
#' Snapshots bind exact resource IDs, explicit parser settings, supplied metadata
#' and a schema declaration to one immutable input version. No values are inferred.
#' Every edit must supply a full snapshot, not a partial patch. NULL expected
#' revision means "create the first revision only"; subsequent edits require the
#' displayed revision number. Changes are serialised using BEGIN IMMEDIATE.
#' @param repo Open repository handle.
#' @param version_id Source version ID.
#' @param parsers Named list of full parser settings, one per resource. NULL uses
#'   recorded defaults: UTF-8, comma (tab for TSV), decimal point, double quotes.
#'   For ZIP resources the immutable archive descriptor supplies member settings;
#'   per-resource parser overrides are not supported.
#' @param metadata JSON-compatible list of supplied interpretation metadata.
#' @param schema List with profile_id, confirmed (logical) and evidence (string).
#' @param expected_revision NULL for first revision or exact current number.
#' @param actor_id Explicit identity recording the revision.
#' @param parser_detection Optional named per-resource detection evidence. Each
#'   entry must match that resource's immutable byte hash. Manual edits may
#'   preserve this evidence without claiming their overrides were detected.
#'   Omitted entries inherit prior evidence atomically, so unrelated edits cannot
#'   silently remove an unresolved confirmation requirement.
#' @param expected_workspace_revision Optional displayed lifecycle revision.
#'   NULL captures current membership at entry; writes recheck it atomically.
#' @param validation_spec Optional new_validation_spec() snapshot. NULL preserves
#'   the latest revision's specification (or its absence). Supply an explicit
#'   empty specification to clear mappings. Declared table schemas are checked
#'   structurally here; actual source/header prerequisites belong to validation.
#' @param clarifications Approved clarification receipts; NULL inherits existing receipts. An explicit empty list clears them in the new revision only.
#' @param archive_settings Optional named resource/member settings for ZIPs without a descriptor; NULL inherits existing settings. Each setting has parser and header. Approval evidence is recorded separately.
#' @return Snapshot including config_id, revision, hash and complete payload.
#' @export
save_configuration <- function(repo, version_id, parsers = NULL, metadata = list(),
  schema = list(profile_id = "generic_tabular", confirmed = FALSE, evidence = ""),
  expected_revision = NULL, actor_id, parser_detection = NULL, expected_workspace_revision = NULL,
  validation_spec = NULL, clarifications = NULL, archive_settings = NULL) {
  scalar_text(actor_id, "actor_id")
  membership <- assert_workspace_active(repo, version_id, expected_workspace_revision)
  resources <- get_input(repo, version_id)$resources
  defaults <- stats::setNames(lapply(resources$original_name, default_parser), resources$resource_id)
  if (is.null(parsers)) parsers <- defaults
  if (!is.list(parsers) || !setequal(names(parsers), resources$resource_id) || anyDuplicated(names(parsers))) stop("Parsers must bind each resource exactly once")
  parsers <- lapply(parsers, validate_parser)
  for (i in which(tolower(tools::file_ext(resources$original_name)) == "zip")) {
    rid <- resources$resource_id[i]
    if (json_text(parsers[[rid]]) != json_text(defaults[[rid]])) stop("ZIP member parser settings come from the immutable descriptor")
  }
  if (!is.list(metadata)) stop("metadata must be a list")
  if (!is.null(parser_detection) && !is.list(parser_detection)) stop("parser_detection must be a list")
  if (length(parser_detection)) {
    if (is.null(names(parser_detection)) || anyDuplicated(names(parser_detection)) || any(!names(parser_detection) %in% resources$resource_id)) stop("Detection evidence must bind known resources")
    for (rid in names(parser_detection)) {
      expected_hash <- resources$sha256[resources$resource_id == rid]
      actual_hash <- parser_detection[[rid]]$resource_sha256
      if (!is.character(actual_hash) || length(actual_hash) != 1L || is.na(actual_hash) || actual_hash != expected_hash) stop("Detection evidence does not match resource bytes")
    }
  }
  if (!is.list(schema) || !setequal(names(schema), c("profile_id", "confirmed", "evidence")) || anyDuplicated(names(schema))) stop("Invalid schema declaration")
  scalar_text(schema$profile_id, "profile_id")
  scalar_text(schema$evidence, "evidence", empty = TRUE)
  if (!is.logical(schema$confirmed) || length(schema$confirmed) != 1L || is.na(schema$confirmed)) stop("confirmed must be TRUE or FALSE")
  if (!schema$profile_id %in% names(profile_catalogue()$profiles)) stop("Profile is not supported")
  if (schema$confirmed) scalar_text(schema$evidence, "confirmation evidence")
  if (!is.null(expected_revision)) expected_revision <- integer_bound(expected_revision, "expected_revision", .Machine$integer.max)
  payload <- list(parsers = parsers, metadata = metadata, schema = schema, parser_detection = parser_detection,
    profile_catalogue_version = profile_catalogue()$catalogue_version,
    parser_engine_version = "lexical-preview-1.0")
  if (!is.null(validation_spec)) validate_validation_spec(validation_spec, version_id, resources$resource_id)
  if (!is.null(clarifications)) validate_clarification_receipts(clarifications,version_id,resources$resource_id)
  id <- new_id(repo, "config")
  with_write(repo$con, function() {
    assert_workspace_active(repo, version_id, membership)
    old <- DBI::dbGetQuery(repo$con, "SELECT config_id, revision, payload_json, context_hash FROM configuration_revisions WHERE version_id = ? ORDER BY revision DESC LIMIT 1", params = list(version_id))
    actual <- if (nrow(old)) old$revision else 0L
    expected <- if (is.null(expected_revision)) 0L else expected_revision
    if (actual != expected) stop("stale configuration revision; reload before saving", call. = FALSE)
    # Resolve inheritance under the same reservation as the revision check.
    # Legacy payloads stay legacy: reading never invents validation metadata.
    if (nrow(old) && hash_text(old$payload_json) != old$context_hash) stop("Configuration integrity mismatch before inheritance")
    inherited <- if (nrow(old)) decode_json(old$payload_json)$validation_spec else NULL
    payload$validation_spec <- if (is.null(validation_spec)) inherited else validation_spec
    prior_clarifications <- if(nrow(old)) decode_json(old$payload_json)$clarifications else NULL
    receipts <- if(is.null(clarifications)) prior_clarifications else clarifications
    if(!is.null(receipts))payload$clarifications <- receipts
    # Omitting evidence during an unrelated edit cannot waive pending review.
    previous_detection <- if(nrow(old)) decode_json(old$payload_json)$parser_detection else list()
    detection <- if(is.null(parser_detection)) previous_detection else parser_detection
    if(is.null(detection))detection<-list()
    for(rid in setdiff(names(previous_detection),names(detection)))detection[[rid]]<-previous_detection[[rid]]
    payload$parser_detection <- detection
    previous_settings <- if(nrow(old))decode_json(old$payload_json)$archive_settings else NULL
    if(!is.null(archive_settings))validate_archive_settings(archive_settings,resources,previous_settings)
    settings <- if(is.null(archive_settings))previous_settings else archive_settings
    if(!is.null(settings))payload$archive_settings <- settings
    if(nrow(old))payload <- inherit_geographic_confirmation(payload,decode_json(old$payload_json))
    if(nrow(old))payload <- inherit_scientific_duplicate_confirmation(payload,decode_json(old$payload_json))
    if(nrow(old))payload <- inherit_unit_information(payload,decode_json(old$payload_json))
    if(nrow(old))payload <- inherit_category_information(payload,decode_json(old$payload_json))
    if(nrow(old))payload <- inherit_taxonomy_information(payload,decode_json(old$payload_json))
    text <- json_text(payload)
    DBI::dbExecute(repo$con, "INSERT INTO configuration_revisions VALUES (?, ?, ?, ?, ?, ?, ?, ?)", params = list(id, version_id, actual + 1L,
      if (nrow(old)) old$config_id else NA_character_, text, hash_text(text), actor_id, utc_now()))
  })
  get_configuration(repo, id)
}

#' Retrieve a frozen configuration snapshot
#' @param repo Open repository handle.
#' @param config_id Exact configuration revision ID.
#' @return Named list with identifiers, provenance and decoded snapshot fields.
#' @export
get_configuration <- function(repo, config_id) {
  row <- one_row(repo, "configuration_revisions", "config_id", config_id)
  if (hash_text(row$payload_json) != row$context_hash) stop("Configuration integrity mismatch")
  c(as.list(row[, setdiff(names(row), "payload_json"), drop = FALSE]), decode_json(row$payload_json))
}

#' List a source version's configuration revisions
#' @param repo Open repository handle.
#' @param version_id Source version ID.
#' @return Data frame ordered by revision, retaining parent/actor/time references.
#' @export
list_configurations <- function(repo, version_id) {
  one_row(repo, "dataset_versions", "version_id", version_id)
  DBI::dbGetQuery(repo$con, "SELECT config_id, version_id, revision, parent_config_id, context_hash, actor_id, created_at FROM configuration_revisions WHERE version_id = ? ORDER BY revision", params = list(version_id))
}
