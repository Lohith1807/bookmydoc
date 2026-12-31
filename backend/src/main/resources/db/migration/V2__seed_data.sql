INSERT INTO doctors (id, name, specialty, consultation_fee, experience_years, accepts_bookings) VALUES
    (1, 'Dr. Ananya Reddy', 'Cardiology', 800.00, 12, TRUE),
    (2, 'Dr. Rahul Verma', 'Dermatology', 600.00, 8, TRUE),
    (3, 'Dr. Meera Iyer', 'Pediatrics', 500.00, 15, TRUE),
    (4, 'Dr. Suresh Kumar', 'Orthopedics', 900.00, 20, TRUE),
    (5, 'Dr. Farah Khan', 'Cardiology', 1000.00, 18, TRUE),
    (6, 'Dr. Kiran Patel', 'General Medicine', 400.00, 6, FALSE);

INSERT INTO patients (id, name, phone, email) VALUES
    (1, 'Aarav Sharma', '9876543210', 'aarav.sharma@example.com'),
    (2, 'Priya Nair', '9876543211', 'priya.nair@example.com'),
    (3, 'Rohan Gupta', '9876543212', 'rohan.gupta@example.com');

-- Relative future dates so seed bookings remain in the future whenever evaluated.
INSERT INTO appointments (doctor_id, patient_id, appointment_time, status, reason) VALUES
    (1, 1, (CURRENT_DATE + 1) + TIME '10:30:00', 'BOOKED', 'Routine cardiac checkup'),
    (2, 2, (CURRENT_DATE + 2) + TIME '14:30:00', 'BOOKED', 'Skin allergy follow-up'),
    (5, 3, (CURRENT_DATE + 1) + TIME '10:00:00', 'BOOKED', 'Blood pressure consultation'),
    -- Dr. Suresh Kumar has all upcoming standard slots booked to exercise full-schedule UI
    (4, 1, (CURRENT_DATE + 1) + TIME '10:00:00', 'BOOKED', 'Knee pain assessment'),
    (4, 2, (CURRENT_DATE + 1) + TIME '10:30:00', 'BOOKED', 'Shoulder review'),
    (4, 3, (CURRENT_DATE + 1) + TIME '14:00:00', 'BOOKED', 'Post-fracture follow-up'),
    (4, 1, (CURRENT_DATE + 1) + TIME '14:30:00', 'BOOKED', 'Back stiffness check'),
    (4, 2, (CURRENT_DATE + 2) + TIME '10:00:00', 'BOOKED', 'Ankle sprain'),
    (4, 3, (CURRENT_DATE + 2) + TIME '10:30:00', 'BOOKED', 'Physio evaluation'),
    (4, 1, (CURRENT_DATE + 2) + TIME '14:00:00', 'BOOKED', 'Joint consultation'),
    (4, 2, (CURRENT_DATE + 2) + TIME '14:30:00', 'BOOKED', 'Sports injury'),
    (4, 3, (CURRENT_DATE + 3) + TIME '10:00:00', 'BOOKED', 'Orthopedic check'),
    (4, 1, (CURRENT_DATE + 3) + TIME '10:30:00', 'BOOKED', 'Follow-up X-ray'),
    (4, 2, (CURRENT_DATE + 3) + TIME '14:00:00', 'BOOKED', 'Wrist pain'),
    (4, 3, (CURRENT_DATE + 3) + TIME '14:30:00', 'BOOKED', 'Mobility review');

SELECT setval('doctors_id_seq', (SELECT COALESCE(MAX(id), 1) FROM doctors));
SELECT setval('patients_id_seq', (SELECT COALESCE(MAX(id), 1) FROM patients));
SELECT setval('appointments_id_seq', (SELECT COALESCE(MAX(id), 1) FROM appointments));
