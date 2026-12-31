DO $$
DECLARE
    v_ananya_id BIGINT;
    v_rahul_id BIGINT;
    v_suresh_id BIGINT;
    v_farah_id BIGINT;
    v_aarav_id BIGINT;
    v_priya_id BIGINT;
    v_rohan_id BIGINT;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM doctors) THEN
        INSERT INTO doctors (name, specialty, consultation_fee, experience_years, accepts_bookings) VALUES
            ('Dr. Ananya Reddy', 'Cardiology', 800.00, 12, TRUE),
            ('Dr. Rahul Verma', 'Dermatology', 600.00, 8, TRUE),
            ('Dr. Meera Iyer', 'Pediatrics', 500.00, 15, TRUE),
            ('Dr. Suresh Kumar', 'Orthopedics', 900.00, 20, TRUE),
            ('Dr. Farah Khan', 'Cardiology', 1000.00, 18, TRUE),
            ('Dr. Kiran Patel', 'General Medicine', 400.00, 6, FALSE);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM patients) THEN
        INSERT INTO patients (name, phone, email) VALUES
            ('Aarav Sharma', '9876543210', 'aarav.sharma@example.com'),
            ('Priya Nair', '9876543211', 'priya.nair@example.com'),
            ('Rohan Gupta', '9876543212', 'rohan.gupta@example.com');
    END IF;

    SELECT id INTO v_ananya_id FROM doctors WHERE name = 'Dr. Ananya Reddy' LIMIT 1;
    SELECT id INTO v_rahul_id FROM doctors WHERE name = 'Dr. Rahul Verma' LIMIT 1;
    SELECT id INTO v_suresh_id FROM doctors WHERE name = 'Dr. Suresh Kumar' LIMIT 1;
    SELECT id INTO v_farah_id FROM doctors WHERE name = 'Dr. Farah Khan' LIMIT 1;

    SELECT id INTO v_aarav_id FROM patients WHERE phone = '9876543210' LIMIT 1;
    SELECT id INTO v_priya_id FROM patients WHERE phone = '9876543211' LIMIT 1;
    SELECT id INTO v_rohan_id FROM patients WHERE phone = '9876543212' LIMIT 1;

    IF NOT EXISTS (SELECT 1 FROM appointments) THEN
        INSERT INTO appointments (doctor_id, patient_id, appointment_time, status, reason) VALUES
            (v_ananya_id, v_aarav_id, (CURRENT_DATE + 1) + TIME '10:30:00', 'BOOKED', 'Routine cardiac checkup'),
            (v_rahul_id, v_priya_id, (CURRENT_DATE + 2) + TIME '14:30:00', 'BOOKED', 'Skin allergy follow-up'),
            (v_farah_id, v_rohan_id, (CURRENT_DATE + 1) + TIME '10:00:00', 'BOOKED', 'Blood pressure consultation'),
            (v_suresh_id, v_aarav_id, (CURRENT_DATE + 1) + TIME '10:00:00', 'BOOKED', 'Knee pain assessment'),
            (v_suresh_id, v_priya_id, (CURRENT_DATE + 1) + TIME '10:30:00', 'BOOKED', 'Shoulder review'),
            (v_suresh_id, v_rohan_id, (CURRENT_DATE + 1) + TIME '14:00:00', 'BOOKED', 'Post-fracture follow-up'),
            (v_suresh_id, v_aarav_id, (CURRENT_DATE + 1) + TIME '14:30:00', 'BOOKED', 'Back stiffness check'),
            (v_suresh_id, v_priya_id, (CURRENT_DATE + 2) + TIME '10:00:00', 'BOOKED', 'Ankle sprain'),
            (v_suresh_id, v_rohan_id, (CURRENT_DATE + 2) + TIME '10:30:00', 'BOOKED', 'Physio evaluation'),
            (v_suresh_id, v_aarav_id, (CURRENT_DATE + 2) + TIME '14:00:00', 'BOOKED', 'Joint consultation'),
            (v_suresh_id, v_priya_id, (CURRENT_DATE + 2) + TIME '14:30:00', 'BOOKED', 'Sports injury'),
            (v_suresh_id, v_rohan_id, (CURRENT_DATE + 3) + TIME '10:00:00', 'BOOKED', 'Orthopedic check'),
            (v_suresh_id, v_aarav_id, (CURRENT_DATE + 3) + TIME '10:30:00', 'BOOKED', 'Follow-up X-ray'),
            (v_suresh_id, v_priya_id, (CURRENT_DATE + 3) + TIME '14:00:00', 'BOOKED', 'Wrist pain'),
            (v_suresh_id, v_rohan_id, (CURRENT_DATE + 3) + TIME '14:30:00', 'BOOKED', 'Mobility review');
    END IF;
END $$;
