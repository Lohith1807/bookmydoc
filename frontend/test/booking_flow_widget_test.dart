import 'package:bookmydoc_app/main.dart';
import 'package:bookmydoc_app/models/appointment.dart';
import 'package:bookmydoc_app/models/doctor.dart';
import 'package:bookmydoc_app/models/time_slot.dart';
import 'package:bookmydoc_app/services/api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FlowFakeApi implements BookMyDocApi {
  final List<Appointment> _appointments = [];

  @override
  Future<List<Doctor>> fetchDoctors({String? specialty}) async {
    return const [
      Doctor(
        id: 1,
        name: 'Dr. Ananya Reddy',
        specialty: 'Cardiology',
        fee: 800,
        experienceYears: 12,
        acceptsBookings: true,
      ),
      Doctor(
        id: 4,
        name: 'Dr. Suresh Kumar',
        specialty: 'Orthopedics',
        fee: 900,
        experienceYears: 20,
        acceptsBookings: true,
      ),
      Doctor(
        id: 6,
        name: 'Dr. Kiran Patel',
        specialty: 'General Medicine',
        fee: 400,
        experienceYears: 6,
        acceptsBookings: false,
      ),
    ];
  }

  @override
  Future<Doctor> fetchDoctorDetail(int doctorId) async {
    if (doctorId == 6) {
      return const Doctor(
        id: 6,
        name: 'Dr. Kiran Patel',
        specialty: 'General Medicine',
        fee: 400,
        experienceYears: 6,
        acceptsBookings: false,
        slots: [],
      );
    }
    if (doctorId == 4) {
      return const Doctor(
        id: 4,
        name: 'Dr. Suresh Kumar',
        specialty: 'Orthopedics',
        fee: 900,
        experienceYears: 20,
        acceptsBookings: true,
        slots: [
          TimeSlot(
            date: '2027-01-08',
            time: '14:00',
            appointmentTime: '2027-01-08T14:00:00',
            booked: true,
          ),
        ],
      );
    }
    return const Doctor(
      id: 1,
      name: 'Dr. Ananya Reddy',
      specialty: 'Cardiology',
      fee: 800,
      experienceYears: 12,
      acceptsBookings: true,
      slots: [
        TimeSlot(
          date: '2027-01-05',
          time: '10:00',
          appointmentTime: '2027-01-05T10:00:00',
          booked: false,
        ),
        TimeSlot(
          date: '2027-01-05',
          time: '10:30',
          appointmentTime: '2027-01-05T10:30:00',
          booked: true,
        ),
      ],
    );
  }

  @override
  Future<Appointment> bookAppointment({
    required int doctorId,
    required String patientName,
    required String patientPhone,
    required String appointmentTime,
    String? reason,
  }) async {
    final created = Appointment(
      id: 101,
      doctorId: doctorId,
      doctorName: 'Dr. Ananya Reddy',
      doctorSpecialty: 'Cardiology',
      fee: 800,
      patientId: 1,
      patientName: patientName,
      patientPhone: patientPhone,
      appointmentTime: appointmentTime,
      status: 'BOOKED',
      reason: reason,
    );
    _appointments.add(created);
    return created;
  }

  @override
  Future<List<Appointment>> fetchAppointmentsByPhone(String phone) async {
    return _appointments.where((a) => a.patientPhone == phone).toList();
  }

  @override
  Future<Appointment> cancelAppointment(int appointmentId) async {
    final existing = _appointments.firstWhere((a) => a.id == appointmentId);
    return Appointment(
      id: existing.id,
      doctorId: existing.doctorId,
      doctorName: existing.doctorName,
      doctorSpecialty: existing.doctorSpecialty,
      fee: existing.fee,
      patientId: existing.patientId,
      patientName: existing.patientName,
      patientPhone: existing.patientPhone,
      appointmentTime: existing.appointmentTime,
      status: 'CANCELLED',
      reason: existing.reason,
    );
  }
}

void main() {
  testWidgets('Full booking flow validates form and marks booked slot',
      (tester) async {
    final api = _FlowFakeApi();
    await tester.pumpWidget(BookMyDocApp(api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dr. Ananya Reddy'));
    await tester.pumpAndSettle();

    expect(find.text('10:00'), findsOneWidget);
    expect(find.text('10:30 • Booked'), findsOneWidget);

    await tester.tap(find.text('10:00'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm Appointment'), findsOneWidget);

    // Submit empty form to verify validation errors
    await tester.ensureVisible(find.text('Confirm Booking'));
    await tester.tap(find.text('Confirm Booking'));
    await tester.pumpAndSettle();

    expect(find.text('Patient name is required'), findsOneWidget);
    expect(find.text('Phone number is required'), findsOneWidget);

    // Enter valid patient details
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Patient Name *'),
      'Aarav Sharma',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Phone Number *'),
      '9876543210',
    );
    await tester.ensureVisible(find.text('Confirm Booking'));
    await tester.tap(find.text('Confirm Booking'));
    await tester.pumpAndSettle();

    expect(find.text('Appointment Confirmed!'), findsOneWidget);

    await tester.ensureVisible(find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('10:00 • Booked'), findsOneWidget);
  });

  testWidgets('DoctorDetailScreen handles empty and all-booked slots gracefully',
      (tester) async {
    final api = _FlowFakeApi();
    await tester.pumpWidget(BookMyDocApp(api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dr. Kiran Patel'));
    await tester.pumpAndSettle();
    expect(find.text('No upcoming slots'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dr. Suresh Kumar'));
    await tester.pumpAndSettle();
    expect(
      find.text('All upcoming slots for this doctor are currently booked.'),
      findsOneWidget,
    );
  });
}
