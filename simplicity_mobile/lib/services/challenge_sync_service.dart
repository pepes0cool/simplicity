import 'package:flutter/foundation.dart';
import 'package:simplicity_mobile/services/api_service.dart';

class ChallengeSyncService {
  static Future<void> syncCheckinForKind({
    required String kind,
    String? note,
    int value = 1,
  }) async {
    try {
      final page = await ApiService.listChallenges(page: 1, pageSize: 100);
      final normalizedKind = kind.toUpperCase();

      for (final challenge in page.items) {
        if (challenge.kind.toUpperCase() != normalizedKind ||
            !challenge.joined) {
          continue;
        }

        try {
          await ApiService.checkinChallenge(
            challengeId: challenge.id,
            value: value,
            note: note ?? 'Auto-synced from activity',
          );
        } catch (error) {
          debugPrint(
            'ChallengeSyncService: failed to sync challenge ${challenge.id}: $error',
          );
        }
      }
    } catch (error) {
      debugPrint('ChallengeSyncService: failed to list challenges: $error');
    }
  }

  static Future<void> syncNutritionLog({String? note}) {
    return syncCheckinForKind(
      kind: 'NUTRITION_STREAK',
      note: note ?? 'Logged a meal',
    );
  }

  static Future<void> syncWorkoutCompletion({String? note}) {
    return syncCheckinForKind(
      kind: 'WORKOUT_STREAK',
      note: note ?? 'Completed a workout session',
    );
  }
}
