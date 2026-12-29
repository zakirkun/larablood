CREATE TABLE notifications (
    job_id INTEGER PRIMARY KEY,
    event TEXT NOT NULL,
    task_id INTEGER NOT NULL,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
