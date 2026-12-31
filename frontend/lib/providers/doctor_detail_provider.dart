import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../models/doctor.dart';
import '../models/time_slot.dart';
import '../services/api_client.dart';
import 'doctor_provider.dart';

class DoctorDetailProvider extends ChangeNotifier {
  DoctorDetailProvider({required BookMyDocApi api}) : _api = api;

  final BookMyDocApi _api;

  Doctor? _doctor;
  Map<String, List<TimeSlot>> _groupedSlots = const {};
  LoadState _state = LoadState.loading;
  String? _errorMessage;

  Doctor? get doctor => _doctor;
  Map<String, List<TimeSlot>> get groupedSlots => _groupedSlots;
  LoadState get state => _state;
  String? get errorMessage => _errorMessage;

  bool get hasAnySlots => _doctor != null && _doctor!.slots.isNotEmpty;
  bool get hasAvailableSlot =>
      _doctor != null && _doctor!.slots.any((slot) => !slot.booked);

  Future<void> loadDoctor(int doctorId) async {
    _state = LoadState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final detail = await _api.fetchDoctorDetail(doctorId);
      _doctor = detail;
      _groupedSlots = groupSlotsByDate(detail.slots);
      _state = detail.slots.isEmpty ? LoadState.empty : LoadState.loaded;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _state = LoadState.error;
      notifyListeners();
    }
  }

  void markSlotBooked(String appointmentTime, {bool booked = true}) {
    final current = _doctor;
    if (current == null) {
      return;
    }
    final updatedSlots = current.slots
        .map((slot) => slot.appointmentTime == appointmentTime
            ? slot.copyWith(booked: booked)
            : slot)
        .toList(growable: false);
    _doctor = current.copyWith(slots: updatedSlots);
    _groupedSlots = groupSlotsByDate(updatedSlots);
    notifyListeners();
  }

  /// Groups slots by ISO date in ascending chronological order using SplayTreeMap.
  @visibleForTesting
  static Map<String, List<TimeSlot>> groupSlotsByDate(List<TimeSlot> slots) {
    final grouped = SplayTreeMap<String, List<TimeSlot>>();
    for (final slot in slots) {
      grouped.putIfAbsent(slot.date, () => <TimeSlot>[]).add(slot);
    }
    for (final daySlots in grouped.values) {
      daySlots.sort((a, b) => a.time.compareTo(b.time));
    }
    return Map<String, List<TimeSlot>>.unmodifiable(grouped);
  }
}
