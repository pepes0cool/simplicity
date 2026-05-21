import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/challenge.dart';
import '../models/chat.dart';
import '../models/community.dart';
import '../models/exercise.dart';
import '../models/notification.dart';
import '../models/nutrition.dart';
import '../models/personalization_suggestion.dart';
import '../models/subscription.dart';
import '../models/signup_data.dart';
import '../models/user_settings.dart';
import '../models/workout.dart';
import '../models/workout_session.dart';
import '../models/ai_backend_plan.dart';
import '../models/body_metrics.dart';
import '../models/workout_tracking.dart';
import '../models/pro_application.dart';
import '../models/public_user_profile.dart';
import '../utils/api_config.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;
  final String? field;
  final bool? retryable;
  final String? requestId;
  final int? retryAfterSeconds;
  final DateTime? retryAfterAt;

  const ApiException(
    this.statusCode,
    this.message, {
    this.errorCode,
    this.field,
    this.retryable,
    this.requestId,
    this.retryAfterSeconds,
    this.retryAfterAt,
  });

  @override
  String toString() {
    final codePrefix = errorCode == null ? '' : '[$errorCode] ';
    return 'ApiException($statusCode): $codePrefix$message';
  }
}

class EmailAvailabilityResult {
  final bool isAvailable;
  final String? message;

  const EmailAvailabilityResult({required this.isAvailable, this.message});
}

class UploadUrlResult {
  final String uploadUrl;
  final String publicUrl;

  const UploadUrlResult({required this.uploadUrl, required this.publicUrl});
}

class AuthSessionResult {
  final String accessToken;
  final String refreshToken;

  const AuthSessionResult({
    required this.accessToken,
    required this.refreshToken,
  });
}

class StarterPlanResult {
  final int workoutId;
  final int mealPlanId;
  final String workoutPath;
  final String mealPlanPath;
  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final String rationale;

  const StarterPlanResult({
    required this.workoutId,
    required this.mealPlanId,
    required this.workoutPath,
    required this.mealPlanPath,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.rationale,
  });

  factory StarterPlanResult.fromMap(Map<String, dynamic> map) {
    final targets = map['targets'] as Map<String, dynamic>? ?? const {};
    return StarterPlanResult(
      workoutId: _starterIntValue(map['workout_id']),
      mealPlanId: _starterIntValue(map['meal_plan_id']),
      workoutPath: _starterStringValue(map['workout_path']),
      mealPlanPath: _starterStringValue(map['meal_plan_path']),
      calories: _starterIntValue(targets['calories']),
      proteinG: _starterIntValue(targets['protein_g']),
      carbsG: _starterIntValue(targets['carbs_g']),
      fatG: _starterIntValue(targets['fat_g']),
      rationale: _starterStringValue(map['rationale']),
    );
  }
}

int _starterIntValue(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

String _starterStringValue(dynamic value) => value?.toString() ?? '';

class ApiService {
  static const String _authAccessTokenKey = 'auth.access_token';
  static const String _authRefreshTokenKey = 'auth.refresh_token';
  static const String _authRememberMeKey = 'auth.remember_me';
  static final Map<String, String> _jsonHeaders = {
    'Content-Type': 'application/json',
  };
  static const Duration _requestTimeout = Duration(seconds: 12);
  static const Duration _uploadTimeout = Duration(seconds: 60);
  static String? _token;
  static String? _refreshToken;
  static String? _workoutToken;
  static bool _rememberSession = true;
  static Future<bool>? _refreshRequest;
  static SignupData? _cachedUserProfile;
  static Future<SignupData?>? _profileRequest;
  static UserSettings? _cachedUserSettings;
  static Future<UserSettings>? _settingsRequest;
  static final ValueNotifier<int> _profileVersion = ValueNotifier<int>(0);
  static final ValueNotifier<int> _nutritionVersion = ValueNotifier<int>(0);
  static final ValueNotifier<int> _workoutVersion = ValueNotifier<int>(0);
  static final Map<String, List<ExerciseSummary>> _exerciseSearchCache = {};
  static final Map<String, Future<List<ExerciseSummary>>>
  _exerciseSearchRequests = {};
  static String? lastExerciseSearchSource;
  static String? lastExerciseSearchIndexStatus;
  static final Map<String, ExerciseDetail> _exerciseDetailCache = {};
  static final Map<String, Future<ExerciseDetail>> _exerciseDetailRequests = {};
  static final Map<String, List<FoodSearchItem>> _foodSearchCache = {};
  static final Map<String, Future<List<FoodSearchItem>>> _foodSearchRequests =
      {};
  static final Map<String, List<WorkoutSummary>> _workoutListCache = {};
  static final Map<String, Future<List<WorkoutSummary>>> _workoutListRequests =
      {};
  static final Map<int, WorkoutDetail> _workoutDetailCache = {};
  static final Map<int, Future<WorkoutDetail>> _workoutDetailRequests = {};
  static final Map<String, List<NutritionMealPlan>> _mealPlanListCache = {};
  static final Map<String, Future<List<NutritionMealPlan>>>
  _mealPlanListRequests = {};
  static final Map<int, NutritionMealPlan> _mealPlanDetailCache = {};
  static final Map<int, Future<NutritionMealPlan>> _mealPlanDetailRequests = {};
  // AI backend plan caches
  static AiBackendPlan? _currentAiPlanCache;
  static Future<AiBackendPlan?>? _currentAiPlanRequest;
  static List<AiPlanSummary>? _aiPlanListCache;
  static Future<List<AiPlanSummary>>? _aiPlanListRequest;
  static final Map<int, AiBackendPlan> _aiPlanCalendarCache = {};
  static final Map<int, Future<AiBackendPlan>> _aiPlanCalendarRequests = {};
  static List<SubscriptionPlan>? _subscriptionPlansCache;
  static Future<List<SubscriptionPlan>>? _subscriptionPlansRequest;
  static EntitlementsSnapshot? _entitlementsCache;
  static Future<EntitlementsSnapshot>? _entitlementsRequest;

  // Community / chat stale-while-revalidate (SWR) caches.
  // These are TTL-bounded so stale connection status is never trusted long.
  static final _SWREntry<CommunityPage<ForumItem>> _forumListSWR = _SWREntry(
    const Duration(minutes: 5),
  );
  static final _SWRCache<int, CommunityPage<ForumPostItem>> _forumPostsSWR =
      _SWRCache(const Duration(minutes: 2));
  static final _SWRCache<String, CommunityPage<NearbyUser>> _nearbySWR =
      _SWRCache(const Duration(seconds: 45));
  static final _SWRCache<int, List<ChatMessage>> _chatMessagesSWR = _SWRCache(
    const Duration(seconds: 60),
  );
  static const Map<String, String> _errorCodeMessageOverrides = {
    'AUTH_ACCESS_TOKEN_MISSING': 'Please sign in to continue.',
    'AUTH_ACCESS_TOKEN_INVALID':
        'Your session is invalid. Please sign in again.',
    'AUTH_ACCESS_TOKEN_EXPIRED':
        'Your session has expired. Please sign in again.',
    'BAD_REQUEST': 'Your request is invalid. Please review and try again.',
    'FORBIDDEN': 'You do not have permission to do that action.',
    'RESOURCE_NOT_FOUND': 'The requested resource was not found.',
    'FORUM_NOT_FOUND': 'Forum was not found.',
    'POST_NOT_FOUND': 'Post was not found.',
    'COMMENT_NOT_FOUND': 'Comment was not found.',
    'NEARBY_LOCATION_REQUIRED':
        'Nearby requires your location. Update your location in profile settings and try again.',
    'NEARBY_INVALID_ROLE': 'Selected role filter is invalid.',
    'CHALLENGE_NOT_FOUND': 'Challenge was not found.',
    'CHALLENGE_INACTIVE': 'Challenge is inactive.',
    'CHALLENGE_NOT_STARTED': 'Challenge has not started yet.',
    'CHALLENGE_ENDED': 'Challenge has already ended.',
    'CHALLENGE_JOIN_REQUIRED': 'Join this challenge before checking in.',
  };

  static String friendlyError(Object error) {
    if (error is ApiException) return error.message;
    final message = error.toString().trim();
    return message.isEmpty
        ? 'Something went wrong. Please try again.'
        : message;
  }

  static void setAuthToken(String token, {String? refreshToken}) {
    setAuthSession(
      accessToken: token,
      refreshToken: refreshToken,
      rememberSession: _rememberSession,
    );
  }

  static void setAuthSession({
    required String accessToken,
    String? refreshToken,
    bool clearCaches = true,
    bool rememberSession = true,
  }) {
    _token = accessToken;
    _rememberSession = rememberSession;
    if (refreshToken != null) {
      _refreshToken = refreshToken;
    }
    if (clearCaches) {
      _clearDataCaches();
    }
    unawaited(_persistAuthSession());
  }

  static void clearAuthSession({bool clearCaches = true}) {
    _token = null;
    _refreshToken = null;
    _workoutToken = null;
    _refreshRequest = null;
    _rememberSession = true;
    if (clearCaches) {
      _clearDataCaches();
    }
    unawaited(_clearPersistedAuthSession());
  }

  static Future<bool> initializeAuthSession() async {
    final prefs = await SharedPreferences.getInstance();
    final rememberSession = prefs.getBool(_authRememberMeKey) ?? true;
    final accessToken = prefs.getString(_authAccessTokenKey);
    final refreshToken = prefs.getString(_authRefreshTokenKey);

    _rememberSession = rememberSession;

    if (accessToken == null || accessToken.isEmpty) {
      if ((refreshToken == null || refreshToken.isEmpty) || !rememberSession) {
        await _clearPersistedAuthSession();
        return false;
      }
    }

    if (!rememberSession) {
      await _clearPersistedAuthSession();
      return false;
    }

    _token = accessToken;
    _refreshToken = refreshToken;

    final canRefresh = _refreshToken != null && _refreshToken!.isNotEmpty;

    if (canRefresh) {
      try {
        final refreshed = await _refreshAccessTokenIfPossible();
        if (refreshed && _token != null && _token!.isNotEmpty) {
          return true;
        }
      } catch (_) {
        clearAuthSession(clearCaches: false);
        return false;
      }
    }

    return _token != null && _token!.isNotEmpty;
  }

  static Future<void> _persistAuthSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_authRememberMeKey, _rememberSession);

    if (!_rememberSession) {
      await prefs.remove(_authAccessTokenKey);
      await prefs.remove(_authRefreshTokenKey);
      return;
    }

    if (_token != null && _token!.isNotEmpty) {
      await prefs.setString(_authAccessTokenKey, _token!);
    } else {
      await prefs.remove(_authAccessTokenKey);
    }

    if (_refreshToken != null && _refreshToken!.isNotEmpty) {
      await prefs.setString(_authRefreshTokenKey, _refreshToken!);
    } else {
      await prefs.remove(_authRefreshTokenKey);
    }
  }

  static Future<void> _clearPersistedAuthSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_authAccessTokenKey);
    await prefs.remove(_authRefreshTokenKey);
    await prefs.remove(_authRememberMeKey);
  }

  static void _clearDataCaches() {
    _cachedUserProfile = null;
    _profileRequest = null;
    _exerciseSearchCache.clear();
    _exerciseSearchRequests.clear();
    _exerciseDetailCache.clear();
    _exerciseDetailRequests.clear();
    _foodSearchCache.clear();
    _foodSearchRequests.clear();
    _workoutListCache.clear();
    _workoutListRequests.clear();
    _workoutDetailCache.clear();
    _workoutDetailRequests.clear();
    _mealPlanListCache.clear();
    _mealPlanListRequests.clear();
    _mealPlanDetailCache.clear();
    _mealPlanDetailRequests.clear();
    _invalidateAiPlanCaches();
    _invalidateSubscriptionCaches();
    _forumListSWR.clear();
    _forumPostsSWR.clear();
    _nearbySWR.clear();
    _chatMessagesSWR.clear();
    _notifyProfileChanged();
    _notifyNutritionChanged();
    _notifyWorkoutChanged();
  }

  static ValueListenable<int> get profileChanges => _profileVersion;
  static ValueListenable<int> get nutritionChanges => _nutritionVersion;
  static ValueListenable<int> get workoutChanges => _workoutVersion;
  static SignupData? get cachedUserProfile => _cachedUserProfile;

  static void _invalidateSubscriptionCaches() {
    _subscriptionPlansCache = null;
    _subscriptionPlansRequest = null;
    _entitlementsCache = null;
    _entitlementsRequest = null;
  }

  // SWR cache reads — used by screens to show stale data while fetching fresh.
  static CommunityPage<ForumItem>? get cachedForumList => _forumListSWR.value;
  static CommunityPage<ForumPostItem>? cachedForumPosts(int forumId) =>
      _forumPostsSWR.get(forumId);
  static CommunityPage<NearbyUser>? cachedNearby(String key) =>
      _nearbySWR.get(key);
  static List<ChatMessage>? cachedChatMessages(int convId) =>
      _chatMessagesSWR.get(convId);

  // Canonical key used by both findNearbyUsers and the screen.
  static String nearbyUsersCacheKey({
    required int radiusMeters,
    String? role,
  }) => '${radiusMeters}_${role ?? ''}';

  static void _notifyProfileChanged() {
    _profileVersion.value++;
  }

  static void _notifyNutritionChanged() {
    _nutritionVersion.value++;
  }

  static void _notifyWorkoutChanged() {
    _workoutVersion.value++;
  }

  static Map<String, String> _authHeaders() {
    final headers = Map<String, String>.from(_jsonHeaders);
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  static String _networkErrorMessage(Uri _, {bool timedOut = false}) {
    if (timedOut) {
      return 'The request timed out. Please try again.';
    }
    return 'Unable to connect right now. Check your internet connection and try again.';
  }

  static Future<T> _runRequest<T>(Uri uri, Future<T> Function() request) async {
    try {
      return await request().timeout(_requestTimeout);
    } on TimeoutException {
      throw ApiException(
        503,
        _networkErrorMessage(uri, timedOut: true),
        errorCode: 'NETWORK_TIMEOUT',
        retryable: true,
      );
    } on SocketException {
      throw ApiException(
        503,
        _networkErrorMessage(uri),
        errorCode: 'SERVICE_UNAVAILABLE',
        retryable: true,
      );
    } on http.ClientException catch (error) {
      final message = error.message.trim();
      throw ApiException(
        503,
        message.isEmpty
            ? _networkErrorMessage(uri)
            : '${_networkErrorMessage(uri)} Details: $message',
        errorCode: 'SERVICE_UNAVAILABLE',
        retryable: true,
      );
    }
  }

  static Future<http.Response> _get(
    Uri uri, {
    required Map<String, String> headers,
  }) => _runRequest(uri, () => http.get(uri, headers: headers));

  static Future<http.Response> _post(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  }) => _runRequest(uri, () => http.post(uri, headers: headers, body: body));

  static Future<http.Response> _put(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  }) => _runRequest(uri, () => http.put(uri, headers: headers, body: body));

  static Future<http.Response> _delete(
    Uri uri, {
    required Map<String, String> headers,
    String? body,
  }) => _runRequest(uri, () async {
    final request = http.Request('DELETE', uri);
    request.headers.addAll(headers);
    if (body != null) {
      request.body = body;
    }
    final streamed = await request.send();
    return http.Response.fromStream(streamed);
  });

  static Future<http.Response> _sendMultipart(
    http.MultipartRequest request,
  ) async {
    final streamed = await _runRequest(request.url, () => request.send());
    return _runRequest(request.url, () => http.Response.fromStream(streamed));
  }

  static Future<String?> requestPasswordResetOtp({
    required String email,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/password/forgot');
    final resp = await _post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode({'email': email.trim()}),
    );
    _throwIfFailed(resp);
    return _readResponseMessage(resp);
  }

  static Future<String?> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/password/reset');
    final resp = await _post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode({
        'email': email.trim(),
        'otp': otp.trim(),
        'new_password': newPassword,
      }),
    );
    _throwIfFailed(resp);
    return _readResponseMessage(resp);
  }

  static Future<String> login({
    required String email,
    required String password,
    bool rememberSession = true,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/login');
    final resp = await _post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode({'email': email, 'password': password}),
    );
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = json['data'] as Map<String, dynamic>?;
    final token = data?['token'] as String?;
    final refreshToken = data?['refresh_token'] as String?;
    if (token == null || token.isEmpty) {
      throw const ApiException(
        500,
        'Unable to sign in right now. Please try again.',
        errorCode: 'INTERNAL_SERVER_ERROR',
        retryable: true,
      );
    }
    setAuthSession(
      accessToken: token,
      refreshToken: refreshToken,
      rememberSession: rememberSession,
    );
    return token;
  }

  static Future<String?> logout() async {
    final currentRefreshToken = _refreshToken;
    try {
      if (currentRefreshToken == null || currentRefreshToken.isEmpty) {
        return null;
      }
      final uri = Uri.parse('$apiBaseUrl/logout');
      final resp = await _postAuthorized(
        uri,
        body: jsonEncode({'refresh_token': currentRefreshToken}),
      );
      if (resp.statusCode == 401) {
        return null;
      }
      _throwIfFailed(resp);
      return _readResponseMessage(resp);
    } finally {
      clearAuthSession();
    }
  }

  static Future<String?> deleteUser(int userId) async {
    final uri = Uri.parse('$apiBaseUrl/user/$userId');
    final resp = await _sendAuthorized(
      (headers) => _delete(uri, headers: headers),
      uri: uri,
    );
    _throwIfFailed(resp);
    clearAuthSession();
    return _readResponseMessage(resp);
  }

  static Future<String> refreshSession() async {
    final refreshed = await _refreshAccessTokenIfPossible();
    if (!refreshed || _token == null || _token!.isEmpty) {
      throw const ApiException(401, 'Session expired. Please sign in again.');
    }
    return _token!;
  }

  static Future<EmailAvailabilityResult> checkEmailAvailability(
    String email,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/checkemail');
    final resp = await _post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode({'email': email.trim()}),
    );

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return EmailAvailabilityResult(
        isAvailable: true,
        message: _readResponseMessage(resp),
      );
    }

    if (resp.statusCode == 409) {
      final payload = _tryDecodeMap(resp.body);
      return EmailAvailabilityResult(
        isAvailable: false,
        message: payload?['message']?.toString(),
      );
    }

    _throwIfFailed(resp);
    throw const ApiException(500, 'Email availability request failed.');
  }

  static Future<String?> registerNotificationDeviceToken({
    required String platform,
    required String pushToken,
    String? deviceId,
    String? appVersion,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/notifications/devices');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({
        'platform': platform,
        'push_token': pushToken,
        if (deviceId != null && deviceId.trim().isNotEmpty)
          'device_id': deviceId.trim(),
        if (appVersion != null && appVersion.trim().isNotEmpty)
          'app_version': appVersion.trim(),
      }),
    );
    _throwIfFailed(resp);
    return _readResponseMessage(resp);
  }

  static Future<String?> deactivateNotificationDeviceToken({
    required String pushToken,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/notifications/devices');
    final resp = await _sendAuthorized(
      (headers) => _delete(
        uri,
        headers: headers,
        body: jsonEncode({'push_token': pushToken}),
      ),
      uri: uri,
    );
    _throwIfFailed(resp);
    return _readResponseMessage(resp);
  }

  static Future<AppNotificationInboxPage> listNotifications({
    int page = 1,
    int pageSize = 20,
    bool unreadOnly = false,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/notifications').replace(
      queryParameters: {
        'page': '$page',
        'page_size': '$pageSize',
        'unread_only': '$unreadOnly',
      },
    );
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);

    final json = _tryDecodeMap(resp.body);
    final data = json?['data'];
    if (data is! Map<String, dynamic>) {
      return const AppNotificationInboxPage.empty();
    }
    return AppNotificationInboxPage.fromDataMap(data);
  }

  static Future<int> getUnreadNotificationCount() async {
    final uri = Uri.parse('$apiBaseUrl/notifications/unread_count');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);

    final json = _tryDecodeMap(resp.body);
    final data = json?['data'];
    if (data is! Map<String, dynamic>) return 0;
    return _tryParseInt(data['unread_count']) ?? 0;
  }

  static Future<AppNotificationItem?> markNotificationRead(
    int notificationId,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/notifications/$notificationId/read');
    final resp = await _postAuthorized(uri, body: '{}');
    _throwIfFailed(resp);

    final json = _tryDecodeMap(resp.body);
    final data = json?['data'];
    if (data is! Map<String, dynamic>) return null;
    final rawNotification = data['notification'];
    if (rawNotification is! Map<String, dynamic>) return null;
    return AppNotificationItem.fromMap(rawNotification);
  }

  static Future<int> markNotificationsRead(List<int> notificationIds) async {
    final uri = Uri.parse('$apiBaseUrl/notifications/read');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({'notification_ids': notificationIds}),
    );
    _throwIfFailed(resp);

    final json = _tryDecodeMap(resp.body);
    final data = json?['data'];
    if (data is! Map<String, dynamic>) return 0;
    return _tryParseInt(data['updated_count']) ?? 0;
  }

  static Future<int> markAllNotificationsRead() async {
    final uri = Uri.parse('$apiBaseUrl/notifications/read_all');
    final resp = await _postAuthorized(uri, body: '{}');
    _throwIfFailed(resp);

    final json = _tryDecodeMap(resp.body);
    final data = json?['data'];
    if (data is! Map<String, dynamic>) return 0;
    return _tryParseInt(data['updated_count']) ?? 0;
  }

  static Future<String?> updateUserProfile({
    required SignupData profile,
    double? latitude,
    double? longitude,
    String? profilePictureUrl,
  }) async {
    final userId = profile.id;
    if (userId == null) {
      throw const ApiException(
        400,
        'Missing user id. Fetch the current profile before updating it.',
      );
    }

    final uri = Uri.parse('$apiBaseUrl/user/update/$userId');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode(
        profile.toProfileUpdatePayload(
          latitude: latitude,
          longitude: longitude,
          profilePictureUrl: profilePictureUrl,
        ),
      ),
    );
    _throwIfFailed(resp);
    _cachedUserProfile = null;
    _profileRequest = null;
    return _readResponseMessage(resp);
  }

  static Future<UploadUrlResult> requestUploadUrl({
    required String filename,
    required String fileType,
    String uploadType = 'avatar',
  }) async {
    final uri = Uri.parse('$apiBaseUrl/get_upload_url').replace(
      queryParameters: {
        'filename': filename,
        'file_type': fileType,
        'upload_type': uploadType,
      },
    );
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);

    final payload = _tryDecodeMap(resp.body);
    final uploadUrl = payload?['upload_url']?.toString();
    final publicUrl = payload?['public_url']?.toString();
    if (uploadUrl == null ||
        uploadUrl.isEmpty ||
        publicUrl == null ||
        publicUrl.isEmpty) {
      throw const ApiException(500, 'Invalid upload URL response.');
    }
    return UploadUrlResult(uploadUrl: uploadUrl, publicUrl: publicUrl);
  }

  static Future<void> uploadBinary({
    required String uploadUrl,
    required List<int> bytes,
    required String fileType,
  }) async {
    final uri = Uri.parse(uploadUrl);
    late http.Response resp;
    try {
      resp = await http
          .put(uri, headers: {'Content-Type': fileType}, body: bytes)
          .timeout(_uploadTimeout);
    } on TimeoutException {
      throw ApiException(
        408,
        'Upload timed out for $uri. The presigned upload host did not respond within ${_uploadTimeout.inSeconds} seconds.',
      );
    } on SocketException {
      throw ApiException(
        503,
        'Upload failed for $uri. The device could not reach the presigned upload host.',
      );
    } on http.ClientException catch (error) {
      final message = error.message.trim();
      throw ApiException(
        503,
        message.isEmpty
            ? 'Upload failed for $uri.'
            : 'Upload failed for $uri. Details: $message',
      );
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw ApiException(
        resp.statusCode,
        _readResponseMessage(resp) ?? 'Upload failed.',
      );
    }
  }

  static Future<String?> requestSignupOtp(SignupData signup) async {
    final uri = Uri.parse('$apiBaseUrl/signup/otp');
    final resp = await _post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode(signup.toSignupOtpPayload()),
    );
    _throwIfFailed(resp);
    return _readResponseMessage(resp);
  }

  static Future<String?> requestGoogleSignupOtp(SignupData signup) async {
    final uri = Uri.parse('$apiHost/auth/google/signup/otp');
    final resp = await _post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode(signup.toGoogleSignupPayload()),
    );
    _throwIfFailed(resp);
    return _readResponseMessage(resp);
  }

  static Future<String?> verifySignupOtp({
    required String email,
    required String otp,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/signup/verify');
    final resp = await _post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode({'email': email, 'otp': otp}),
    );
    _throwIfFailed(resp);
    return _readResponseMessage(resp);
  }

  static Future<AuthSessionResult> verifyGoogleSignupOtp({
    required String signupToken,
    required String otp,
  }) async {
    final uri = Uri.parse('$apiHost/auth/google/signup/verify');
    final resp = await _post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode({'signup_token': signupToken, 'otp': otp}),
    );
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = json['data'] as Map<String, dynamic>?;
    final token = data?['token'] as String?;
    final refreshToken = data?['refresh_token'] as String?;
    if (token == null ||
        token.isEmpty ||
        refreshToken == null ||
        refreshToken.isEmpty) {
      throw const ApiException(
        500,
        'Unable to sign in with Google right now. Please try again.',
        errorCode: 'INTERNAL_SERVER_ERROR',
        retryable: true,
      );
    }
    return AuthSessionResult(accessToken: token, refreshToken: refreshToken);
  }

  static Future<AuthSessionResult> completeGoogleSignup(
    SignupData signup,
  ) async {
    final uri = Uri.parse('$apiHost/auth/google/signup');
    final resp = await _post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode(signup.toGoogleSignupPayload()),
    );
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = json['data'] as Map<String, dynamic>?;
    final token = data?['token'] as String?;
    final refreshToken = data?['refresh_token'] as String?;
    if (token == null ||
        token.isEmpty ||
        refreshToken == null ||
        refreshToken.isEmpty) {
      throw const ApiException(
        500,
        'Unable to sign in with Google right now. Please try again.',
        errorCode: 'INTERNAL_SERVER_ERROR',
        retryable: true,
      );
    }
    return AuthSessionResult(accessToken: token, refreshToken: refreshToken);
  }

  static Future<List<ExerciseSummary>> searchExercises({
    required String category,
    String query = '',
    String? equipment,
    String? difficulty,
    String? muscle,
    int page = 1,
    int limit = 20,
  }) async {
    final normalizedCategory = category.trim();
    final normalizedQuery = query.trim();
    final normalizedEquipment = equipment?.trim() ?? '';
    final normalizedDifficulty = difficulty?.trim() ?? '';
    final normalizedMuscle = muscle?.trim() ?? '';
    final cacheKey = [
      normalizedCategory.toLowerCase(),
      normalizedQuery.toLowerCase(),
      normalizedEquipment.toLowerCase(),
      normalizedDifficulty.toLowerCase(),
      normalizedMuscle.toLowerCase(),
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
      equipment: normalizedEquipment,
      difficulty: normalizedDifficulty,
      muscle: normalizedMuscle,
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
    required String equipment,
    required String difficulty,
    required String muscle,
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
    if (equipment.isNotEmpty) {
      params['equipment'] = equipment;
    }
    if (difficulty.isNotEmpty) {
      params['difficulty'] = difficulty;
    }
    if (muscle.isNotEmpty) {
      params['muscle'] = muscle;
    }
    final uri = Uri.parse(
      '$apiBaseUrl/exercises/search',
    ).replace(queryParameters: params);
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = json['data'] as Map<String, dynamic>?;
    lastExerciseSearchSource = data?['source']?.toString();
    lastExerciseSearchIndexStatus = data?['index_status']?.toString();
    final list = data?['exercises'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(ExerciseSummary.fromMap)
        .toList();
  }

  static Future<List<FoodSearchItem>> searchFoods({
    String query = '',
    String category = '',
    int page = 1,
    int limit = 20,
  }) async {
    final normalizedQuery = query.trim();
    final normalizedCategory = category.trim();
    final cacheKey = [
      normalizedQuery.toLowerCase(),
      normalizedCategory.toLowerCase(),
      page,
      limit,
    ].join('|');
    final cached = _foodSearchCache[cacheKey];
    if (cached != null) return cached;
    final pending = _foodSearchRequests[cacheKey];
    if (pending != null) return pending;

    final request = _searchFoodsInternal(
      query: normalizedQuery,
      category: normalizedCategory,
      page: page,
      limit: limit,
    );
    _foodSearchRequests[cacheKey] = request;
    try {
      final foods = await request;
      _foodSearchCache[cacheKey] = foods;
      return foods;
    } finally {
      if (identical(_foodSearchRequests[cacheKey], request)) {
        _foodSearchRequests.remove(cacheKey);
      }
    }
  }

  static Future<List<FoodSearchItem>> _searchFoodsInternal({
    required String query,
    required String category,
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
      '$apiBaseUrl/foods/search',
    ).replace(queryParameters: params);
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = json['data'] as Map<String, dynamic>?;
    final list = data?['foods'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(FoodSearchItem.fromMap)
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
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = json['data'] as Map<String, dynamic>?;
    final exercise =
        data?['exercise'] as Map<String, dynamic>? ?? <String, dynamic>{};
    return ExerciseDetail.fromMap(exercise);
  }

  static Future<List<WorkoutSummary>> getWorkouts({
    int page = 1,
    int pageSize = 10,
    bool isPublished = true,
    String sortBy = 'newest',
    String? difficulty,
    String? category,
    int? minCalories,
    int? maxCalories,
    int? createdFor,
  }) async {
    final cacheKey = [
      page,
      pageSize,
      isPublished,
      sortBy,
      difficulty ?? '',
      category ?? '',
      minCalories?.toString() ?? '',
      maxCalories?.toString() ?? '',
      createdFor?.toString() ?? '',
    ].join('|');
    final cached = _workoutListCache[cacheKey];
    if (cached != null) return cached;
    final pending = _workoutListRequests[cacheKey];
    if (pending != null) return pending;

    final request = _getWorkoutsInternal(
      page: page,
      pageSize: pageSize,
      isPublished: isPublished,
      sortBy: sortBy,
      difficulty: difficulty,
      category: category,
      minCalories: minCalories,
      maxCalories: maxCalories,
      createdFor: createdFor,
    );
    _workoutListRequests[cacheKey] = request;
    try {
      final workouts = await request;
      _workoutListCache[cacheKey] = workouts;
      return workouts;
    } finally {
      if (identical(_workoutListRequests[cacheKey], request)) {
        _workoutListRequests.remove(cacheKey);
      }
    }
  }

  static Future<List<WorkoutSummary>> _getWorkoutsInternal({
    required int page,
    required int pageSize,
    required bool isPublished,
    required String sortBy,
    String? difficulty,
    String? category,
    int? minCalories,
    int? maxCalories,
    int? createdFor,
  }) async {
    final params = <String, String>{
      'page_id': page.toString(),
      'page_size': pageSize.toString(),
      'is_published': isPublished.toString(),
      'sort_by': sortBy,
    };
    if (difficulty != null && difficulty.isNotEmpty) {
      params['difficulty'] = difficulty;
    }
    if (category != null && category.isNotEmpty) {
      params['category'] = category;
    }
    if (minCalories != null) {
      params['min_calories'] = minCalories.toString();
    }
    if (maxCalories != null) {
      params['max_calories'] = maxCalories.toString();
    }
    if (createdFor != null) {
      params['created_for'] = createdFor.toString();
    }

    final uri = Uri.parse(
      '$apiBaseUrl/workout',
    ).replace(queryParameters: params);
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);

    final decoded = jsonDecode(resp.body);
    final list = decoded is List
        ? decoded
        : (decoded is Map<String, dynamic>
              ? decoded['workouts'] as List?
              : null);
    return (list ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(WorkoutSummary.fromMap)
        .toList();
  }

  static Future<WorkoutDetail> getWorkoutDetail(int id) async {
    final cached = _workoutDetailCache[id];
    if (cached != null) return cached;
    final pending = _workoutDetailRequests[id];
    if (pending != null) return pending;

    final request = _getWorkoutDetailInternal(id);
    _workoutDetailRequests[id] = request;
    try {
      final workout = await request;
      _workoutDetailCache[id] = workout;
      return workout;
    } finally {
      if (identical(_workoutDetailRequests[id], request)) {
        _workoutDetailRequests.remove(id);
      }
    }
  }

  static Future<WorkoutDetail> _getWorkoutDetailInternal(int id) async {
    final uri = Uri.parse('$apiBaseUrl/workout/$id');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);

    final decoded = jsonDecode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw const ApiException(500, 'Invalid workout detail response.');
    }
    return WorkoutDetail.fromMap(decoded);
  }

  static Future<StartWorkoutSessionResult> startWorkoutSession(
    int workoutId,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/session/start');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({'workout_id': workoutId}),
    );

    if (resp.statusCode == 409) {
      final decoded = _tryDecodeMap(resp.body);
      return StartWorkoutSessionResult(
        started: false,
        activeSessionId: _tryParseInt(decoded?['active_session_id']),
        message:
            decoded?['error']?.toString() ??
            decoded?['message']?.toString() ??
            'You already have an active session.',
      );
    }

    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final session = decoded?['session'];
    final sessionMap = session is Map<String, dynamic> ? session : null;
    return StartWorkoutSessionResult(
      started: true,
      sessionId: _tryParseInt(sessionMap?['id']),
    );
  }

  static Future<WorkoutActiveSession> getActiveWorkoutSession() async {
    final uri = Uri.parse('$apiBaseUrl/session/me');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);

    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid active session response.');
    }
    return WorkoutActiveSession.fromMap(decoded);
  }

  static Future<LogWorkoutSetResult> logWorkoutSet({
    required int sessionId,
    required double weightKg,
    required int repsCompleted,
    required int timeTakenSeconds,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/workout/logs');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({
        'session_id': sessionId,
        'weight_kg': weightKg,
        'reps_completed': repsCompleted,
        'time_taken_seconds': timeTakenSeconds,
      }),
    );
    _throwIfFailed(resp);

    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid log set response.');
    }
    return LogWorkoutSetResult.fromMap(decoded);
  }

  static Future<void> finishWorkoutSession(int sessionId) async {
    final uri = Uri.parse('$apiBaseUrl/sessions/$sessionId/finish');
    final resp = await _postAuthorized(uri, body: '{}');
    _throwIfFailed(resp);
  }

  static Future<WorkoutSessionSummary> getWorkoutSessionSummary(
    int sessionId,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/session/$sessionId/summary');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);

    final decoded = _tryDecodeMap(resp.body);
    final data = decoded?['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(500, 'Invalid workout summary response.');
    }
    return WorkoutSessionSummary.fromMap(data);
  }

  static Future<List<WorkoutHistoryItem>> getWorkoutHistory() async {
    final uri = Uri.parse('$apiBaseUrl/workout/history');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);

    final decoded = jsonDecode(resp.body);
    if (decoded == null) {
      return const [];
    }
    final list = _extractWorkoutHistoryList(decoded);
    if (list == null) {
      throw const ApiException(500, 'Invalid workout history response.');
    }
    return list
        .whereType<Map<String, dynamic>>()
        .map(WorkoutHistoryItem.fromMap)
        .toList();
  }

  static Future<WorkoutHistoryDetail> getWorkoutHistoryDetail(
    int sessionId,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/workout/history/$sessionId');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);

    final decoded = _tryDecodeMap(resp.body);
    final payload = _extractWorkoutHistoryDetailPayload(decoded);
    if (payload == null) {
      throw const ApiException(500, 'Invalid workout history detail response.');
    }
    return WorkoutHistoryDetail.fromMap(payload);
  }

  static Future<WorkoutSummary> createWorkout({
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
    final uri = Uri.parse('$apiBaseUrl/workout/create');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({
        'title': title,
        'description': description,
        'difficulty': difficulty,
        'category': category,
        'duration_min': durationMin,
        'calories_burned': caloriesBurned,
        'published': published,
        'exercises': exercises,
        'image_url': imageUrl?.trim() ?? '',
      }),
    );
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid create workout response.');
    }
    final workout = WorkoutSummary.fromMap(decoded);
    _invalidateWorkoutCaches(workoutId: workout.id);
    return workout;
  }

  static Future<StarterPlanResult> generateStarterPlan({
    int? daysPerWeek,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/recommendations/starter-plan');
    final body = <String, dynamic>{};
    if (daysPerWeek != null) {
      body['days_per_week'] = daysPerWeek;
    }
    final resp = await _postAuthorized(uri, body: jsonEncode(body));
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = decoded?['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(500, 'Invalid starter plan response.');
    }
    _workoutListCache.clear();
    _mealPlanListCache.clear();
    _mealPlanDetailCache.clear();
    _notifyWorkoutChanged();
    _notifyNutritionChanged();
    return StarterPlanResult.fromMap(data);
  }

  static Future<String?> updateWorkoutImage({
    required int workoutId,
    required String imageUrl,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/workout/$workoutId/image');
    final resp = await _putAuthorized(
      uri,
      body: jsonEncode({'image_url': imageUrl}),
    );
    _throwIfFailed(resp);
    _invalidateWorkoutCaches(workoutId: workoutId);
    return _readResponseMessage(resp);
  }

  static Future<String?> deleteWorkoutExercise({
    required int workoutId,
    required int workoutExerciseId,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/workout/$workoutId/exercises/$workoutExerciseId',
    );
    final resp = await _deleteAuthorized(uri);
    _throwIfFailed(resp);
    _invalidateWorkoutCaches(workoutId: workoutId);
    return _readResponseMessage(resp);
  }

  static Future<String?> deleteWorkout(int workoutId) async {
    final uri = Uri.parse('$apiBaseUrl/workout/$workoutId');
    final resp = await _deleteAuthorized(uri);
    _throwIfFailed(resp);
    _invalidateWorkoutCaches(workoutId: workoutId);
    return _readResponseMessage(resp);
  }

  static const _defaultFoodImageHost = 'https://simplicityfitness.site';
  static const _defaultExerciseImageHost = 'https://simplicityfitness.site';

  static String? resolveExerciseImageUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    final trimmed = rawUrl.trim();

    final normalized = _resolveKnownImageUrl(trimmed);
    if (normalized != null) {
      return _proxyExerciseImageUrlIfNeeded(normalized);
    }

    final normalizedPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    if (normalizedPath.startsWith('/static/exercises/')) {
      return _proxyExerciseImageUrl(
        '$_defaultExerciseImageHost$normalizedPath',
      );
    }

    return '$apiHost/static/exercise/$trimmed';
  }

  static String? resolveFoodImageUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    final trimmed = rawUrl.trim();

    final normalized = _resolveKnownImageUrl(trimmed);
    if (normalized != null) {
      return _proxyFoodImageUrlIfNeeded(normalized);
    }

    final normalizedPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    if (normalizedPath.startsWith('/static/food/')) {
      return _proxyFoodImageUrl('$_defaultFoodImageHost$normalizedPath');
    }

    return null;
  }

  static String? resolveImageUrl(String? rawUrl) {
    return resolveExerciseImageUrl(rawUrl);
  }

  static String? resolveWorkoutImageUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    final trimmed = rawUrl.trim();
    if (_isExternalPlaceholderUrl(trimmed)) return null;

    final normalized = _resolveKnownImageUrl(trimmed);
    if (normalized != null) {
      if (_isExternalPlaceholderUrl(normalized)) return null;
      return normalized;
    }

    final normalizedPath = trimmed.startsWith('/')
        ? trimmed.substring(1)
        : trimmed;
    return '$apiHost/$normalizedPath';
  }

  static bool _isExternalPlaceholderUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null && uri.host.toLowerCase() == 'via.placeholder.com';
  }

  static String? _resolveKnownImageUrl(String trimmed) {
    if (trimmed.isEmpty) return null;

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
    final hostPathMatch = RegExp(
      r'^([A-Za-z0-9.-]+(?::\d+)?)(/.*)$',
    ).firstMatch(trimmed);
    if (hostPathMatch != null &&
        !trimmed.startsWith('static/') &&
        !trimmed.startsWith('user/') &&
        !trimmed.startsWith('uploads/')) {
      final authority = hostPathMatch.group(1)!;
      final path = hostPathMatch.group(2)!;
      final hostUri = Uri.parse(apiHost);
      final hostOnly = authority.split(':').first.toLowerCase();
      if (_isLocalImageHost(hostOnly)) {
        return hostUri
            .replace(path: path, query: null, fragment: null)
            .toString();
      }
      return 'https://$trimmed';
    }

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final uri = Uri.parse(trimmed);
      if (_isLocalImageHost(uri.host.toLowerCase())) {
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

    if (trimmed.startsWith('/')) {
      return '$apiHost$trimmed';
    }

    if (trimmed.startsWith('static/') ||
        trimmed.startsWith('user/') ||
        trimmed.startsWith('uploads/')) {
      return '$apiHost/$trimmed';
    }

    return null;
  }

  static bool _isLocalImageHost(String host) {
    return host == '0.0.0.0' ||
        host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '10.0.2.2';
  }

  static String _proxyFoodImageUrlIfNeeded(String normalizedUrl) {
    final uri = Uri.tryParse(normalizedUrl);
    if (uri == null) return normalizedUrl;
    final host = uri.host.toLowerCase();
    if ((host == 'simplicityfitness.site' ||
            host == 'www.simplicityfitness.site') &&
        uri.path.startsWith('/static/food/')) {
      return _proxyFoodImageUrl(normalizedUrl);
    }
    return normalizedUrl;
  }

  static String _proxyExerciseImageUrlIfNeeded(String normalizedUrl) {
    final uri = Uri.tryParse(normalizedUrl);
    if (uri == null) return normalizedUrl;
    final host = uri.host.toLowerCase();
    if ((host == 'simplicityfitness.site' ||
            host == 'www.simplicityfitness.site') &&
        uri.path.startsWith('/static/exercises/')) {
      return _proxyExerciseImageUrl(normalizedUrl);
    }
    return normalizedUrl;
  }

  static String _proxyFoodImageUrl(String sourceUrl) {
    return Uri.parse(
      '$apiBaseUrl/foods/image_proxy',
    ).replace(queryParameters: {'source': sourceUrl}).toString();
  }

  static String _proxyExerciseImageUrl(String sourceUrl) {
    return Uri.parse(
      '$apiBaseUrl/exercises/image_proxy',
    ).replace(queryParameters: {'source': sourceUrl}).toString();
  }

  static String guessImageMimeType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.avif')) return 'image/avif';
    return 'image/jpeg';
  }

  static Future<SignupData?> fetchUserProfile({
    bool forceRefresh = false,
  }) async {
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
      _notifyProfileChanged();
      return profile;
    } finally {
      if (identical(_profileRequest, request)) {
        _profileRequest = null;
      }
    }
  }

  static Future<UserSettings> fetchUserSettings({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _cachedUserSettings != null) {
      return _cachedUserSettings!;
    }
    if (!forceRefresh && _settingsRequest != null) {
      return _settingsRequest!;
    }

    final request = _fetchUserSettingsInternal();
    _settingsRequest = request;
    try {
      final settings = await request;
      _cachedUserSettings = settings;
      return settings;
    } finally {
      if (identical(_settingsRequest, request)) {
        _settingsRequest = null;
      }
    }
  }

  static Future<UserSettings> _fetchUserSettingsInternal() async {
    final uri = Uri.parse('$apiBaseUrl/users/me/settings');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = decoded['data'] as Map<String, dynamic>? ?? const {};
    final settings = data['settings'] as Map<String, dynamic>? ?? const {};
    return UserSettings.fromMap(settings);
  }

  static Future<UserSettings> updateUserSettings(UserSettings settings) async {
    final uri = Uri.parse('$apiBaseUrl/users/me/settings');
    final resp = await _putAuthorized(uri, body: jsonEncode(settings.toMap()));
    _throwIfFailed(resp);
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = decoded['data'] as Map<String, dynamic>? ?? const {};
    final updatedMap = data['settings'] as Map<String, dynamic>? ?? const {};
    final updated = UserSettings.fromMap(updatedMap);
    _cachedUserSettings = updated;
    return updated;
  }

  static Future<PublicUserProfile> fetchPublicUserProfile(int userId) async {
    final uri = Uri.parse('$apiBaseUrl/users/$userId/profile');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final data = decoded['data'] as Map<String, dynamic>? ?? const {};
    final profile = data['profile'] as Map<String, dynamic>? ?? const {};
    return PublicUserProfile.fromMap(profile);
  }

  static Future<SignupData?> _fetchUserProfileInternal() async {
    final uri = Uri.parse('$apiBaseUrl/user_info');
    final resp = await _getAuthorized(uri);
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

    final latitude = parseDouble('latitude');
    final longitude = parseDouble('longitude');
    final hasUsableCoordinates =
        latitude != null &&
        longitude != null &&
        (latitude != 0 || longitude != 0);

    return SignupData(
      id: _tryParseInt(data['id']),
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
      role: stringOrNull(data['role']),
      latitude: hasUsableCoordinates ? latitude : null,
      longitude: hasUsableCoordinates ? longitude : null,
      profilePictureUrl: stringOrNull(data['profile_picture_url']),
    );
  }

  static Future<List<SubscriptionPlan>> listSubscriptionPlans({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _subscriptionPlansCache != null) {
      return _subscriptionPlansCache!;
    }
    if (!forceRefresh && _subscriptionPlansRequest != null) {
      return _subscriptionPlansRequest!;
    }

    final request = _listSubscriptionPlansInternal();
    _subscriptionPlansRequest = request;
    try {
      final plans = await request;
      _subscriptionPlansCache = plans;
      return plans;
    } finally {
      if (identical(_subscriptionPlansRequest, request)) {
        _subscriptionPlansRequest = null;
      }
    }
  }

  static Future<List<SubscriptionPlan>> _listSubscriptionPlansInternal() async {
    final uri = Uri.parse('$apiBaseUrl/subscriptions/plans');
    final resp = await _getAuthorized(uri);
    try {
      _throwIfFailed(resp);
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        return const <SubscriptionPlan>[];
      }
      rethrow;
    }

    final decoded = jsonDecode(resp.body);
    List<dynamic> rawList = const [];
    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map<String, dynamic>) {
      final rawData = decoded['data'];
      if (rawData is List) {
        rawList = rawData;
      } else if (rawData is Map<String, dynamic>) {
        final nested =
            rawData['plans'] ?? rawData['items'] ?? rawData['subscriptions'];
        if (nested is List) rawList = nested;
      } else {
        final nested =
            decoded['plans'] ?? decoded['items'] ?? decoded['subscriptions'];
        if (nested is List) rawList = nested;
      }
    }

    return rawList
        .whereType<Map>()
        .map(
          (item) => SubscriptionPlan.fromMap(
            item.map((key, value) => MapEntry(key.toString(), value)),
          ),
        )
        .toList(growable: false);
  }

  static Future<CheckoutSession> createCheckoutSession(
    CheckoutSessionCreateRequest request,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/subscriptions/checkout');
    final resp = await _postAuthorized(uri, body: jsonEncode(request.toMap()));
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid checkout session response.');
    }
    _invalidateSubscriptionCaches();
    return CheckoutSession.fromMap(decoded);
  }

  static Future<void> cancelSubscription({required int subscriptionId}) async {
    final uri = Uri.parse('$apiBaseUrl/subscriptions/$subscriptionId/cancel');
    final resp = await _postAuthorized(uri, body: '{}');
    _throwIfFailed(resp);
    _invalidateSubscriptionCaches();
  }

  static Future<CheckoutSession> renewSubscription({
    required int subscriptionId,
    required CheckoutSessionCreateRequest request,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/subscriptions/$subscriptionId/renew');
    final resp = await _postAuthorized(uri, body: jsonEncode(request.toMap()));
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid renewal checkout response.');
    }
    _invalidateSubscriptionCaches();
    return CheckoutSession.fromMap(decoded);
  }

  static Future<SubscriptionStatus> getSubscriptionStatus({
    required int planId,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/subscriptions/status',
    ).replace(queryParameters: {'plan_id': '$planId'});
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid subscription status response.');
    }
    return SubscriptionStatus.fromMap(decoded);
  }

  static Future<EntitlementsSnapshot> getMyEntitlements({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _entitlementsCache != null) {
      return _entitlementsCache!;
    }
    if (!forceRefresh && _entitlementsRequest != null) {
      return _entitlementsRequest!;
    }

    final request = _getMyEntitlementsInternal();
    _entitlementsRequest = request;
    try {
      final entitlements = await request;
      _entitlementsCache = entitlements;
      return entitlements;
    } finally {
      if (identical(_entitlementsRequest, request)) {
        _entitlementsRequest = null;
      }
    }
  }

  static Future<EntitlementsSnapshot> _getMyEntitlementsInternal() async {
    final uri = Uri.parse('$apiBaseUrl/me/entitlements');
    final resp = await _getAuthorized(uri);
    try {
      _throwIfFailed(resp);
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        return _defaultFreeEntitlements();
      }
      rethrow;
    }
    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid entitlements response.');
    }
    return EntitlementsSnapshot.fromMap(decoded);
  }

  static EntitlementsSnapshot _defaultFreeEntitlements() {
    return EntitlementsSnapshot.fromMap(const <String, dynamic>{
      'consumer_tier': 'FREE',
      'role': 'USER',
      'subscription': <String, dynamic>{
        'has_active_subscription': false,
        'tier': 'FREE',
        'status': 'INACTIVE',
        'auto_renew': false,
      },
      'features': <String, dynamic>{},
    });
  }

  static Future<MembershipOverview> getMembershipOverview({
    bool forceRefresh = false,
  }) async {
    final plansFuture = listSubscriptionPlans(forceRefresh: forceRefresh);
    final entitlementsFuture = getMyEntitlements(forceRefresh: forceRefresh);
    final plans = await plansFuture;
    final entitlements = await entitlementsFuture;
    return MembershipOverview(plans: plans, entitlements: entitlements);
  }

  static Future<List<ExerciseSummary>> fetchExercises({
    int page = 1,
    int limit = 10,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/exercises',
    ).replace(queryParameters: {'page': '$page', 'limit': '$limit'});
    final resp = await _getAuthorized(uri);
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

    final resp = await _sendMultipart(request);
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body);
    if (json is! Map<String, dynamic>) {
      throw Exception('Invalid nutrition photo analysis response');
    }
    return NutritionPhotoAnalysis.fromMap(json);
  }

  static Future<NutritionMealPlan> createMealPlan(
    CreateNutritionMealPlanRequest request,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/nutrition/meal_plan');
    final resp = await _postAuthorized(uri, body: jsonEncode(request.toMap()));
    _throwIfFailed(resp);
    _clearNutritionPlanCaches();
    final json = jsonDecode(resp.body);
    if (json is! Map<String, dynamic>) {
      throw const ApiException(500, 'Invalid meal plan create response');
    }
    return NutritionMealPlan.fromMap(json);
  }

  static Future<List<NutritionMealPlan>> listMealPlans({
    int pageSize = 10,
    int pageNumber = 1,
    bool? isPublic,
    int? minCalories,
    int? maxCalories,
    bool forceRefresh = false,
  }) async {
    final cacheKey = [
      pageSize,
      pageNumber,
      isPublic?.toString() ?? '',
      minCalories?.toString() ?? '',
      maxCalories?.toString() ?? '',
    ].join('|');
    final cached = _mealPlanListCache[cacheKey];
    if (!forceRefresh && cached != null) return cached;
    final pending = _mealPlanListRequests[cacheKey];
    if (!forceRefresh && pending != null) return pending;

    final request = _listMealPlansInternal(
      pageSize: pageSize,
      pageNumber: pageNumber,
      isPublic: isPublic,
      minCalories: minCalories,
      maxCalories: maxCalories,
    );
    _mealPlanListRequests[cacheKey] = request;
    try {
      final mealPlans = await request;
      _mealPlanListCache[cacheKey] = mealPlans;
      return mealPlans;
    } finally {
      if (identical(_mealPlanListRequests[cacheKey], request)) {
        _mealPlanListRequests.remove(cacheKey);
      }
    }
  }

  static Future<List<NutritionMealPlan>> _listMealPlansInternal({
    required int pageSize,
    required int pageNumber,
    required bool? isPublic,
    required int? minCalories,
    required int? maxCalories,
  }) async {
    final queryParameters = <String, String>{
      'page_size': '$pageSize',
      'page_number': '$pageNumber',
    };
    if (isPublic != null) {
      queryParameters['is_public'] = '$isPublic';
    }
    if (minCalories != null) {
      queryParameters['min_calories'] = '$minCalories';
    }
    if (maxCalories != null) {
      queryParameters['max_calories'] = '$maxCalories';
    }

    final uri = Uri.parse(
      '$apiBaseUrl/nutrition/meal_plan',
    ).replace(queryParameters: queryParameters);
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body);
    if (json is! List) {
      throw const ApiException(500, 'Invalid meal plan list response');
    }
    return json
        .whereType<Map>()
        .map(
          (item) => NutritionMealPlan.fromMap(
            item.map((key, value) => MapEntry(key.toString(), value)),
          ),
        )
        .toList();
  }

  static Future<NutritionMealPlan> getMealPlanDetail(int mealPlanId) async {
    final cached = _mealPlanDetailCache[mealPlanId];
    if (cached != null) return cached;
    final pending = _mealPlanDetailRequests[mealPlanId];
    if (pending != null) return pending;

    final request = _getMealPlanDetailInternal(mealPlanId);
    _mealPlanDetailRequests[mealPlanId] = request;
    try {
      final detail = await request;
      _mealPlanDetailCache[mealPlanId] = detail;
      return detail;
    } finally {
      if (identical(_mealPlanDetailRequests[mealPlanId], request)) {
        _mealPlanDetailRequests.remove(mealPlanId);
      }
    }
  }

  static Future<NutritionMealPlan> _getMealPlanDetailInternal(
    int mealPlanId,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/nutrition/meal_plan/$mealPlanId');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body);
    if (json is! Map<String, dynamic>) {
      throw const ApiException(500, 'Invalid meal plan detail response');
    }
    return NutritionMealPlan.fromMap(json);
  }

  static Future<String?> applyMealPlan({
    required int mealPlanId,
    required DateTime startDate,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/nutrition/meal_plan/$mealPlanId/apply');
    final resp = await _putAuthorized(
      uri,
      body: jsonEncode({'start_date': _formatDate(startDate)}),
    );
    _throwIfFailed(resp);
    _clearNutritionPlanCaches();
    return _readResponseMessage(resp);
  }

  static Future<String?> deleteMealPlan(int mealPlanId) async {
    final uri = Uri.parse('$apiBaseUrl/nutrition/meal_plan/$mealPlanId');
    final resp = await _deleteAuthorized(uri);
    _throwIfFailed(resp);
    _clearNutritionPlanCaches();
    return _readResponseMessage(resp);
  }

  static Future<DailyNutritionDiary> getDailyNutritionDiary({
    required DateTime date,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/nutrition/diary',
    ).replace(queryParameters: {'date': _formatDate(date)});
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body);
    if (json is! Map<String, dynamic>) {
      throw Exception('Invalid daily nutrition diary response');
    }
    return DailyNutritionDiary.fromMap(json);
  }

  static Future<BodyMetricsResponse> fetchBodyMetrics({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/users/me/body-metrics').replace(
      queryParameters: {
        'start_date': _formatDate(startDate),
        'end_date': _formatDate(endDate),
      },
    );
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final json = jsonDecode(resp.body);
    if (json is! Map<String, dynamic>) {
      throw Exception('Invalid body metrics response');
    }
    return BodyMetricsResponse.fromMap(json);
  }

  static Future<NutritionLogEntry> consumePlannedLog(int logId) async {
    final uri = Uri.parse('$apiBaseUrl/nutrition/consume/$logId');
    final resp = await _putAuthorized(uri, body: '{}');
    _throwIfFailed(resp);
    _clearNutritionPlanCaches();
    final json = jsonDecode(resp.body);
    if (json is! Map<String, dynamic>) {
      throw const ApiException(500, 'Invalid consume planned log response');
    }
    return NutritionLogEntry.fromMap(json);
  }

  static Future<NutritionLogEntry> logFood(
    ManualNutritionLogRequest request,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/nutrition/log_food');
    final resp = await _postAuthorized(uri, body: jsonEncode(request.toMap()));
    _throwIfFailed(resp);
    _clearNutritionPlanCaches();
    final json = jsonDecode(resp.body);
    if (json is! Map<String, dynamic>) {
      throw Exception('Invalid nutrition log response');
    }
    return NutritionLogEntry.fromMap(json);
  }

  static Future<CommunityPage<ChallengeSummary>> listChallenges({
    int page = 1,
    int pageSize = 20,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/challenges',
    ).replace(queryParameters: {'page': '$page', 'page_size': '$pageSize'});
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final list = _extractListFromDataMap(
      data,
      listKeys: const ['items', 'challenges', 'rows'],
    );
    final items = list.map(ChallengeSummary.fromMap).toList(growable: false);
    return CommunityPage<ChallengeSummary>.fromDataMap(
      data ?? const {},
      items: items,
    );
  }

  static Future<ChallengeJoinResult> joinChallenge(int challengeId) async {
    final uri = Uri.parse('$apiBaseUrl/challenges/$challengeId/join');
    final resp = await _postAuthorized(uri, body: '{}');
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded) ?? const {};
    return ChallengeJoinResult.fromMap(data);
  }

  static Future<ChallengeDetail> getChallengeDetail(int challengeId) async {
    final uri = Uri.parse('$apiBaseUrl/challenges/$challengeId');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded) ?? const {};
    return ChallengeDetail.fromMap(data);
  }

  static Future<ChallengeCheckinResult> checkinChallenge({
    required int challengeId,
    int? value,
    String? note,
  }) async {
    final payload = <String, dynamic>{};
    if (value != null) {
      payload['value'] = value;
    }
    if (note != null && note.trim().isNotEmpty) {
      payload['note'] = note.trim();
    }
    final uri = Uri.parse('$apiBaseUrl/challenges/$challengeId/checkin');
    final resp = await _postAuthorized(uri, body: jsonEncode(payload));
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded) ?? const {};
    _invalidateSubscriptionCaches();
    return ChallengeCheckinResult.fromMap(data);
  }

  static Future<ChallengeProgress> getChallengeProgress(int challengeId) async {
    final uri = Uri.parse('$apiBaseUrl/challenges/$challengeId/progress');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded) ?? const {};
    return ChallengeProgress.fromMap(data);
  }

  static Future<CommunityPage<ChallengeLeaderboardEntry>>
  getChallengeLeaderboard({
    required int challengeId,
    int page = 1,
    int pageSize = 20,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/challenges/$challengeId/leaderboard',
    ).replace(queryParameters: {'page': '$page', 'page_size': '$pageSize'});
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final list = _extractListFromDataMap(
      data,
      listKeys: const ['items', 'leaderboard', 'rows'],
    );
    final items = list
        .map(ChallengeLeaderboardEntry.fromMap)
        .toList(growable: false);
    return CommunityPage<ChallengeLeaderboardEntry>.fromDataMap(
      data ?? const {},
      items: items,
    );
  }

  static Future<CommunityPage<ForumItem>> listForums({
    int page = 1,
    int pageSize = 20,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/forums',
    ).replace(queryParameters: {'page': '$page', 'page_size': '$pageSize'});
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final list = _extractListFromDataMap(
      data,
      listKeys: const ['forums', 'items', 'rows'],
    );
    final items = list.map(ForumItem.fromMap).toList(growable: false);
    final result = CommunityPage<ForumItem>.fromDataMap(
      data ?? const {},
      items: items,
    );
    _forumListSWR.set(result);
    return result;
  }

  static Future<CommunityPage<ForumPostItem>> listForumPosts({
    required int forumId,
    int page = 1,
    int pageSize = 20,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/forum/$forumId/posts',
    ).replace(queryParameters: {'page': '$page', 'page_size': '$pageSize'});
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final list = _extractListFromDataMap(
      data,
      listKeys: const ['posts', 'items', 'rows'],
    );
    final items = list.map(ForumPostItem.fromMap).toList(growable: false);
    final result = CommunityPage<ForumPostItem>.fromDataMap(
      data ?? const {},
      items: items,
    );
    // Cache only page 1 — it's what we restore on revisit.
    if (page == 1) _forumPostsSWR.set(forumId, result);
    return result;
  }

  static Future<ForumPostItem?> createForumPost({
    required int forumId,
    required String title,
    required String content,
    List<String> images = const [],
  }) async {
    final uri = Uri.parse('$apiBaseUrl/forum/$forumId/posts');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({'title': title, 'content': content, 'images': images}),
    );
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final map = _extractMapFromWrappedData(
      decoded,
      mapKeys: const ['post', 'item'],
    );
    if (map == null) return null;
    return ForumPostItem.fromMap(_mergeWrappedCommunityImages(decoded, map));
  }

  static Future<CommunityPage<ForumCommentItem>> listPostComments({
    required int postId,
    int page = 1,
    int pageSize = 20,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/post/$postId/comments',
    ).replace(queryParameters: {'page': '$page', 'page_size': '$pageSize'});
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final list = _extractListFromDataMap(
      data,
      listKeys: const ['comments', 'items', 'rows'],
    );
    final items = list.map(ForumCommentItem.fromMap).toList(growable: false);
    return CommunityPage<ForumCommentItem>.fromDataMap(
      data ?? const {},
      items: items,
    );
  }

  static Future<ForumCommentItem?> createPostComment({
    required int postId,
    required String content,
    List<String> images = const [],
  }) async {
    final uri = Uri.parse('$apiBaseUrl/post/$postId/comments');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({'content': content, 'images': images}),
    );
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final map = _extractMapFromWrappedData(
      decoded,
      mapKeys: const ['comment', 'item'],
    );
    if (map == null) return null;
    return ForumCommentItem.fromMap(_mergeWrappedCommunityImages(decoded, map));
  }

  static Map<String, dynamic> _mergeWrappedCommunityImages(
    Map<String, dynamic>? decoded,
    Map<String, dynamic> item,
  ) {
    if (item.containsKey('images')) {
      return item;
    }
    final data = _extractDataMap(decoded);
    final images = data?['images'] ?? decoded?['images'];
    if (images == null) {
      return item;
    }
    return {...item, 'images': images};
  }

  static Future<CommunityReactionState> reactPost({
    required int postId,
    required CommunityReaction reaction,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/post/$postId/reaction');
    final resp = await _putAuthorized(
      uri,
      body: jsonEncode({'reaction': _reactionToApiValue(reaction)}),
    );
    _throwIfFailed(resp);
    return _extractReactionState(_tryDecodeMap(resp.body));
  }

  static Future<CommunityReactionState> unreactPost(int postId) async {
    final uri = Uri.parse('$apiBaseUrl/post/$postId/reaction');
    final resp = await _deleteAuthorized(uri);
    _throwIfFailed(resp);
    return _extractReactionState(_tryDecodeMap(resp.body));
  }

  static Future<CommunityReactionState> reactComment({
    required int commentId,
    required CommunityReaction reaction,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/comment/$commentId/reaction');
    final resp = await _putAuthorized(
      uri,
      body: jsonEncode({'reaction': _reactionToApiValue(reaction)}),
    );
    _throwIfFailed(resp);
    return _extractReactionState(_tryDecodeMap(resp.body));
  }

  static Future<CommunityReactionState> unreactComment(int commentId) async {
    final uri = Uri.parse('$apiBaseUrl/comment/$commentId/reaction');
    final resp = await _deleteAuthorized(uri);
    _throwIfFailed(resp);
    return _extractReactionState(_tryDecodeMap(resp.body));
  }

  static Future<CommunityPage<NearbyUser>> findNearbyUsers({
    required int radiusMeters,
    String? role,
    int page = 1,
    int pageSize = 20,
  }) async {
    final params = <String, String>{
      'radius_meters': '$radiusMeters',
      'page': '$page',
      'page_size': '$pageSize',
    };
    final normalizedRole = role?.trim();
    if (normalizedRole != null && normalizedRole.isNotEmpty) {
      params['role'] = normalizedRole;
    }
    final uri = Uri.parse(
      '$apiBaseUrl/nearby',
    ).replace(queryParameters: params);
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final list = _extractListFromDataMap(
      data,
      listKeys: const ['users', 'nearby_users', 'items', 'rows'],
    );
    final items = list.map(NearbyUser.fromMap).toList(growable: false);
    final result = CommunityPage<NearbyUser>.fromDataMap(
      data ?? const {},
      items: items,
    );
    // Cache page 1 keyed by filter combo; TTL is short (45 s) so
    // connection-status changes don't linger in the preview.
    if (page == 1) {
      _nearbySWR.set(
        nearbyUsersCacheKey(radiusMeters: radiusMeters, role: role),
        result,
      );
    }
    return result;
  }

  static Future<List<Map<String, dynamic>>> listConnections() async {
    final uri = Uri.parse('$apiBaseUrl/connections');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    return _extractListFromDataMap(
      data,
      listKeys: const ['connections', 'items'],
    );
  }

  static Future<List<PendingConnectionRequest>>
  listPendingConnectionRequests() async {
    final uri = Uri.parse('$apiBaseUrl/connections/requests');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final list = _extractListFromDataMap(
      data,
      listKeys: const ['requests', 'items'],
    );
    return list.map(PendingConnectionRequest.fromMap).toList(growable: false);
  }

  static Future<ConnectionActionResult> sendConnectionRequest({
    required int targetId,
    required String connectionType,
    String notes = '',
  }) async {
    final uri = Uri.parse('$apiBaseUrl/connections/request');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({
        'target_id': targetId,
        'connection_type': connectionType,
        'notes': notes,
      }),
    );
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final connection = _extractMapByKeys(data, const ['connection']);
    return ConnectionActionResult.fromMap({
      'success': decoded?['success'],
      'message': decoded?['message'],
      if (connection != null) ...connection,
    }, defaultSuccess: true);
  }

  static Future<ConnectionActionResult> acceptConnection(int userId) async {
    final uri = Uri.parse('$apiBaseUrl/connections/$userId/accept');
    final resp = await _putAuthorized(uri, body: '{}');
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final connection = _extractMapByKeys(data, const ['connection']);
    return ConnectionActionResult.fromMap({
      'success': decoded?['success'],
      'message': decoded?['message'],
      if (connection != null) ...connection,
    }, defaultSuccess: true);
  }

  static Future<ConnectionActionResult> rejectConnection(int userId) async {
    final uri = Uri.parse('$apiBaseUrl/connections/$userId/reject');
    final resp = await _putAuthorized(uri, body: '{}');
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final connection = _extractMapByKeys(data, const ['connection']);
    return ConnectionActionResult.fromMap({
      'success': decoded?['success'],
      'message': decoded?['message'],
      if (connection != null) ...connection,
    }, defaultSuccess: true);
  }

  static Future<ConnectionActionResult> cancelConnectionRequest(
    int userId,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/connections/$userId/request');
    final resp = await _deleteAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    return ConnectionActionResult.fromMap({
      'success': decoded?['success'],
      'message': decoded?['message'],
    }, defaultSuccess: true);
  }

  static Future<ConnectionActionResult> disconnectConnection(int userId) async {
    final uri = Uri.parse('$apiBaseUrl/connections/$userId');
    final resp = await _deleteAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    return ConnectionActionResult.fromMap({
      'success': decoded?['success'],
      'message': decoded?['message'],
    }, defaultSuccess: true);
  }

  // ---------------------------------------------------------------------------
  // Chat / Direct Messaging
  // ---------------------------------------------------------------------------

  static Future<List<ActiveConnection>> listActiveConnections() async {
    final raw = await listConnections();
    return raw.map(ActiveConnection.fromMap).toList(growable: false);
  }

  static Future<List<ChatConversation>> listChatConversations() async {
    final uri = Uri.parse('$apiBaseUrl/chat/conversations');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final list = _extractListFromDataMap(
      data,
      listKeys: const ['conversations', 'items'],
    );
    return list.map(ChatConversation.fromMap).toList(growable: false);
  }

  static Future<ChatConversation> getOrCreateDirectConversation(
    int otherUserId,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/chat/conversations/direct');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({'target_user_id': otherUserId}),
    );
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final conv = _extractMapByKeys(data, const ['conversation']) ?? data;
    if (conv == null || conv.isEmpty) {
      throw const ApiException(500, 'Invalid conversation response.');
    }
    return ChatConversation.fromMap(conv);
  }

  static Future<List<ChatMessage>> listChatMessages(
    int conversationId, {
    int page = 1,
    int pageSize = 30,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/chat/conversations/$conversationId/messages',
    ).replace(queryParameters: {'page': '$page', 'page_size': '$pageSize'});
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final list = _extractListFromDataMap(
      data,
      listKeys: const ['messages', 'items'],
    );
    final messages = list.map(ChatMessage.fromMap).toList(growable: false);
    // Cache page 1 only; the ChatScreen's 5-second poll keeps it current.
    if (page == 1) _chatMessagesSWR.set(conversationId, messages);
    return messages;
  }

  static Future<ChatMessage> sendChatMessage(
    int conversationId,
    String text,
  ) async {
    final uri = Uri.parse(
      '$apiBaseUrl/chat/conversations/$conversationId/messages',
    );
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({'text': text.trim(), 'content': text.trim()}),
    );
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final data = _extractDataMap(decoded);
    final msg = _extractMapByKeys(data, const ['message']) ?? data;
    if (msg == null || msg.isEmpty) {
      throw const ApiException(500, 'Invalid message response.');
    }
    return ChatMessage.fromMap(msg);
  }

  static Future<void> markConversationRead(int conversationId) async {
    final uri = Uri.parse(
      '$apiBaseUrl/chat/conversations/$conversationId/read',
    );
    try {
      await _postAuthorized(uri, body: '{}');
    } catch (_) {
      // Best-effort; do not propagate.
    }
  }

  static Map<String, String> _authHeadersWithoutContentType() {
    final headers = <String, String>{};
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  static Future<http.Response> _getAuthorized(
    Uri uri, {
    bool retryOnUnauthorized = true,
  }) {
    return _sendAuthorized(
      (headers) => _get(uri, headers: headers),
      uri: uri,
      retryOnUnauthorized: retryOnUnauthorized,
    );
  }

  static Future<http.Response> _postAuthorized(
    Uri uri, {
    required String body,
    bool retryOnUnauthorized = true,
  }) {
    return _sendAuthorized(
      (headers) => _post(uri, headers: headers, body: body),
      uri: uri,
      retryOnUnauthorized: retryOnUnauthorized,
    );
  }

  static Future<http.Response> _putAuthorized(
    Uri uri, {
    required String body,
    bool retryOnUnauthorized = true,
  }) {
    return _sendAuthorized(
      (headers) => _put(uri, headers: headers, body: body),
      uri: uri,
      retryOnUnauthorized: retryOnUnauthorized,
    );
  }

  static Future<http.Response> _deleteAuthorized(
    Uri uri, {
    String? body,
    bool retryOnUnauthorized = true,
  }) {
    return _sendAuthorized(
      (headers) => _delete(uri, headers: headers, body: body),
      uri: uri,
      retryOnUnauthorized: retryOnUnauthorized,
    );
  }

  static void _clearNutritionPlanCaches() {
    _mealPlanListCache.clear();
    _mealPlanListRequests.clear();
    _mealPlanDetailCache.clear();
    _mealPlanDetailRequests.clear();
    _notifyNutritionChanged();
  }

  static void _invalidateWorkoutCaches({int? workoutId}) {
    _workoutListCache.clear();
    _workoutListRequests.clear();
    if (workoutId == null) {
      _workoutDetailCache.clear();
      _workoutDetailRequests.clear();
      _notifyWorkoutChanged();
      return;
    }
    _workoutDetailCache.remove(workoutId);
    _workoutDetailRequests.remove(workoutId);
    _notifyWorkoutChanged();
  }

  static Future<http.Response> _sendAuthorized(
    Future<http.Response> Function(Map<String, String> headers) request, {
    required Uri uri,
    bool retryOnUnauthorized = true,
  }) async {
    final response = await request(_authHeaders());
    if (response.statusCode != 401 || !retryOnUnauthorized) {
      return response;
    }

    final refreshed = await _refreshAccessTokenIfPossible();
    if (!refreshed) {
      return response;
    }

    return request(_authHeaders());
  }

  static Future<bool> _refreshAccessTokenIfPossible() async {
    final currentRefreshToken = _refreshToken;
    if (currentRefreshToken == null || currentRefreshToken.isEmpty) {
      return false;
    }

    final pendingRefresh = _refreshRequest;
    if (pendingRefresh != null) {
      return pendingRefresh;
    }

    final request = _refreshAccessTokenInternal(currentRefreshToken);
    _refreshRequest = request;
    try {
      return await request;
    } finally {
      if (identical(_refreshRequest, request)) {
        _refreshRequest = null;
      }
    }
  }

  static Future<bool> _refreshAccessTokenInternal(
    String currentRefreshToken,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/refresh');
    final resp = await _post(
      uri,
      headers: _jsonHeaders,
      body: jsonEncode({'refresh_token': currentRefreshToken}),
    );

    if (resp.statusCode == 401) {
      clearAuthSession();
      return false;
    }

    _throwIfFailed(resp);

    final decoded = _tryDecodeMap(resp.body);
    final data = decoded?['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(500, 'Invalid refresh response.');
    }

    final accessToken = data['access_token']?.toString();
    final nextRefreshToken = data['refresh_token']?.toString();
    if (accessToken == null || accessToken.isEmpty) {
      throw const ApiException(
        500,
        'Refresh response did not include an access token.',
      );
    }

    setAuthSession(
      accessToken: accessToken,
      refreshToken: nextRefreshToken,
      clearCaches: false,
      rememberSession: _rememberSession,
    );
    return true;
  }

  static String _formatDate(DateTime value) {
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static String? _readResponseMessage(http.Response resp) {
    if (resp.body.isEmpty) return null;
    final decoded = _tryDecodeMap(resp.body);
    if (decoded is! Map<String, dynamic>) return null;
    final message = decoded['message'];
    if (message is String && message.isNotEmpty) {
      return message;
    }
    return null;
  }

  static Map<String, dynamic>? _tryDecodeMap(String body) {
    if (body.isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static int? _tryParseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  static Map<String, dynamic>? _extractDataMap(Map<String, dynamic>? decoded) {
    if (decoded == null) return null;
    final data = decoded['data'];
    if (data is Map<String, dynamic>) {
      return data;
    }
    return null;
  }

  static List<Map<String, dynamic>> _extractListFromDataMap(
    Map<String, dynamic>? data, {
    required List<String> listKeys,
  }) {
    if (data == null) return const [];

    for (final key in listKeys) {
      final candidate = data[key];
      if (candidate is List) {
        return candidate.whereType<Map<String, dynamic>>().toList(
          growable: false,
        );
      }
    }
    return const [];
  }

  static Map<String, dynamic>? _extractMapFromWrappedData(
    Map<String, dynamic>? decoded, {
    required List<String> mapKeys,
  }) {
    if (decoded == null) return null;
    final data = decoded['data'];
    if (data is Map<String, dynamic>) {
      for (final key in mapKeys) {
        final candidate = data[key];
        if (candidate is Map<String, dynamic>) {
          return candidate;
        }
      }
      return data;
    }
    return null;
  }

  static Map<String, dynamic>? _extractMapByKeys(
    Map<String, dynamic>? data,
    List<String> keys,
  ) {
    if (data == null) return null;
    for (final key in keys) {
      final value = data[key];
      if (value is Map<String, dynamic>) {
        return value;
      }
    }
    return null;
  }

  static String _reactionToApiValue(CommunityReaction reaction) {
    return reaction == CommunityReaction.like ? 'LIKE' : 'DISLIKE';
  }

  static CommunityReactionState _extractReactionState(
    Map<String, dynamic>? decoded,
  ) {
    final data = _extractDataMap(decoded);
    final map = _extractMapByKeys(data, const ['reaction']) ?? data ?? decoded;
    if (map == null || map.isEmpty) {
      throw const ApiException(500, 'Invalid reaction response.');
    }
    return CommunityReactionState.fromMap(map);
  }

  static List<dynamic>? _extractWorkoutHistoryList(dynamic decoded) {
    if (decoded is List) return decoded;
    if (decoded is! Map<String, dynamic>) return null;

    final directListCandidates = [
      decoded['history'],
      decoded['workouts'],
      decoded['items'],
      decoded['sessions'],
    ];
    for (final candidate in directListCandidates) {
      if (candidate is List) return candidate;
    }

    final data = decoded['data'];
    if (data is List) return data;
    if (data is Map<String, dynamic>) {
      final nestedCandidates = [
        data['history'],
        data['workouts'],
        data['items'],
        data['sessions'],
      ];
      for (final candidate in nestedCandidates) {
        if (candidate is List) return candidate;
      }
    }

    return null;
  }

  static Map<String, dynamic>? _extractWorkoutHistoryDetailPayload(
    Map<String, dynamic>? decoded,
  ) {
    if (decoded == null) return null;

    final data = decoded['data'];
    if (data is Map<String, dynamic>) {
      final nestedCandidates = [
        data,
        data['history_detail'],
        data['history'],
        data['session'],
      ];
      for (final candidate in nestedCandidates) {
        if (candidate is Map<String, dynamic>) return candidate;
      }
    }

    return decoded;
  }

  // ---------------------------------------------------------------------------
  // Workout Tracking Service
  // ---------------------------------------------------------------------------

  /// Logs into the Workout-tracking service via the Simplicity backend proxy
  /// and caches the returned token for subsequent workout-tracking calls.
  /// [username] and [password] are the user's Simplicity credentials (the
  /// workout service uses simple MVP auth and accepts any non-empty values).
  static Future<void> workoutServiceLogin({
    required String username,
    required String password,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/workout-tracking/login');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({'username': username, 'password': password}),
    );
    _throwIfFailed(resp);
    final json = _tryDecodeMap(resp.body);
    final token = json?['access_token']?.toString();
    if (token == null || token.isEmpty) {
      throw const ApiException(
        500,
        'Workout service login did not return a token.',
      );
    }
    _workoutToken = token;
  }

  /// Returns a cached workout service token, silently logging in with the
  /// current user's email if no token has been obtained yet this session.
  /// The Workout-tracking service's MVP auth accepts any non-empty
  /// credentials and derives a stable user_id from the username, so reusing
  /// the Simplicity email keeps AI sessions consistent per user.
  static Future<String> ensureWorkoutToken() async {
    if (_workoutToken != null && _workoutToken!.isNotEmpty) {
      return _workoutToken!;
    }
    final profile = _cachedUserProfile ?? await fetchUserProfile();
    final email = profile?.email.trim() ?? '';
    if (email.isEmpty) {
      throw const ApiException(
        401,
        'Sign in required before using AI form check.',
      );
    }
    await workoutServiceLogin(username: email, password: 'simplicity-mvp');
    return _workoutToken!;
  }

  /// Fetches exercise configuration (thresholds + form rules) for all
  /// supported exercises: squat, pushup, bicep_curl, pullup.
  static Future<WorkoutTrackingConfig> getWorkoutExerciseConfig({
    required String workoutToken,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/workout-tracking/exercise-config');
    final resp = await _sendAuthorized(
      (headers) =>
          _get(uri, headers: {...headers, 'X-Workout-Token': workoutToken}),
      uri: uri,
    );
    _throwIfFailed(resp);
    final json = _tryDecodeMap(resp.body);
    if (json == null) {
      throw const ApiException(
        500,
        'Invalid workout exercise config response.',
      );
    }
    return WorkoutTrackingConfig.fromMap(json);
  }

  /// Saves (or updates) a completed workout tracking session on the server.
  static Future<WorkoutTrackingSessionUpsertResult>
  upsertWorkoutTrackingSession({
    required String workoutToken,
    required WorkoutTrackingSession session,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/workout-tracking/sessions');
    final resp = await _sendAuthorized(
      (headers) => _post(
        uri,
        headers: {...headers, 'X-Workout-Token': workoutToken},
        body: jsonEncode(session.toMap()),
      ),
      uri: uri,
    );
    _throwIfFailed(resp);
    final json = _tryDecodeMap(resp.body);
    if (json == null) {
      throw const ApiException(500, 'Invalid workout session upsert response.');
    }
    return WorkoutTrackingSessionUpsertResult.fromMap(json);
  }

  /// Syncs workout tracking sessions created after [since] cursor.
  /// Pass [since] = 0 to fetch all sessions.
  static Future<WorkoutTrackingSyncResult> syncWorkoutTrackingSessions({
    required String workoutToken,
    int since = 0,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/workout-tracking/sessions/sync',
    ).replace(queryParameters: {'since': '$since'});
    final resp = await _sendAuthorized(
      (headers) =>
          _get(uri, headers: {...headers, 'X-Workout-Token': workoutToken}),
      uri: uri,
    );
    _throwIfFailed(resp);
    final json = _tryDecodeMap(resp.body);
    if (json == null) {
      throw const ApiException(500, 'Invalid workout session sync response.');
    }
    return WorkoutTrackingSyncResult.fromMap(json);
  }

  /// Returns the WebSocket URL for live pose-based workout tracking.
  /// The app connects to this URL directly to stream camera frames and
  /// receive real-time rep counts and form feedback.
  /// [exercise] must be one of: squat, pushup, bicep_curl, pullup.
  static Future<String> getWorkoutLiveWSUrl({
    required String workoutToken,
    String exercise = 'pushup',
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/workout-tracking/live-url',
    ).replace(queryParameters: {'exercise': exercise});
    final resp = await _sendAuthorized(
      (headers) =>
          _get(uri, headers: {...headers, 'X-Workout-Token': workoutToken}),
      uri: uri,
    );
    _throwIfFailed(resp);
    final json = _tryDecodeMap(resp.body);
    final wsUrl = json?['ws_url']?.toString();
    if (wsUrl == null || wsUrl.isEmpty) {
      throw const ApiException(
        500,
        'Invalid workout live WebSocket URL response.',
      );
    }
    return wsUrl;
  }

  // ---------------------------------------------------------------------------
  // AI Backend Plan Service
  // ---------------------------------------------------------------------------

  /// Fetches the currently active backend AI plan for the authenticated user.
  ///
  /// Results are cached for the lifetime of the session; call
  /// [_invalidateAiPlanCaches] (done automatically after [generateAiPlan] and
  /// [adjustAiPlan]) to force a fresh fetch.
  static Future<AiBackendPlan?> getCurrentAiPlan({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _currentAiPlanCache != null) {
      return _currentAiPlanCache;
    }
    if (!forceRefresh && _currentAiPlanRequest != null) {
      return _currentAiPlanRequest!;
    }

    final request = _getCurrentAiPlanInternal();
    _currentAiPlanRequest = request;
    try {
      final plan = await request;
      _currentAiPlanCache = plan;
      return plan;
    } finally {
      if (identical(_currentAiPlanRequest, request)) {
        _currentAiPlanRequest = null;
      }
    }
  }

  static Future<AiBackendPlan?> _getCurrentAiPlanInternal() async {
    final uri = Uri.parse('$apiBaseUrl/ai/plans/current');
    final resp = await _getAuthorized(uri);
    // 404 means no plan exists yet; return null instead of throwing.
    if (resp.statusCode == 404) return null;
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid AI plan response.');
    }
    return AiBackendPlan.fromMap(decoded);
  }

  static Future<List<AiPlanSummary>> listAiPlans({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _aiPlanListCache != null) {
      return _aiPlanListCache!;
    }
    if (!forceRefresh && _aiPlanListRequest != null) {
      return _aiPlanListRequest!;
    }

    final request = _listAiPlansInternal();
    _aiPlanListRequest = request;
    try {
      final plans = await request;
      _aiPlanListCache = plans;
      return plans;
    } finally {
      if (identical(_aiPlanListRequest, request)) {
        _aiPlanListRequest = null;
      }
    }
  }

  static Future<List<AiPlanSummary>> _listAiPlansInternal() async {
    final uri = Uri.parse('$apiBaseUrl/ai/plans');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final rawPlans = decoded?['plans'];
    if (rawPlans is! List) return const [];
    return rawPlans
        .whereType<Map<String, dynamic>>()
        .map(AiPlanSummary.fromMap)
        .toList();
  }

  /// Generates a new backend AI plan for the authenticated user.
  ///
  /// Optionally accepts [preferences] to guide the generation.
  /// Clears the current plan cache after a successful response.
  static Future<AiBackendPlan> generateAiPlan({
    AiPlanPreferences? preferences,
    bool archiveCurrentPlan = false,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/ai/plans/generate');
    final payload = <String, dynamic>{
      'start_date': _formatDate(DateTime.now()),
      if (archiveCurrentPlan) 'archive_current_plan': true,
      ...?preferences?.toMap(),
    };
    final body = jsonEncode(payload);
    final resp = await _postAuthorized(uri, body: body);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid AI plan generation response.');
    }
    final plan = AiBackendPlan.fromMap(decoded);
    _invalidateAiPlanCaches();
    return plan;
  }

  /// Fetches the full 7-day calendar view of a specific AI plan by [planId].
  ///
  /// Responses are cached per plan id.
  static Future<AiBackendPlan> getAiPlanCalendar(int planId) async {
    final cached = _aiPlanCalendarCache[planId];
    if (cached != null) return cached;
    final pending = _aiPlanCalendarRequests[planId];
    if (pending != null) return pending;

    final request = _getAiPlanCalendarInternal(planId);
    _aiPlanCalendarRequests[planId] = request;
    try {
      final plan = await request;
      _aiPlanCalendarCache[planId] = plan;
      return plan;
    } finally {
      if (identical(_aiPlanCalendarRequests[planId], request)) {
        _aiPlanCalendarRequests.remove(planId);
      }
    }
  }

  static Future<AiBackendPlan> _getAiPlanCalendarInternal(int planId) async {
    final uri = Uri.parse('$apiBaseUrl/ai/plans/$planId/calendar');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid AI plan calendar response.');
    }
    return AiBackendPlan.fromMap(decoded);
  }

  /// Submits a supported adjustment request for plan [planId].
  ///
  /// [adjustment] must be one of: easier, harder, fewer_sessions, more_sessions.
  /// Clears current plan + calendar caches after a successful response.
  static Future<AiBackendPlan> adjustAiPlan(
    int planId,
    String adjustment,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/ai/plans/$planId/adjust');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({'adjustment': adjustment.trim()}),
    );
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid AI plan adjust response.');
    }
    final plan = AiBackendPlan.fromMap(decoded);
    _invalidateAiPlanCaches();
    return plan;
  }

  static Future<AiBackendPlan> setCurrentAiPlan(int planId) async {
    final uri = Uri.parse('$apiBaseUrl/ai/plans/$planId/current');
    final resp = await _postAuthorized(uri, body: jsonEncode(const {}));
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid AI plan selection response.');
    }
    final plan = AiBackendPlan.fromMap(decoded);
    _invalidateAiPlanCaches();
    return plan;
  }

  static Future<List<PersonalizationSuggestion>> listPersonalizationSuggestions({
    bool forceRefresh = false,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/personalization/suggestions');
    final resp = await _getAuthorized(uri);
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    final rawSuggestions = decoded?['suggestions'];
    if (rawSuggestions is! List) return const [];
    return rawSuggestions
        .whereType<Map<String, dynamic>>()
        .map(PersonalizationSuggestion.fromMap)
        .toList(growable: false);
  }

  static Future<PersonalizationSuggestion> submitPersonalizationSuggestionOutcome(
    int suggestionId,
    PersonalizationSuggestionOutcome outcome, {
    String? reason,
  }) async {
    final uri = Uri.parse(
      '$apiBaseUrl/personalization/suggestions/$suggestionId/outcome',
    );
    final payload = <String, dynamic>{
      'outcome': personalizationOutcomeValue(outcome),
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    };
    final resp = await _postAuthorized(uri, body: jsonEncode(payload));
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid personalization response.');
    }
    return PersonalizationSuggestion.fromMap(decoded);
  }

  static Future<NutritionMealPlan?> getCurrentAiMealPlan({
    bool forceRefresh = false,
  }) async {
    final plans = await listMealPlans(
      pageSize: 10,
      pageNumber: 1,
      forceRefresh: forceRefresh,
    );
    for (final plan in plans) {
      if (plan.source == 'AI_GENERATED' && plan.isCurrent) {
        return plan;
      }
    }
    return null;
  }

  static Future<NutritionMealPlan> setCurrentMealPlan(int mealPlanId) async {
    final uri = Uri.parse(
      '$apiBaseUrl/nutrition/meal_plan/$mealPlanId/current',
    );
    final resp = await _postAuthorized(uri, body: jsonEncode(const {}));
    _throwIfFailed(resp);
    final decoded = _tryDecodeMap(resp.body);
    if (decoded == null) {
      throw const ApiException(500, 'Invalid meal plan selection response');
    }
    final plan = NutritionMealPlan.fromMap(decoded);
    _mealPlanListCache.clear();
    _mealPlanListRequests.clear();
    _mealPlanDetailCache.clear();
    _mealPlanDetailRequests.clear();
    _mealPlanDetailCache[mealPlanId] = plan;
    return plan;
  }

  /// Clears all cached AI backend plan data.
  ///
  /// Called automatically after [generateAiPlan] / [adjustAiPlan], and as
  /// part of the global [_clearDataCaches] on sign-out / session change.
  static void _invalidateAiPlanCaches() {
    _currentAiPlanCache = null;
    _currentAiPlanRequest = null;
    _aiPlanListCache = null;
    _aiPlanListRequest = null;
    _aiPlanCalendarCache.clear();
    _aiPlanCalendarRequests.clear();
  }

  static Future<ProfessionalApplication?> getMyApplicationStatus() async {
    final uri = Uri.parse('$apiBaseUrl/pro/my-application');
    try {
      final resp = await _getAuthorized(uri);
      _throwIfFailed(resp);
      final json = _tryDecodeMap(resp.body);
      final data = json?['data'];
      if (data is! Map<String, dynamic>) return null;
      final application = data['application'];
      if (application == null) return null; // No application found
      return ProfessionalApplication.fromMap(
        application as Map<String, dynamic>,
      );
    } catch (e) {
      if (e is ApiException && e.message.contains('No application found')) {
        return null;
      }
      rethrow;
    }
  }

  static Future<ProfessionalApplication> applyForProfessionalRole({
    required String requestedRole,
    required String licenseNumber,
    required String issuingAuthority,
    required String licenseDocumentUrl,
    required String specialty,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/pro/apply');
    final resp = await _postAuthorized(
      uri,
      body: jsonEncode({
        'requested_role': requestedRole,
        'license_number': licenseNumber,
        'issuing_authority': issuingAuthority,
        'license_document_url': licenseDocumentUrl,
        'specialty': specialty,
      }),
    );
    _throwIfFailed(resp);
    final json = _tryDecodeMap(resp.body);
    final data = json?['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(500, 'Invalid response');
    }
    final application = data['application'];
    if (application == null) {
      throw const ApiException(500, 'Invalid response data');
    }
    return ProfessionalApplication.fromMap(application as Map<String, dynamic>);
  }

  static void _throwIfFailed(http.Response resp) {
    if (resp.statusCode >= 200 && resp.statusCode < 300) return;
    throw _apiExceptionFromResponse(resp);
  }

  static ApiException _apiExceptionFromResponse(http.Response resp) {
    final json = _tryDecodeMap(resp.body);
    final errorCode = json?['error_code']?.toString();
    final serverMessage =
        json?['message']?.toString() ?? json?['error']?.toString();
    final field = json?['field']?.toString();
    final mappedMessage = _errorCodeMessageOverrides[errorCode];
    final message = (mappedMessage?.trim().isNotEmpty ?? false)
        ? mappedMessage!.trim()
        : (errorCode == 'BAD_REQUEST' &&
              field != null &&
              field.trim().isNotEmpty)
        ? 'Invalid ${field.trim()}. Please review and try again.'
        : (serverMessage?.trim().isNotEmpty ?? false)
        ? serverMessage!.trim()
        : (resp.reasonPhrase?.trim().isNotEmpty ?? false)
        ? resp.reasonPhrase!.trim()
        : 'Request failed.';
    final retryable = json?['retryable'] is bool
        ? json!['retryable'] as bool
        : null;
    final retryAfterSeconds = json?['retry_after_seconds'] is num
        ? (json!['retry_after_seconds'] as num).toInt()
        : int.tryParse(json?['retry_after_seconds']?.toString() ?? '');
    final retryAfterAt = DateTime.tryParse(
      json?['retry_after_at']?.toString() ?? '',
    );
    return ApiException(
      resp.statusCode,
      message,
      errorCode: errorCode,
      field: field,
      retryable: retryable,
      requestId: json?['request_id']?.toString(),
      retryAfterSeconds: retryAfterSeconds,
      retryAfterAt: retryAfterAt,
    );
  }
}

// ---------------------------------------------------------------------------
// Lightweight TTL cache helpers used by ApiService's SWR caches above.
// ---------------------------------------------------------------------------

/// Single-value TTL cache (no key needed).
class _SWREntry<V> {
  final Duration ttl;
  (V, DateTime)? _entry;

  _SWREntry(this.ttl);

  V? get value {
    final e = _entry;
    if (e == null) return null;
    if (DateTime.now().isAfter(e.$2)) {
      _entry = null;
      return null;
    }
    return e.$1;
  }

  void set(V data) => _entry = (data, DateTime.now().add(ttl));

  void clear() => _entry = null;
}

/// Keyed TTL cache.
class _SWRCache<K, V> {
  final Duration ttl;
  final Map<K, (V, DateTime)> _entries = {};

  _SWRCache(this.ttl);

  V? get(K key) {
    final e = _entries[key];
    if (e == null) return null;
    if (DateTime.now().isAfter(e.$2)) {
      _entries.remove(key);
      return null;
    }
    return e.$1;
  }

  void set(K key, V value) => _entries[key] = (value, DateTime.now().add(ttl));

  void clear() => _entries.clear();
}
