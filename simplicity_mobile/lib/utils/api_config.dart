import 'package:flutter/foundation.dart';

const String _apiHostFromEnv = String.fromEnvironment('API_HOST');

String _defaultApiHost() {
  if (kIsWeb) {
    return 'http://localhost:8080';
  }

  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
      // Android emulator can reach the host machine on 10.0.2.2.
      // Physical devices should override this with:
      // --dart-define=API_HOST=http://<your-lan-ip>:8080
      return 'http://10.0.2.2:8080';
    case TargetPlatform.iOS:
      return 'http://localhost:8080';
    default:
      return 'http://localhost:8080';
  }
}

final String apiHost = _apiHostFromEnv.isNotEmpty
    ? _apiHostFromEnv
    : _defaultApiHost();
final String apiBaseUrl = '$apiHost/api';
