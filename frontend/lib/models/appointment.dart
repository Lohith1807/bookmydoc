class Appointment {
  const Appointment({
    required this.id,
    required this.doctorId,
    required this.doctorName,
    required this.doctorSpecialty,
    required this.fee,
    required this.patientId,
    required this.patientName,
    required this.patientPhone,
    required this.appointmentTime,
    required this.status,
    this.reason,
  });

  final int id;
  final int doctorId;
  final String doctorName;
  final String doctorSpecialty;
  final double fee;
  final int patientId;
  final String patientName;
  final String patientPhone;
  final String appointmentTime;
  final String status;
  final String? reason;

  bool get isBooked => status == 'BOOKED';

  String get datePart =>
      appointmentTime.length >= 10 ? appointmentTime.substring(0, 10) : appointmentTime;

  String get timePart =>
      appointmentTime.length >= 16 ? appointmentTime.substring(11, 16) : appointmentTime;

  factory Appointment.fromJson(Map<String, dynamic> json) {
    return Appointment(
      id: (json['id'] as num).toInt(),
      doctorId: (json['doctorId'] as num).toInt(),
      doctorName: json['doctorName'] as String,
      doctorSpecialty: json['doctorSpecialty'] as String,
      fee: (json['fee'] as num).toDouble(),
      patientId: (json['patientId'] as num).toInt(),
      patientName: json['patientName'] as String,
      patientPhone: json['patientPhone'] as String,
      appointmentTime: json['appointmentTime'] as String,
      status: json['status'] as String,
      reason: json['reason'] as String?,
    );
  }
}
