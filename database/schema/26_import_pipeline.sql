-- ============================================================================
-- 26_import_pipeline.sql — P1 Batch ingestion provenance & error tracking
-- ============================================================================

CREATE TABLE IF NOT EXISTS import_batches (
    batch_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    batch_name    TEXT NOT NULL,
    source_code   TEXT,
    imported_by   TEXT NOT NULL,
    total_files   INTEGER NOT NULL DEFAULT 0 CHECK (total_files >= 0),
    total_rows    INTEGER NOT NULL DEFAULT 0 CHECK (total_rows >= 0),
    accepted_rows INTEGER NOT NULL DEFAULT 0 CHECK (accepted_rows >= 0),
    rejected_rows INTEGER NOT NULL DEFAULT 0 CHECK (rejected_rows >= 0),
    status        TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'validating', 'importing', 'completed', 'failed', 'rolled_back')),
    started_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    finished_at   DATETIME,
    FOREIGN KEY(source_code) REFERENCES data_sources(source_code) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(imported_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CHECK (accepted_rows + rejected_rows <= total_rows),
    CHECK (finished_at IS NULL OR finished_at >= started_at)
);

CREATE INDEX IF NOT EXISTS idx_import_batch_status ON import_batches(status);
CREATE INDEX IF NOT EXISTS idx_import_batch_source ON import_batches(source_code);
CREATE INDEX IF NOT EXISTS idx_import_batch_by     ON import_batches(imported_by);

CREATE TABLE IF NOT EXISTS import_files (
    file_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    batch_id    INTEGER NOT NULL,
    file_name   TEXT NOT NULL,
    file_format TEXT NOT NULL CHECK (file_format IN ('csv', 'json', 'sqlite', 'vcf', 'xlsx', 'pdf', 'parquet', 'xml')),
    sha256_hash TEXT NOT NULL,
    size_bytes  INTEGER CHECK (size_bytes IS NULL OR size_bytes >= 0),
    row_count   INTEGER DEFAULT 0 CHECK (row_count >= 0),
    status      TEXT NOT NULL DEFAULT 'queued'
                CHECK (status IN ('queued', 'validated', 'imported', 'failed')),
    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(batch_id) REFERENCES import_batches(batch_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_import_file_batch ON import_files(batch_id);
CREATE INDEX IF NOT EXISTS idx_import_file_hash  ON import_files(sha256_hash);

CREATE TABLE IF NOT EXISTS import_validation_errors (
    error_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    batch_id         INTEGER NOT NULL,
    file_id          INTEGER,
    row_number       INTEGER CHECK (row_number IS NULL OR row_number >= 0),
    field_name       TEXT,
    raw_value_masked TEXT,
    error_message    TEXT NOT NULL,
    severity         TEXT NOT NULL DEFAULT 'error'
                     CHECK (severity IN ('warning', 'error')),
    created_at       DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(batch_id) REFERENCES import_batches(batch_id) ON DELETE CASCADE,
    FOREIGN KEY(file_id)  REFERENCES import_files(file_id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_import_err_batch ON import_validation_errors(batch_id);
CREATE INDEX IF NOT EXISTS idx_import_err_file  ON import_validation_errors(file_id);

CREATE TABLE IF NOT EXISTS import_processing_history (
    history_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    batch_id    INTEGER NOT NULL,
    stage       TEXT NOT NULL
                CHECK (stage IN ('queued', 'hashing', 'validating', 'staging', 'importing', 'indexing', 'completed', 'failed', 'rolled_back')),
    status      TEXT NOT NULL
                CHECK (status IN ('started', 'ok', 'warning', 'error', 'skipped')),
    message     TEXT,
    recorded_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(batch_id) REFERENCES import_batches(batch_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_import_hist_batch ON import_processing_history(batch_id);
