class PatientUser {
  const PatientUser({
    required this.id,
    required this.name,
    required this.phone,
  });

  final int id;
  final String name;
  final String phone;

  factory PatientUser.fromJson(Map<String, dynamic> json) {
    return PatientUser(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      phone: json['phone'] as String,
    );
  }
}

class AuthSession {
  const AuthSession({
    required this.token,
    required this.patient,
  });

  final String token;
  final PatientUser patient;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      token: json['token'] as String,
      patient: PatientUser.fromJson(json['patient'] as Map<String, dynamic>),
    );
  }
}
