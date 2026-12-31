CREATE SEQUENCE IF NOT EXISTS doctors_id_seq START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE IF NOT EXISTS patients_id_seq START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE IF NOT EXISTS appointments_id_seq START WITH 1 INCREMENT BY 1;

CREATE TABLE IF NOT EXISTS doctors (
    id BIGINT PRIMARY KEY DEFAULT nextval('doctors_id_seq'),
    name VARCHAR(120) NOT NULL,
    specialty VARCHAR(80) NOT NULL,
    consultation_fee NUMERIC(10, 2) NOT NULL CHECK (consultation_fee >= 0),
    experience_years INTEGER NOT NULL CHECK (experience_years >= 0),
    accepts_bookings BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_doctors_specialty_lower ON doctors (LOWER(specialty));

CREATE TABLE IF NOT EXISTS patients (
    id BIGINT PRIMARY KEY DEFAULT nextval('patients_id_seq'),
    name VARCHAR(120) NOT NULL,
    phone VARCHAR(15) NOT NULL,
    email VARCHAR(160),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_patients_phone ON patients (phone);
CREATE UNIQUE INDEX IF NOT EXISTS uq_patients_email_not_null ON patients (LOWER(email)) WHERE email IS NOT NULL;

CREATE TABLE IF NOT EXISTS appointments (
    id BIGINT PRIMARY KEY DEFAULT nextval('appointments_id_seq'),
    doctor_id BIGINT NOT NULL REFERENCES doctors(id) ON DELETE RESTRICT,
    patient_id BIGINT NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
    appointment_time TIMESTAMP NOT NULL,
    status VARCHAR(20) NOT NULL CHECK (status IN ('BOOKED', 'CANCELLED')),
    reason VARCHAR(500),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_appointments_active_slot
    ON appointments (doctor_id, appointment_time)
    WHERE status = 'BOOKED';

CREATE INDEX IF NOT EXISTS idx_appointments_patient_time
    ON appointments (patient_id, appointment_time DESC);

CREATE INDEX IF NOT EXISTS idx_appointments_doctor_status_time
    ON appointments (doctor_id, status, appointment_time);

ALTER TABLE doctors ENABLE ROW LEVEL SECURITY;
ALTER TABLE patients ENABLE ROW LEVEL SECURITY;
ALTER TABLE appointments ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION book_appointment_atomic(
    p_doctor_id BIGINT,
    p_patient_id BIGINT,
    p_patient_name TEXT,
    p_patient_phone TEXT,
    p_appointment_time TIMESTAMP,
    p_reason TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_doctor doctors%ROWTYPE;
    v_patient patients%ROWTYPE;
    v_appointment appointments%ROWTYPE;
BEGIN
    IF p_appointment_time IS NULL OR p_appointment_time <= NOW()::TIMESTAMP THEN
        RAISE EXCEPTION 'Appointment time must be in the future' USING ERRCODE = 'P0001';
    END IF;

    SELECT * INTO v_doctor
    FROM doctors
    WHERE id = p_doctor_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Doctor not found with id: %', p_doctor_id USING ERRCODE = 'P0002';
    END IF;

    IF p_patient_id IS NOT NULL THEN
        SELECT * INTO v_patient FROM patients WHERE id = p_patient_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Patient not found with id: %', p_patient_id USING ERRCODE = 'P0002';
        END IF;
    ELSE
        IF p_patient_name IS NULL OR btrim(p_patient_name) = '' OR p_patient_phone IS NULL OR p_patient_phone !~ '^\d{10}$' THEN
            RAISE EXCEPTION 'Provide valid patientName and 10-digit patientPhone' USING ERRCODE = 'P0001';
        END IF;

        SELECT * INTO v_patient FROM patients WHERE phone = btrim(p_patient_phone);
        IF NOT FOUND THEN
            INSERT INTO patients (name, phone, email)
            VALUES (btrim(p_patient_name), btrim(p_patient_phone), NULL)
            RETURNING * INTO v_patient;
        ELSIF v_patient.name <> btrim(p_patient_name) THEN
            UPDATE patients SET name = btrim(p_patient_name) WHERE id = v_patient.id
            RETURNING * INTO v_patient;
        END IF;
    END IF;

    IF EXISTS (
        SELECT 1 FROM appointments
        WHERE doctor_id = v_doctor.id
          AND appointment_time = p_appointment_time
          AND status = 'BOOKED'
    ) THEN
        RAISE EXCEPTION 'Doctor already has an appointment at this time' USING ERRCODE = 'P0003';
    END IF;

    INSERT INTO appointments (doctor_id, patient_id, appointment_time, status, reason)
    VALUES (v_doctor.id, v_patient.id, p_appointment_time, 'BOOKED', NULLIF(btrim(COALESCE(p_reason, '')), ''))
    RETURNING * INTO v_appointment;

    RETURN jsonb_build_object(
        'id', v_appointment.id,
        'doctorId', v_doctor.id,
        'doctorName', v_doctor.name,
        'doctorSpecialty', v_doctor.specialty,
        'fee', v_doctor.consultation_fee,
        'patientId', v_patient.id,
        'patientName', v_patient.name,
        'patientPhone', v_patient.phone,
        'appointmentTime', to_char(v_appointment.appointment_time, 'YYYY-MM-DD"T"HH24:MI:SS'),
        'status', v_appointment.status,
        'reason', v_appointment.reason,
        'createdAt', v_appointment.created_at
    );
EXCEPTION
    WHEN unique_violation THEN
        RAISE EXCEPTION 'Doctor already has an appointment at this time' USING ERRCODE = 'P0003';
END;
$$;
