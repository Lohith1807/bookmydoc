import 'package:flutter/foundation.dart';

import '../models/appointment.dart';
import '../services/api_client.dart';

class AppointmentProvider extends ChangeNotifier {
  AppointmentProvider({required BookMyDocApi api}) : _api = api;

  final BookMyDocApi _api;

  final List<Appointment> _sessionAppointments = [];
  bool _isSubmitting = false;
  bool _isLoadingHistory = false;
  String? _historyError;
  String? _lastPhone;

  List<Appointment> get appointments => List.unmodifiable(_sessionAppointments);
  bool get isSubmitting => _isSubmitting;
  bool get isLoadingHistory => _isLoadingHistory;
  String? get historyError => _historyError;
  String? get lastPhone => _lastPhone;

  Future<Appointment> book({
    required int doctorId,
    required String patientName,
    required String patientPhone,
    required String appointmentTime,
    String? reason,
  }) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      final created = await _api.bookAppointment(
        doctorId: doctorId,
        patientName: patientName,
        patientPhone: patientPhone,
        appointmentTime: appointmentTime,
        reason: reason,
      );
      _lastPhone = created.patientPhone;
      _upsertSessionAppointment(created);
      return created;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> fetchByPhone(String phone) async {
    _isLoadingHistory = true;
    _historyError = null;
    _lastPhone = phone.trim();
    notifyListeners();

    try {
      final fetched = await _api.fetchAppointmentsByPhone(phone);
      _sessionAppointments
        ..clear()
        ..addAll(fetched);
    } catch (e) {
      _historyError = e.toString();
    } finally {
      _isLoadingHistory = false;
      notifyListeners();
    }
  }

  Future<Appointment> cancel(int appointmentId) async {
    final cancelled = await _api.cancelAppointment(appointmentId);
    _upsertSessionAppointment(cancelled);
    notifyListeners();
    return cancelled;
  }

  void _upsertSessionAppointment(Appointment item) {
    final index = _sessionAppointments.indexWhere((a) => a.id == item.id);
    if (index >= 0) {
      _sessionAppointments[index] = item;
    } else {
      _sessionAppointments.insert(0, item);
    }
  }
}
