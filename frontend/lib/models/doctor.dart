import 'time_slot.dart';

class Doctor {
  const Doctor({
    required this.id,
    required this.name,
    required this.specialty,
    required this.fee,
    required this.experienceYears,
    required this.acceptsBookings,
    this.slots = const [],
  });

  final int id;
  final String name;
  final String specialty;
  final double fee;
  final int experienceYears;
  final bool acceptsBookings;
  final List<TimeSlot> slots;

  Doctor copyWith({List<TimeSlot>? slots}) {
    return Doctor(
      id: id,
      name: name,
      specialty: specialty,
      fee: fee,
      experienceYears: experienceYears,
      acceptsBookings: acceptsBookings,
      slots: slots ?? this.slots,
    );
  }

  factory Doctor.fromJson(Map<String, dynamic> json) {
    final rawSlots = json['slots'] as List<dynamic>?;
    return Doctor(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      specialty: json['specialty'] as String,
      fee: (json['fee'] as num).toDouble(),
      experienceYears: (json['experienceYears'] as num).toInt(),
      acceptsBookings: (json['acceptsBookings'] as bool?) ?? true,
      slots: rawSlots == null
          ? const []
          : rawSlots
              .map((item) => TimeSlot.fromJson(item as Map<String, dynamic>))
              .toList(growable: false),
    );
  }
}
