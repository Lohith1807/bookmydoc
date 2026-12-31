ALTER TABLE patients
    ADD COLUMN IF NOT EXISTS auth_user_id UUID;

CREATE UNIQUE INDEX IF NOT EXISTS uq_patients_auth_user_id
    ON patients (auth_user_id)
    WHERE auth_user_id IS NOT NULL;
