ALTER TABLE patients
    ADD COLUMN IF NOT EXISTS recovery_code_hash VARCHAR(255);
