import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

import '../utils/api_config.dart';

sealed class GoogleAuthResult {
  const GoogleAuthResult();
}

class GoogleAuthExistingUserResult extends GoogleAuthResult {
  final String token;
  final String refreshToken;

  const GoogleAuthExistingUserResult({
    required this.token,
    required this.refreshToken,
  });
}

class GoogleAuthNewUserResult extends GoogleAuthResult {
  final String signupToken;
  final String email;
  final String? firstName;
  final String? lastName;

  const GoogleAuthNewUserResult({
    required this.signupToken,
    required this.email,
    this.firstName,
    this.lastName,
  });
}

class GoogleAuthErrorResult extends GoogleAuthResult {
  final String error;
  final String message;

  const GoogleAuthErrorResult({
    required this.error,
    required this.message,
  });
}

class GoogleAuthService {
  GoogleAuthService._();

  // Must match the mobile deep-link callback configured in Android/iOS and the
  // backend CLIENT_URL base passed via --dart-define=GOOGLE_AUTH_CLIENT_URL.
  static const String _callbackScheme = 'simplicitymobile';
  static const String _googleAuthApiHost =
      String.fromEnvironment('GOOGLE_AUTH_API_HOST');
  static const String _requiredClientUrl =
      String.fromEnvironment('GOOGLE_AUTH_CLIENT_URL');
  static const String _callbackPath = '/auth/sso';

  static Uri get _loginUri => Uri.parse(
    '${_resolvedGoogleAuthHost()}/auth/google/login',
  ).replace(queryParameters: {
    'client_url': _requiredClientUrl,
  });

  static Future<GoogleAuthResult> authenticate() async {
    final configError = _validateConfiguration();
    if (configError != null) {
      return GoogleAuthErrorResult(
        error: 'configuration_error',
        message: configError,
      );
    }

    try {
      final callbackUrl = await FlutterWebAuth2.authenticate(
        url: _loginUri.toString(),
        callbackUrlScheme: _callbackScheme,
      );
      return parseCallback(callbackUrl);
    } on PlatformException catch (error) {
      final code = error.code.toLowerCase();
      if (code.contains('canceled') || code.contains('cancelled')) {
        return const GoogleAuthErrorResult(
          error: 'cancelled',
          message: 'Google sign-in was cancelled before completion.',
        );
      }
      return GoogleAuthErrorResult(
        error: 'platform_error',
        message: error.message ?? 'Google sign-in failed to start.',
      );
    } catch (error) {
      return GoogleAuthErrorResult(
        error: 'unexpected_error',
        message: 'Google sign-in failed: $error',
      );
    }
  }

  static GoogleAuthResult parseCallback(String callbackUrl) {
    final uri = Uri.tryParse(callbackUrl);
    if (uri == null) {
      return const GoogleAuthErrorResult(
        error: 'invalid_callback',
        message: 'Google sign-in returned an invalid callback URL.',
      );
    }

    final configError = _validateConfiguration();
    if (configError != null) {
      return GoogleAuthErrorResult(
        error: 'configuration_error',
        message: configError,
      );
    }

    final expectedCallback = expectedCallbackUri;
    if (uri.scheme != expectedCallback.scheme ||
        uri.host != expectedCallback.host ||
        uri.path != expectedCallback.path) {
      return GoogleAuthErrorResult(
        error: 'unexpected_callback',
        message:
            'Google sign-in returned an unexpected callback URL. Expected '
            '$expectedCallback but received $uri. Check backend CLIENT_URL.',
      );
    }

    final fragment = uri.fragment;
    if (fragment.isEmpty) {
      return const GoogleAuthErrorResult(
        error: 'missing_fragment',
        message:
            'Google sign-in callback did not include the fragment payload expected from the backend.',
      );
    }

    final payload = Uri.splitQueryString(fragment);
    final error = _decodeQueryValue(payload['error']);
    if (_hasValue(error)) {
      return GoogleAuthErrorResult(
        error: error!,
        message: 'Google sign-in failed: $error',
      );
    }

    final token = _decodeQueryValue(payload['token']);
    final refreshToken = _decodeQueryValue(payload['refresh_token']);
    final signupToken = _decodeQueryValue(payload['signup_token']);
    final email = _normalizeEmail(_decodeQueryValue(payload['email']));

    if (_hasValue(token) && _hasValue(refreshToken)) {
      return GoogleAuthExistingUserResult(
        token: token!,
        refreshToken: refreshToken!,
      );
    }

    if (_hasValue(signupToken) && _hasValue(email)) {
      return GoogleAuthNewUserResult(
        signupToken: signupToken!,
        email: email!,
        firstName: _normalizeDisplayName(payload['first_name']),
        lastName: _normalizeDisplayName(payload['last_name']),
      );
    }

    return const GoogleAuthErrorResult(
      error: 'malformed_callback_payload',
      message:
          'Google sign-in callback was missing the required token fields. Expected either token + refresh_token, signup_token + email, or error.',
    );
  }

  static Uri get expectedCallbackUri {
    final base = Uri.parse(_requiredClientUrl);
    return base.replace(
      path: _callbackPath,
      query: null,
      fragment: null,
    );
  }

  static String? _validateConfiguration() {
    if (_requiredClientUrl.isEmpty) {
      return 'Google SSO is not configured. Add '
          '--dart-define=GOOGLE_AUTH_CLIENT_URL=simplicitymobile://callback '
          'to the Flutter app and set backend CLIENT_URL to the same base URL. '
          'The backend callback must redirect to '
          'simplicitymobile://callback$_callbackPath#...';
    }

    final uri = Uri.tryParse(_requiredClientUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'GOOGLE_AUTH_CLIENT_URL is invalid. Use a custom-scheme base URL '
          'such as simplicitymobile://callback.';
    }

    if (uri.scheme != _callbackScheme) {
      return 'GOOGLE_AUTH_CLIENT_URL must use the $_callbackScheme scheme so it '
          'matches the Android and iOS callback configuration. Example: '
          'simplicitymobile://callback';
    }

    final authHost = _resolvedGoogleAuthHost();
    final authUri = Uri.tryParse(authHost);
    if (authUri == null || !authUri.hasScheme || authUri.host.isEmpty) {
      return 'GOOGLE_AUTH_API_HOST is invalid. Use a full base URL such as '
          'https://your-public-domain.example or omit it to reuse API_HOST.';
    }

    return null;
  }

  static String _resolvedGoogleAuthHost() =>
      _googleAuthApiHost.isNotEmpty ? _googleAuthApiHost : apiHost;

  static bool _hasValue(String? value) => value != null && value.isNotEmpty;

  static String? _decodeQueryValue(String? value) {
    if (value == null || value.isEmpty) return null;
    try {
      return Uri.decodeComponent(value);
    } catch (_) {
      return value;
    }
  }

  static String? _normalizeEmail(String? value) {
    final decoded = _decodeQueryValue(value)?.trim();
    return _hasValue(decoded) ? decoded!.toLowerCase() : null;
  }

  static String? _normalizeDisplayName(String? value) {
    final decoded = _decodeQueryValue(value);
    if (!_hasValue(decoded)) return null;

    final cleaned = decoded!
        .replaceAll('\uFFFD', '')
        .replaceAll(RegExp(r'[\u0000-\u001F\u007F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return cleaned.isEmpty ? null : cleaned;
  }
}
