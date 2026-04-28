import 'package:flutter/services.dart';

/// Narrow interface around device haptics so tests can inject a fake.
abstract class HapticEngine {
  Future<void> lightImpact();
}

/// Production implementation backed by Flutter's HapticFeedback.
class LiveHapticEngine implements HapticEngine {
  const LiveHapticEngine();

  @override
  Future<void> lightImpact() => HapticFeedback.lightImpact();
}

/// Test double — counts impacts without touching the native haptics channel.
class FakeHapticEngine implements HapticEngine {
  int impactCount = 0;

  @override
  Future<void> lightImpact() async {
    impactCount++;
  }
}
