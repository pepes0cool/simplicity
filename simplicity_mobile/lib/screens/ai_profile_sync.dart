import 'package:flutter/widgets.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';

/// Utility to sync persisted profile data into the AI personalization store.
/// Call this early after auth or when a profile is fetched.
class AiProfileSync extends InheritedWidget {
  final SignupData? signupData;

  const AiProfileSync({
    super.key,
    required super.child,
    this.signupData,
  });

  @override
  bool updateShouldNotify(covariant AiProfileSync oldWidget) {
    return signupData != oldWidget.signupData;
  }

  static void sync(SignupData data) {
    AiPersonalizationService.hydrateFromSignup(data);
  }
}
