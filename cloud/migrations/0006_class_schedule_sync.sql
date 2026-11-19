CREATE TABLE class_schedule_shares (
    professor_device TEXT NOT NULL REFERENCES professor_devices(token_hash) ON DELETE CASCADE,
    course_id TEXT NOT NULL,
    meetings TEXT NOT NULL,
    PRIMARY KEY (professor_device, course_id)
);

CREATE TABLE class_schedule_members (
    professor_device TEXT NOT NULL,
    course_id TEXT NOT NULL,
    sr_code TEXT NOT NULL COLLATE NOCASE,
    nfc_uid TEXT NOT NULL COLLATE NOCASE,
    PRIMARY KEY (professor_device, course_id, sr_code, nfc_uid),
    FOREIGN KEY (professor_device, course_id)
        REFERENCES class_schedule_shares(professor_device, course_id) ON DELETE CASCADE
);

CREATE INDEX class_schedule_member_lookup ON class_schedule_members(sr_code, nfc_uid);
