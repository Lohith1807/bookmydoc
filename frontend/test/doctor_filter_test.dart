import 'package:bookmydoc_app/models/doctor.dart';
import 'package:bookmydoc_app/models/time_slot.dart';
import 'package:bookmydoc_app/providers/doctor_detail_provider.dart';
import 'package:bookmydoc_app/providers/doctor_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const doctors = [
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
    Doctor(
      id: 5,
      name: 'Dr. Farah Khan',
      specialty: 'Cardiology',
      fee: 1000,
      experienceYears: 18,
      acceptsBookings: true,
    ),
  ];

  group('DoctorProvider.filterDoctors', () {
    test('returns all doctors when query is empty and specialty is All', () {
      final result = DoctorProvider.filterDoctors(
        source: doctors,
        query: '',
        specialty: 'All',
      );
      expect(result.length, 3);
    });

    test('filters by name case-insensitively and combines with specialty', () {
      final result = DoctorProvider.filterDoctors(
        source: doctors,
        query: 'farah',
        specialty: 'Cardiology',
      );
      expect(result.length, 1);
      expect(result.first.name, 'Dr. Farah Khan');
    });

    test('returns empty list when search and specialty conflict', () {
      final result = DoctorProvider.filterDoctors(
        source: doctors,
        query: 'Rahul',
        specialty: 'Cardiology',
      );
      expect(result, isEmpty);
    });
  });

  group('DoctorDetailProvider.groupSlotsByDate', () {
    test('groups and sorts dates and times chronologically', () {
      const slots = [
        TimeSlot(
          date: '2027-01-06',
          time: '16:00',
          appointmentTime: '2027-01-06T16:00:00',
          booked: false,
        ),
        TimeSlot(
          date: '2027-01-05',
          time: '10:30',
          appointmentTime: '2027-01-05T10:30:00',
          booked: true,
        ),
        TimeSlot(
          date: '2027-01-05',
          time: '10:00',
          appointmentTime: '2027-01-05T10:00:00',
          booked: false,
        ),
      ];

      final grouped = DoctorDetailProvider.groupSlotsByDate(slots);
      expect(grouped.keys.toList(), ['2027-01-05', '2027-01-06']);
      expect(
        grouped['2027-01-05']!.map((s) => s.time).toList(),
        ['10:00', '10:30'],
      );
    });
  });
}
