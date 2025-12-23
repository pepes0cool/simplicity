import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/exercise.dart';
import '../models/signup_data.dart';
import '../utils/api_config.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

class ApiService {
  static final Map<String, String> _jsonHeaders = {
    'Content-Type': 'application/json',
  };
  static String? _token;

  static void setAuthToken(String token) {
    _token = token;
  }

  static Map<String, String> _authHeaders() {
    final headers = Map<String, String>.from(_jsonHeaders);
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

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
      throw Exception('Token is not valid from server');
    }
    setAuthToken(token);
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

  static Future<List<ExerciseSummary>> searchExercises({
    required String category,
    String query = '',
    int page = 1,
    int limit = 20,
  }) async {
    final params = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (query.isNotEmpty) {
      params['q'] = query;
    }
    if (category.isNotEmpty) {
      params['category'] = category;
    }
    final uri = Uri.parse('$apiBaseUrl/exercises/search')
        .replace(queryParameters: params);
    final resp = await http.get(uri, headers: _authHeaders());
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = json['data'] as Map<String, dynamic>?;
    final list = data?['exercises'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(ExerciseSummary.fromMap)
        .toList();
  }

  static Future<ExerciseDetail> getExerciseDetail(String id) async {
    final uri = Uri.parse('$apiBaseUrl/exercises/$id/detail');
    final resp = await http.get(uri, headers: _authHeaders());
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = json['data'] as Map<String, dynamic>?;
    final exercise =
        data?['exercise'] as Map<String, dynamic>? ?? <String, dynamic>{};
    return ExerciseDetail.fromMap(exercise);
  }

  static String? resolveImageUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    final trimmed = rawUrl.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final uri = Uri.parse(trimmed);
      if (uri.host == '0.0.0.0' || uri.host == 'localhost') {
        final hostUri = Uri.parse(apiHost);
        return uri
            .replace(
              scheme: hostUri.scheme,
              host: hostUri.host,
              port: hostUri.port,
            )
            .toString();
      }
      return trimmed;
    }
    return '$apiHost/static/exercise/$trimmed';
  }

  static void _throwIfFailed(http.Response resp) {
    if (resp.statusCode >= 200 && resp.statusCode < 300) return;
    try {
      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final message = json['message'] ?? json['error'] ?? resp.reasonPhrase;
      throw ApiException(resp.statusCode, '$message');
    } catch (_) {
      final fallbackBody = resp.body.isNotEmpty ? resp.body : '';
      throw ApiException(
        resp.statusCode,
        resp.reasonPhrase ?? 'request failed $fallbackBody',
      );
    }
  }
}
