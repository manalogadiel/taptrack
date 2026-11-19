CREATE TABLE approved_professors (
    email TEXT PRIMARY KEY,
    google_subject TEXT,
    enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1))
);

ALTER TABLE registration_access ADD COLUMN professor_email TEXT
    REFERENCES approved_professors(email);
ALTER TABLE registration_access ADD COLUMN expires_at INTEGER;
