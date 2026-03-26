import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/exercise.dart';
import '../models/nutrition.dart';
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
  static SignupData? _cachedUserProfile;
  static Future<SignupData?>? _profileRequest;
  static final Map<String, List<ExerciseSummary>> _exerciseSearchCache = {};
  static final Map<String, Future<List<ExerciseSummary>>> _exerciseSearchRequests =
      {};
  static final Map<String, ExerciseDetail> _exerciseDetailCache = {};
  static final Map<String, Future<ExerciseDetail>> _exerciseDetailRequests = {};

  static void setAuthToken(String token) {
    _token = token;
    _cachedUserProfile = null;
    _profileRequest = null;
    _exerciseSearchCache.clear();
    _exerciseSearchRequests.clear();
    _exerciseDetailCache.clear();
    _exerciseDetailRequests.clear();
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
      body: jsonEncode({'email': email, 'password': password}),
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

  static Future<String?> requestSignupOtp(SignupData signup) async {
    final uri = Uri.parse('$apiBaseUrl/signup/otp');
    final resp = await http.post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode(signup.toSignupOtpPayload()),
    );
    _throwIfFailed(resp);
    return _readResponseMessage(resp);
  }

  static Future<String?> verifySignupOtp({
    required String email,
    required String otp,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/signup/verify');
    final resp = await http.post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode({'email': email, 'otp': otp}),
    );
    _throwIfFailed(resp);
    return _readResponseMessage(resp);
  }

  static Future<String?> completeGoogleSignup(SignupData signup) async {
    final uri = Uri.parse('$apiHost/auth/google/signup');
    final resp = await http.post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode(signup.toGoogleSignupPayload()),
    );
    _throwIfFailed(resp);
    return _readResponseMessage(resp);
  }

  static Future<List<ExerciseSummary>> searchExercises({
    required String category,
    String query = '',
    int page = 1,
    int limit = 20,
  }) async {
    final normalizedCategory = category.trim();
    final normalizedQuery = query.trim();
    final cacheKey = [
      normalizedCategory.toLowerCase(),
      normalizedQuery.toLowerCase(),
      page,
      limit,
    ].join('|');
    final cached = _exerciseSearchCache[cacheKey];
    if (cached != null) return cached;
    final pending = _exerciseSearchRequests[cacheKey];
    if (pending != null) return pending;

    final request = _searchExercisesInternal(
      category: normalizedCategory,
      query: normalizedQuery,
      page: page,
      limit: limit,
    );
    _exerciseSearchRequests[cacheKey] = request;
    try {
      final exercises = await request;
      _exerciseSearchCache[cacheKey] = exercises;
      return exercises;
    } finally {
      if (identical(_exerciseSearchRequests[cacheKey], request)) {
        _exerciseSearchRequests.remove(cacheKey);
      }
    }
  }

  static Future<List<ExerciseSummary>> _searchExercisesInternal({
    required String category,
    required String query,
    required int page,
    required int limit,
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
    final uri = Uri.parse(
      '$apiBaseUrl/exercises/search',
    ).replace(queryParameters: params);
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
    final normalizedId = id.trim();
    final cached = _exerciseDetailCache[normalizedId];
    if (cached != null) return cached;
    final pending = _exerciseDetailRequests[normalizedId];
    if (pending != null) return pending;

    final request = _getExerciseDetailInternal(normalizedId);
    _exerciseDetailRequests[normalizedId] = request;
    try {
      final detail = await request;
      _exerciseDetailCache[normalizedId] = detail;
      return detail;
    } finally {
      if (identical(_exerciseDetailRequests[normalizedId], request)) {
        _exerciseDetailRequests.remove(normalizedId);
      }
    }
  }

  static Future<ExerciseDetail> _getExerciseDetailInternal(String id) async {
    final uri = Uri.parse('$apiBaseUrl/exercises/$id/detail');
    final resp = await http.get(uri, headers: _authHeaders());
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = json['data'] as Map<String, dynamic>?;
    final exercise =
        data?['exercise'] as Map<String, dynamic>? ?? <String, dynamic>{};
    return ExerciseDetail.fromMap(exercise);
  }

  static Future<void> createWorkout({
    required String title,
    required String description,
    required String difficulty,
    required String category,
    required int durationMin,
    required int caloriesBurned,
    required List<Map<String, dynamic>> exercises,
    bool published = false,
    String? imageUrl,
  }) async {
    final fallbackImage =
        'https://via.placeholder.com/800x600.png?text=Workout';
    final uri = Uri.parse('$apiBaseUrl/workout/create');
    final resp = await http.post(
      uri,
      headers: _authHeaders(),
      body: jsonEncode({
        'title': title,
        'description': description,
        'difficulty': difficulty,
        'category': category,
        'duration_min': durationMin,
        'calories_burned': caloriesBurned,
        'published': published,
        'exercises': exercises,
        'image_url': imageUrl?.isNotEmpty == true ? imageUrl : fallbackImage,
      }),
    );
    _throwIfFailed(resp);
  }

  static String? resolveImageUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    final trimmed = rawUrl.trim();

    // Some backend records contain a nested absolute URL inside a malformed
    // local path like `0.0.0.0:8080/static/exercise/https://...`.
    final nestedHttpsIndex = trimmed.indexOf('https://');
    if (nestedHttpsIndex > 0) {
      return trimmed.substring(nestedHttpsIndex);
    }
    final nestedHttpIndex = trimmed.indexOf('http://');
    if (nestedHttpIndex > 0) {
      final nested = trimmed.substring(nestedHttpIndex);
      final uri = Uri.tryParse(nested);
      if (uri != null) return nested;
    }

    // Normalize host-only URLs missing a scheme, e.g. `0.0.0.0:8080/foo.jpg`.
    if (trimmed.startsWith('0.0.0.0') || trimmed.startsWith('localhost')) {
      final hostUri = Uri.parse(apiHost);
      return '${hostUri.scheme}://$trimmed';
    }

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

  static Future<SignupData?> fetchUserProfile({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedUserProfile != null) {
      return _cachedUserProfile;
    }
    if (!forceRefresh && _profileRequest != null) {
      return _profileRequest!;
    }

    final request = _fetchUserProfileInternal();
    _profileRequest = request;
    try {
      final profile = await request;
      _cachedUserProfile = profile;
      return profile;
    } finally {
      if (identical(_profileRequest, request)) {
        _profileRequest = null;
      }
    }
  }

  static Future<SignupData?> _fetchUserProfileInternal() async {
    final uri = Uri.parse('$apiBaseUrl/user_info');
    final resp = await http.get(uri, headers: _authHeaders());
    if (resp.statusCode == 401) return null;
    _throwIfFailed(resp);
    final decoded = jsonDecode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid profile response');
    }
    final rawData = decoded['data'];
    final data = rawData is Map<String, dynamic> ? rawData : decoded;

    double? parseDouble(String key) {
      final v = data[key];
      if (v == null) return null;
      return double.tryParse(v.toString());
    }

    String? stringOrNull(dynamic value) {
      if (value == null) return null;
      final text = value.toString();
      return text.isEmpty ? null : text;
    }

    String? parseLocation() {
      final raw = data['location'];
      if (raw is Map) {
        final value = raw['String'] ?? raw['string'] ?? raw['value'];
        return stringOrNull(value);
      }
      return stringOrNull(raw);
    }

    DateTime? parseDate(dynamic raw) {
      if (raw == null) return null;
      if (raw is String) return DateTime.tryParse(raw);
      if (raw is Map) {
        final valid = raw['Valid'] ?? raw['valid'];
        if (valid is bool && !valid) return null;
        final value =
            raw['Time'] ??
            raw['time'] ??
            raw['value'] ??
            raw['String'] ??
            raw['string'];
        if (value is String) return DateTime.tryParse(value);
      }
      return null;
    }

    List<String> parseGoals() {
      final raw = data['goals'];
      if (raw is List) {
        return raw.map((e) => e.toString()).toList();
      }
      return const [];
    }

    return SignupData(
      email: data['email']?.toString() ?? '',
      password: '',
      firstName: data['first_name']?.toString(),
      lastName: data['last_name']?.toString(),
      gender: data['gender']?.toString(),
      dateOfBirth: data['date_of_birth'] != null
          ? DateTime.tryParse(data['date_of_birth'].toString())
          : null,
      heightCm: parseDouble('height_cm'),
      weightKg: parseDouble('weight_kg'),
      goals: parseGoals(),
      activeType: data['active_type']?.toString(),
      location: parseLocation(),
      createdAt: parseDate(data['created_at']),
      updatedAt: parseDate(data['updated_at']),
    );
  }

  static Future<List<ExerciseSummary>> fetchExercises({
    int page = 1,
    int limit = 10,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/exercises',
    ).replace(queryParameters: {'page': '$page', 'limit': '$limit'});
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

  static Future<NutritionPhotoAnalysis> analyzeFoodPhoto({
    required List<int> bytes,
    required String filename,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/nutrition/analyze_photo');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(_authHeadersWithoutContentType());
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );

    final streamed = await request.send();
    final resp = await http.Response.fromStream(streamed);
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body);
    if (json is! Map<String, dynamic>) {
      throw Exception('Invalid nutrition photo analysis response');
    }
    return NutritionPhotoAnalysis.fromMap(json);
  }

  static Future<DailyNutritionDiary> getDailyNutritionDiary({
    required DateTime date,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/nutrition/diary',
    ).replace(queryParameters: {'date': _formatDate(date)});
    final resp = await http.get(uri, headers: _authHeaders());
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body);
    if (json is! Map<String, dynamic>) {
      throw Exception('Invalid daily nutrition diary response');
    }
    return DailyNutritionDiary.fromMap(json);
  }

  static Future<NutritionLogEntry> logFood(
    ManualNutritionLogRequest request,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/nutrition/log_food');
    final resp = await http.post(
      uri,
      headers: _authHeaders(),
      body: jsonEncode(request.toMap()),
    );
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body);
    if (json is! Map<String, dynamic>) {
      throw Exception('Invalid nutrition log response');
    }
    return NutritionLogEntry.fromMap(json);
  }

  static Map<String, String> _authHeadersWithoutContentType() {
    final headers = <String, String>{};
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  static String _formatDate(DateTime value) {
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static String? _readResponseMessage(http.Response resp) {
    if (resp.body.isEmpty) return null;
    final decoded = jsonDecode(resp.body);
    if (decoded is! Map<String, dynamic>) return null;
    final message = decoded['message'];
    if (message is String && message.isNotEmpty) {
      return message;
    }
    return null;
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
