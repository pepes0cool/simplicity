import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/signup_data.dart';
import '../utils/api_config.dart';

class ApiService {
  static final Map<String, String> _jsonHeaders = {
    'Content-Type': 'application/json',
  };

  static Future<String> login({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/login');
    final resp = await http.post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode({
        'email': email,
        'password': password,
      }),
    );
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = json['data'] as Map<String, dynamic>?;
    final token = data?['token'] as String?;
    if (token == null || token.isEmpty) {
      throw Exception('Token không hợp lệ từ server');
    }
    return token;
  }

  static Future<void> register(SignupData signup) async {
    final uri = Uri.parse('$apiBaseUrl/register');
    final resp = await http.post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode(signup.toRegisterPayload()),
    );
    _throwIfFailed(resp);
  }

  static void _throwIfFailed(http.Response resp) {
    if (resp.statusCode >= 200 && resp.statusCode < 300) return;
    try {
      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final message = json['message'] ?? json['error'];
      throw Exception('Lỗi ${resp.statusCode}: $message');
    } catch (_) {
      final fallbackBody = resp.body.isNotEmpty ? resp.body : '';
      throw Exception(
          'Lỗi ${resp.statusCode}: ${resp.reasonPhrase ?? 'request failed'} $fallbackBody');
    }
  }
}
