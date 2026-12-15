-- Append-only RF16/RF19 handoff receipts. No scientific values are changed.
CREATE TABLE harmonisation_selections (
 selection_id TEXT PRIMARY KEY NOT NULL,
 request_id TEXT NOT NULL UNIQUE,
 request_hash TEXT NOT NULL,
 actor_id TEXT NOT NULL,
 created_at TEXT NOT NULL,
 payload_json TEXT NOT NULL CHECK(json_valid(payload_json)),
 payload_hash TEXT NOT NULL
)
-- statement
CREATE TABLE harmonisation_selection_inputs (
 selection_id TEXT NOT NULL REFERENCES harmonisation_selections(selection_id),
 dataset_id TEXT NOT NULL REFERENCES datasets(dataset_id),
 version_id TEXT NOT NULL REFERENCES dataset_versions(version_id),
 config_id TEXT NOT NULL,
 validation_id TEXT NOT NULL REFERENCES validation_results(operation_id),
 PRIMARY KEY(selection_id, dataset_id),
 FOREIGN KEY(config_id, version_id) REFERENCES configuration_revisions(config_id, version_id)
)
-- statement
CREATE INDEX harmonisation_selections_actor_idx ON harmonisation_selections(actor_id, created_at)
