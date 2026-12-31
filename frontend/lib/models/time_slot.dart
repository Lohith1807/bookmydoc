class TimeSlot {
  const TimeSlot({
    required this.date,
    required this.time,
    required this.appointmentTime,
    required this.booked,
  });

  final String date;
  final String time;
  final String appointmentTime;
  final bool booked;

  TimeSlot copyWith({bool? booked}) {
    return TimeSlot(
      date: date,
      time: time,
      appointmentTime: appointmentTime,
      booked: booked ?? this.booked,
    );
  }

  factory TimeSlot.fromJson(Map<String, dynamic> json) {
    final date = json['date'] as String;
    final time = json['time'] as String;
    return TimeSlot(
      date: date,
      time: time,
      appointmentTime: (json['appointmentTime'] as String?) ?? '${date}T$time:00',
      booked: (json['booked'] as bool?) ?? false,
    );
  }
}
