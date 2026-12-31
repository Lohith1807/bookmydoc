import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/appointment.dart';
import '../models/doctor.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

abstract class BookMyDocApi {
  Future<List<Doctor>> fetchDoctors({String? specialty});
  Future<Doctor> fetchDoctorDetail(int doctorId);
  Future<Appointment> bookAppointment({
    required int doctorId,
    required String patientName,
    required String patientPhone,
    required String appointmentTime,
    String? reason,
  });
  Future<List<Appointment>> fetchAppointmentsByPhone(String phone);
  Future<Appointment> cancelAppointment(int appointmentId);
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

  static const Map<String, String> _jsonHeaders = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  @override
  Future<List<Doctor>> fetchDoctors({String? specialty}) async {
    final query = (specialty != null && specialty.isNotEmpty)
        ? {'specialty': specialty}
        : null;
    final uri = Uri.parse('$_baseUrl/doctors').replace(queryParameters: query);
    final response = await _send(() => _client.get(uri, headers: _jsonHeaders));
    final body = _decodeJsonList(response);
    return body
        .map((item) => Doctor.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<Doctor> fetchDoctorDetail(int doctorId) async {
    final uri = Uri.parse('$_baseUrl/doctors/$doctorId');
    final response = await _send(() => _client.get(uri, headers: _jsonHeaders));
    return Doctor.fromJson(_decodeJsonMap(response));
  }

  @override
  Future<Appointment> bookAppointment({
    required int doctorId,
    required String patientName,
    required String patientPhone,
    required String appointmentTime,
    String? reason,
  }) async {
    final uri = Uri.parse('$_baseUrl/appointments');
    final payload = <String, dynamic>{
      'doctorId': doctorId,
      'patientName': patientName.trim(),
      'patientPhone': patientPhone.trim(),
      'appointmentTime': appointmentTime,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    };
    final response = await _send(
      () => _client.post(uri, headers: _jsonHeaders, body: jsonEncode(payload)),
    );
    return Appointment.fromJson(_decodeJsonMap(response));
  }

  @override
  Future<List<Appointment>> fetchAppointmentsByPhone(String phone) async {
    final uri = Uri.parse('$_baseUrl/appointments')
        .replace(queryParameters: {'phone': phone.trim()});
    final response = await _send(() => _client.get(uri, headers: _jsonHeaders));
    final body = _decodeJsonList(response);
    return body
        .map((item) => Appointment.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<Appointment> cancelAppointment(int appointmentId) async {
    final uri = Uri.parse('$_baseUrl/appointments/$appointmentId');
    final response =
        await _send(() => _client.delete(uri, headers: _jsonHeaders));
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
    } on SocketException {
      throw const ApiException(
        'Cannot reach BookMyDOC API. Ensure the Spring Boot server is running.',
      );
    } on http.ClientException catch (e) {
      throw ApiException('Network error: ${e.message}');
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
    if (response.statusCode == 409) {
      return 'This time slot has just been booked by another patient.';
    }
    if (response.statusCode == 404) {
      return 'Requested resource was not found.';
    }
    return 'Server returned status ${response.statusCode}.';
  }
}
