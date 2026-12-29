-- Models-owned schema version 2: local library and opaque preset references.
-- There is deliberately no presets-table import or cross-module foreign key.
CREATE TABLE IF NOT EXISTS models_library (
    repo_id TEXT NOT NULL,
    revision_commit TEXT NOT NULL,
    file_path TEXT NOT NULL,
    path TEXT NOT NULL,
    size_on_disk_bytes INTEGER NOT NULL,
    PRIMARY KEY (repo_id, revision_commit, file_path),
    FOREIGN KEY (repo_id, revision_commit, file_path)
        REFERENCES models_files(repo_id, revision_commit, file_path)
);

CREATE TABLE IF NOT EXISTS models_library_links (
    repo_id TEXT NOT NULL,
    revision_commit TEXT NOT NULL,
    file_path TEXT NOT NULL,
    link_id TEXT NOT NULL,
    PRIMARY KEY (repo_id, revision_commit, file_path, link_id),
    FOREIGN KEY (repo_id, revision_commit, file_path)
        REFERENCES models_library(repo_id, revision_commit, file_path)
);

CREATE INDEX IF NOT EXISTS models_library_links_link
    ON models_library_links(link_id);
