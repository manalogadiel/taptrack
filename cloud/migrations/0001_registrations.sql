CREATE TABLE registration_access (
    token_hash TEXT PRIMARY KEY,
    cohort TEXT NOT NULL,
    role TEXT NOT NULL CHECK (role IN ('student', 'professor')),
    sr_code TEXT,
    section TEXT,
    revoked INTEGER NOT NULL DEFAULT 0 CHECK (revoked IN (0, 1)),
    CHECK ((role = 'student' AND sr_code IS NOT NULL AND section IS NOT NULL)
        OR (role = 'professor' AND sr_code IS NULL AND section IS NULL))
);

CREATE TABLE pending_registrations (
    sequence INTEGER PRIMARY KEY AUTOINCREMENT,
    id TEXT NOT NULL UNIQUE,
    cohort TEXT NOT NULL,
    sr_code TEXT NOT NULL,
    full_name TEXT NOT NULL,
    program TEXT NOT NULL,
    section TEXT NOT NULL,
    nfc_uid TEXT NOT NULL,
    UNIQUE (cohort, sr_code),
    UNIQUE (cohort, nfc_uid)
);

CREATE INDEX pending_registrations_cohort_cursor ON pending_registrations(cohort, sequence);
