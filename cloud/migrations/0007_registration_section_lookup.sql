CREATE INDEX registration_events_card_sr_lookup
    ON registration_events(cohort, nfc_uid, sr_code COLLATE NOCASE);
CREATE INDEX class_schedule_member_card_lookup ON class_schedule_members(nfc_uid);
