import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/appointment.dart';
import '../models/auth_session.dart';
import '../models/doctor.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

abstract class BookMyDocApi {
  Future<AuthSession> register({
    required String name,
    required String phone,
    required String password,
  });
  Future<AuthSession> login({
    required String phone,
    required String password,
  });
  Future<String> forgotPassword({
    required String phone,
    required String recoveryCode,
    required String newPassword,
  });
  Future<void> changePassword({
    required String token,
    required String currentPassword,
    required String newPassword,
  });
  Future<List<Doctor>> fetchDoctors({String? specialty});
  Future<Doctor> fetchDoctorDetail(int doctorId);
  Future<Appointment> bookAppointment({
    required String token,
    required int doctorId,
    required String appointmentTime,
    String? reason,
  });
  Future<List<Appointment>> fetchMyAppointments(String token);
  Future<Appointment> cancelAppointment({
    required String token,
    required int appointmentId,
  });
}

class HttpBookMyDocApi implements BookMyDocApi {
  HttpBookMyDocApi({
    http.Client? client,
    String? baseUrl,
    this.timeout = const Duration(seconds: 10),
  })  : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;
  final Duration timeout;

  Map<String, String> _headers([String? token]) {
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  @override
  Future<AuthSession> register({
    required String name,
    required String phone,
    required String password,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/register');
    final response = await _send(
      () => _client.post(
        uri,
        headers: _headers(),
        body: jsonEncode({
          'name': name.trim(),
          'phone': phone.trim(),
          'password': password,
        }),
      ),
    );
    return AuthSession.fromJson(_decodeJsonMap(response));
  }

  @override
  Future<AuthSession> login({
    required String phone,
    required String password,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/login');
    final response = await _send(
      () => _client.post(
        uri,
        headers: _headers(),
        body: jsonEncode({
          'phone': phone.trim(),
          'password': password,
        }),
      ),
    );
    return AuthSession.fromJson(_decodeJsonMap(response));
  }

  @override
  Future<String> forgotPassword({
    required String phone,
    required String recoveryCode,
    required String newPassword,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/forgot-password');
    final response = await _send(
      () => _client.post(
        uri,
        headers: _headers(),
        body: jsonEncode({
          'phone': phone.trim(),
          'recoveryCode': recoveryCode.trim(),
          'newPassword': newPassword,
        }),
      ),
    );
    final map = _decodeJsonMap(response);
    return (map['recoveryCode'] as String?) ?? '';
  }

  @override
  Future<void> changePassword({
    required String token,
    required String currentPassword,
    required String newPassword,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/change-password');
    await _send(
      () => _client.post(
        uri,
        headers: _headers(token),
        body: jsonEncode({
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        }),
      ),
    );
  }

  @override
  Future<List<Doctor>> fetchDoctors({String? specialty}) async {
    final query = (specialty != null && specialty.isNotEmpty)
        ? {'specialty': specialty}
        : null;
    final uri = Uri.parse('$_baseUrl/doctors').replace(queryParameters: query);
    final response = await _send(() => _client.get(uri, headers: _headers()));
    final body = _decodeJsonList(response);
    return body
        .map((item) => Doctor.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<Doctor> fetchDoctorDetail(int doctorId) async {
    final uri = Uri.parse('$_baseUrl/doctors/$doctorId');
    final response = await _send(() => _client.get(uri, headers: _headers()));
    return Doctor.fromJson(_decodeJsonMap(response));
  }

  @override
  Future<Appointment> bookAppointment({
    required String token,
    required int doctorId,
    required String appointmentTime,
    String? reason,
  }) async {
    final uri = Uri.parse('$_baseUrl/appointments');
    final payload = <String, dynamic>{
      'doctorId': doctorId,
      'appointmentTime': appointmentTime,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    };
    final response = await _send(
      () => _client.post(
        uri,
        headers: _headers(token),
        body: jsonEncode(payload),
      ),
    );
    return Appointment.fromJson(_decodeJsonMap(response));
  }

  @override
  Future<List<Appointment>> fetchMyAppointments(String token) async {
    final uri = Uri.parse('$_baseUrl/appointments');
    final response =
        await _send(() => _client.get(uri, headers: _headers(token)));
    final body = _decodeJsonList(response);
    return body
        .map((item) => Appointment.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<Appointment> cancelAppointment({
    required String token,
    required int appointmentId,
  }) async {
    final uri = Uri.parse('$_baseUrl/appointments/$appointmentId');
    final response =
        await _send(() => _client.delete(uri, headers: _headers(token)));
    return Appointment.fromJson(_decodeJsonMap(response));
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      final response = await request().timeout(timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }
      throw ApiException(
        _extractErrorMessage(response),
        statusCode: response.statusCode,
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Request timed out. Check your server connection.');
    } on http.ClientException catch (e) {
      throw ApiException('Cannot reach BookMyDOC API: ${e.message}');
    }
  }

  List<dynamic> _decodeJsonList(http.Response response) {
    final decoded = jsonDecode(response.body);
    if (decoded is List<dynamic>) {
      return decoded;
    }
    throw const ApiException('Unexpected response format from server.');
  }

  Map<String, dynamic> _decodeJsonMap(http.Response response) {
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw const ApiException('Unexpected response format from server.');
  }

  String _extractErrorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> && decoded['message'] is String) {
        return decoded['message'] as String;
      }
    } catch (_) {
      // Fall back to status-based message below.
    }
    if (response.statusCode == 401) {
      return 'Please sign in to continue.';
    }
    if (response.statusCode == 403) {
      return 'You do not have permission for this action.';
    }
    if (response.statusCode == 409) {
      return 'This time slot has just been booked by another patient.';
    }
    if (response.statusCode == 404) {
      return 'Requested resource was not found.';
    }
    return 'Server returned status ${response.statusCode}.';
  }
}
