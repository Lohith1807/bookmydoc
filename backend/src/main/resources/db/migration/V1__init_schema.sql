CREATE SEQUENCE doctors_id_seq START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE patients_id_seq START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE appointments_id_seq START WITH 1 INCREMENT BY 1;

CREATE TABLE doctors (
    id BIGINT PRIMARY KEY DEFAULT nextval('doctors_id_seq'),
    name VARCHAR(120) NOT NULL,
    specialty VARCHAR(80) NOT NULL,
    consultation_fee NUMERIC(10, 2) NOT NULL CHECK (consultation_fee >= 0),
    experience_years INTEGER NOT NULL CHECK (experience_years >= 0),
    accepts_bookings BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_doctors_specialty_lower ON doctors (LOWER(specialty));

CREATE TABLE patients (
    id BIGINT PRIMARY KEY DEFAULT nextval('patients_id_seq'),
    name VARCHAR(120) NOT NULL,
    phone VARCHAR(15) NOT NULL,
    email VARCHAR(160),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX uq_patients_phone ON patients (phone);
CREATE UNIQUE INDEX uq_patients_email_not_null ON patients (LOWER(email)) WHERE email IS NOT NULL;

CREATE TABLE appointments (
    id BIGINT PRIMARY KEY DEFAULT nextval('appointments_id_seq'),
    doctor_id BIGINT NOT NULL REFERENCES doctors(id) ON DELETE RESTRICT,
    patient_id BIGINT NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
    appointment_time TIMESTAMP NOT NULL,
    status VARCHAR(20) NOT NULL CHECK (status IN ('BOOKED', 'CANCELLED')),
    reason VARCHAR(500),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Guarantees at the database level that a doctor cannot have two active BOOKED
-- appointments at the same timestamp, while allowing CANCELLED slots to be rebooked.
CREATE UNIQUE INDEX uq_appointments_active_slot
    ON appointments (doctor_id, appointment_time)
    WHERE status = 'BOOKED';

CREATE INDEX idx_appointments_patient_time
    ON appointments (patient_id, appointment_time DESC);

CREATE INDEX idx_appointments_doctor_status_time
    ON appointments (doctor_id, status, appointment_time);
