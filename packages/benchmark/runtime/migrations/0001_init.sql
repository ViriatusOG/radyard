-- Benchmark-owned schema, migration 0001. This file is a schema definition only;
-- the volatile runtime does not apply it without a durable SQL adapter.
CREATE TABLE IF NOT EXISTS benchmark_schema_migrations (
    version INTEGER PRIMARY KEY,
    applied_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS benchmark_runs (
    id INTEGER PRIMARY KEY,
    contract_version INTEGER NOT NULL,
    kind TEXT NOT NULL,
    status TEXT NOT NULL,
    model_name TEXT NOT NULL,
    model_revision TEXT NOT NULL,
    request_json TEXT NOT NULL,
    quiet_review_json TEXT NOT NULL,
    note TEXT NOT NULL,
    created_at_ns INTEGER NOT NULL,
    updated_at_ns INTEGER NOT NULL,
    error TEXT
);

CREATE TABLE IF NOT EXISTS benchmark_results (
    id INTEGER PRIMARY KEY,
    run_id INTEGER NOT NULL,
    tuning_name TEXT NOT NULL,
    tuning_version INTEGER NOT NULL,
    phase TEXT NOT NULL,
    metric_name TEXT NOT NULL,
    value REAL NOT NULL,
    unit TEXT NOT NULL,
    corpus_version TEXT NOT NULL,
    comparison_kind TEXT NOT NULL,
    noise_label TEXT NOT NULL,
    FOREIGN KEY (run_id) REFERENCES benchmark_runs(id)
);

CREATE TABLE IF NOT EXISTS benchmark_reports (
    run_id INTEGER NOT NULL,
    results_json_path TEXT NOT NULL,
    report_html_path TEXT NOT NULL,
    results_json TEXT NOT NULL,
    report_html TEXT NOT NULL,
    untrusted INTEGER NOT NULL,
    serving_mode TEXT NOT NULL,
    content_security_policy TEXT NOT NULL,
    PRIMARY KEY (run_id, results_json_path),
    FOREIGN KEY (run_id) REFERENCES benchmark_runs(id)
);

CREATE TABLE IF NOT EXISTS benchmark_comparisons (
    id INTEGER PRIMARY KEY,
    left_run_id INTEGER NOT NULL,
    right_run_id INTEGER NOT NULL,
    comparison_kind TEXT NOT NULL,
    noise_label TEXT NOT NULL,
    corpus_versions_match INTEGER NOT NULL,
    warnings_json TEXT NOT NULL,
    rows_json TEXT NOT NULL,
    FOREIGN KEY (left_run_id) REFERENCES benchmark_runs(id),
    FOREIGN KEY (right_run_id) REFERENCES benchmark_runs(id)
);

CREATE TABLE IF NOT EXISTS benchmark_quiet_blocks (
    card_pci TEXT PRIMARY KEY,
    run_id INTEGER NOT NULL,
    blocked_at_ns INTEGER NOT NULL,
    FOREIGN KEY (run_id) REFERENCES benchmark_runs(id)
);
