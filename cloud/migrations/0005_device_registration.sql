CREATE TABLE professor_devices (
    token_hash TEXT PRIMARY KEY,
    professor_name TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'revoked')),
    requested_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX professor_devices_pending ON professor_devices(status, requested_at);

ALTER TABLE pending_registrations ADD COLUMN student_device TEXT;
CREATE UNIQUE INDEX registrations_student_device ON pending_registrations(student_device)
    WHERE student_device IS NOT NULL;
