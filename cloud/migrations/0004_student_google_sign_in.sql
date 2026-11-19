CREATE TABLE student_google_sessions (
    token_hash TEXT PRIMARY KEY,
    google_subject TEXT NOT NULL,
    expires_at INTEGER NOT NULL
);

ALTER TABLE pending_registrations ADD COLUMN google_student_subject TEXT;
CREATE UNIQUE INDEX registrations_google_student ON pending_registrations(google_student_subject)
    WHERE google_student_subject IS NOT NULL;
CREATE INDEX registration_sr_code ON pending_registrations(sr_code);
CREATE INDEX registration_nfc_uid ON pending_registrations(nfc_uid);
