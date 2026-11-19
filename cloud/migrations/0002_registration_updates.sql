ALTER TABLE registration_access ADD COLUMN all_registrations INTEGER NOT NULL DEFAULT 0
    CHECK (all_registrations IN (0, 1) AND (all_registrations = 0 OR role = 'professor'));

CREATE TABLE registration_events (
    sequence INTEGER PRIMARY KEY AUTOINCREMENT,
    id TEXT NOT NULL UNIQUE,
    cohort TEXT NOT NULL,
    sr_code TEXT NOT NULL,
    full_name TEXT NOT NULL,
    program TEXT NOT NULL,
    section TEXT NOT NULL,
    nfc_uid TEXT NOT NULL
);

INSERT INTO registration_events
    SELECT sequence, id, cohort, sr_code, full_name, program, section, nfc_uid
    FROM pending_registrations ORDER BY sequence;

CREATE INDEX registration_events_cohort_cursor ON registration_events(cohort, sequence);

CREATE TRIGGER registration_created AFTER INSERT ON pending_registrations
BEGIN
    INSERT INTO registration_events (id, cohort, sr_code, full_name, program, section, nfc_uid)
    VALUES (NEW.id, NEW.cohort, NEW.sr_code, NEW.full_name, NEW.program, NEW.section, NEW.nfc_uid);
END;

CREATE TRIGGER registration_updated AFTER UPDATE OF id ON pending_registrations
WHEN OLD.id <> NEW.id
BEGIN
    INSERT INTO registration_events (id, cohort, sr_code, full_name, program, section, nfc_uid)
    VALUES (NEW.id, NEW.cohort, NEW.sr_code, NEW.full_name, NEW.program, NEW.section, NEW.nfc_uid);
END;
