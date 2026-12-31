import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../models/doctor.dart';
import '../services/api_client.dart';

enum LoadState { loading, loaded, empty, error }

class DoctorProvider extends ChangeNotifier {
  DoctorProvider({required BookMyDocApi api}) : _api = api;

  final BookMyDocApi _api;

  List<Doctor> _allDoctors = const [];
  List<Doctor> _filteredDoctors = const [];
  List<String> _specialties = const ['All'];
  String _searchQuery = '';
  String _selectedSpecialty = 'All';
  LoadState _state = LoadState.loading;
  String? _errorMessage;
  Timer? _debounce;

  List<Doctor> get doctors => _filteredDoctors;
  List<String> get specialties => _specialties;
  String get searchQuery => _searchQuery;
  String get selectedSpecialty => _selectedSpecialty;
  LoadState get state => _state;
  String? get errorMessage => _errorMessage;

  Future<void> loadDoctors() async {
    _state = LoadState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final fetched = await _api.fetchDoctors();
      _allDoctors = fetched;
      final sortedSpecialties = SplayTreeSet<String>.from(
        fetched.map((d) => d.specialty),
      );
      _specialties = ['All', ...sortedSpecialties];
      if (!_specialties.contains(_selectedSpecialty)) {
        _selectedSpecialty = 'All';
      }
      _applyFilters();
    } catch (e) {
      _errorMessage = e.toString();
      _state = LoadState.error;
      notifyListeners();
    }
  }

  void updateSearchQuery(String query, {bool immediate = false}) {
    _searchQuery = query;
    _debounce?.cancel();
    if (immediate) {
      _applyFilters();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 250), _applyFilters);
  }

  void selectSpecialty(String specialty) {
    if (_selectedSpecialty == specialty) {
      return;
    }
    _selectedSpecialty = specialty;
    _applyFilters();
  }

  void clearFilters() {
    _debounce?.cancel();
    _searchQuery = '';
    _selectedSpecialty = 'All';
    _applyFilters();
  }

  @visibleForTesting
  static List<Doctor> filterDoctors({
    required List<Doctor> source,
    required String query,
    required String specialty,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    final filterBySpecialty = specialty != 'All';

    return source.where((doctor) {
      final matchesSpecialty = !filterBySpecialty ||
          doctor.specialty.toLowerCase() == specialty.toLowerCase();
      if (!matchesSpecialty) {
        return false;
      }
      if (normalizedQuery.isEmpty) {
        return true;
      }
      return doctor.name.toLowerCase().contains(normalizedQuery);
    }).toList(growable: false);
  }

  void _applyFilters() {
    _filteredDoctors = filterDoctors(
      source: _allDoctors,
      query: _searchQuery,
      specialty: _selectedSpecialty,
    );
    _state = _filteredDoctors.isEmpty ? LoadState.empty : LoadState.loaded;
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
