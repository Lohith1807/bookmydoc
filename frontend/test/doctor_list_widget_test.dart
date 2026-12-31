import 'package:bookmydoc_app/main.dart';
import 'package:bookmydoc_app/models/appointment.dart';
import 'package:bookmydoc_app/models/auth_session.dart';
import 'package:bookmydoc_app/models/doctor.dart';
import 'package:bookmydoc_app/models/time_slot.dart';
import 'package:bookmydoc_app/services/api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeBookMyDocApi implements BookMyDocApi {
  bool shouldFail = false;

  @override
  Future<AuthSession> register({
    required String name,
    required String phone,
    required String password,
  }) async {
    return AuthSession(
      token: 'fake-token',
      patient: PatientUser(id: 1, name: name, phone: phone),
    );
  }

  @override
  Future<AuthSession> login({
    required String phone,
    required String password,
  }) async {
    return AuthSession(
      token: 'fake-token',
      patient: PatientUser(id: 1, name: 'Aarav Sharma', phone: phone),
    );
  }

  @override
  Future<String> forgotPassword({
    required String phone,
    required String recoveryCode,
    required String newPassword,
  }) async =>
      'NEWCODE1';

  @override
  Future<void> changePassword({
    required String token,
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<List<Doctor>> fetchDoctors({String? specialty}) async {
    if (shouldFail) {
      throw const ApiException('Simulated network failure');
    }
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
        id: 2,
        name: 'Dr. Rahul Verma',
        specialty: 'Dermatology',
        fee: 600,
        experienceYears: 8,
        acceptsBookings: true,
      ),
    ];
  }

  @override
  Future<Doctor> fetchDoctorDetail(int doctorId) async {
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
      ],
    );
  }

  @override
  Future<Appointment> bookAppointment({
    required String token,
    required int doctorId,
    required String appointmentTime,
    String? reason,
  }) async {
    return Appointment(
      id: 10,
      doctorId: doctorId,
      doctorName: 'Dr. Ananya Reddy',
      doctorSpecialty: 'Cardiology',
      fee: 800,
      patientId: 1,
      patientName: 'Aarav Sharma',
      patientPhone: '9876543210',
      appointmentTime: appointmentTime,
      status: 'BOOKED',
      reason: reason,
    );
  }

  @override
  Future<List<Appointment>> fetchMyAppointments(String token) async => [];

  @override
  Future<Appointment> cancelAppointment({
    required String token,
    required int appointmentId,
  }) async {
    throw UnimplementedError();
  }
}

void main() {
  testWidgets('DoctorListScreen filters by search and specialty and recovers from error',
      (tester) async {
    final fakeApi = _FakeBookMyDocApi()..shouldFail = true;

    await tester.pumpWidget(BookMyDocApp(api: fakeApi, showWelcome: false));
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);

    fakeApi.shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Dr. Ananya Reddy'), findsOneWidget);
    expect(find.text('Dr. Rahul Verma'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'Dermatology'));
    await tester.pumpAndSettle();

    expect(find.text('Dr. Ananya Reddy'), findsNothing);
    expect(find.text('Dr. Rahul Verma'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Nonexistent');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('No matching doctors'), findsOneWidget);
  });
}
