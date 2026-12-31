import 'package:flutter/foundation.dart';

import '../models/auth_session.dart';
import '../services/api_client.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({required BookMyDocApi api}) : _api = api;

  final BookMyDocApi _api;

  AuthSession? _session;
  bool _isBusy = false;

  AuthSession? get session => _session;
  PatientUser? get currentPatient => _session?.patient;
  String? get token => _session?.token;
  bool get isAuthenticated => _session != null;
  bool get isBusy => _isBusy;

  Future<void> login({
    required String phone,
    required String password,
  }) async {
    _isBusy = true;
    notifyListeners();
    try {
      _session = await _api.login(phone: phone, password: password);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<String?> register({
    required String name,
    required String phone,
    required String password,
  }) async {
    _isBusy = true;
    notifyListeners();
    try {
      _session = await _api.register(
        name: name,
        phone: phone,
        password: password,
      );
      return _session?.recoveryCode;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<String> forgotPassword({
    required String phone,
    required String recoveryCode,
    required String newPassword,
  }) async {
    _isBusy = true;
    notifyListeners();
    try {
      return await _api.forgotPassword(
        phone: phone,
        recoveryCode: recoveryCode,
        newPassword: newPassword,
      );
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final activeToken = token;
    if (activeToken == null) {
      throw const ApiException('Please sign in again.');
    }
    _isBusy = true;
    notifyListeners();
    try {
      await _api.changePassword(
        token: activeToken,
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  void logout() {
    _session = null;
    notifyListeners();
  }
}
