import 'package:flutter/foundation.dart';

import '../models/appointment.dart';
import '../services/api_client.dart';

class AppointmentProvider extends ChangeNotifier {
  AppointmentProvider({required BookMyDocApi api}) : _api = api;

  final BookMyDocApi _api;

  final List<Appointment> _appointments = [];
  bool _isSubmitting = false;
  bool _isLoadingHistory = false;
  String? _historyError;

  List<Appointment> get appointments => List.unmodifiable(_appointments);
  bool get isSubmitting => _isSubmitting;
  bool get isLoadingHistory => _isLoadingHistory;
  String? get historyError => _historyError;

  Future<Appointment> book({
    required String token,
    required int doctorId,
    required String appointmentTime,
    String? reason,
  }) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      final created = await _api.bookAppointment(
        token: token,
        doctorId: doctorId,
        appointmentTime: appointmentTime,
        reason: reason,
      );
      _upsertAppointment(created);
      return created;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> fetchMyAppointments(String token) async {
    _isLoadingHistory = true;
    _historyError = null;
    notifyListeners();

    try {
      final fetched = await _api.fetchMyAppointments(token);
      _appointments
        ..clear()
        ..addAll(fetched);
    } catch (e) {
      _historyError = e.toString();
    } finally {
      _isLoadingHistory = false;
      notifyListeners();
    }
  }

  Future<Appointment> cancel({
    required String token,
    required int appointmentId,
  }) async {
    final cancelled = await _api.cancelAppointment(
      token: token,
      appointmentId: appointmentId,
    );
    _upsertAppointment(cancelled);
    notifyListeners();
    return cancelled;
  }

  void clearSession() {
    _appointments.clear();
    _historyError = null;
    notifyListeners();
  }

  void _upsertAppointment(Appointment item) {
    final index = _appointments.indexWhere((a) => a.id == item.id);
    if (index >= 0) {
      _appointments[index] = item;
    } else {
      _appointments.insert(0, item);
    }
  }
}
