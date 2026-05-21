import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/models/personalization_suggestion.dart';

void main() {
  group('PersonalizationSuggestion', () {
    test('parses sparse backend payload safely', () {
      final suggestion = PersonalizationSuggestion.fromMap(const {
        'id': 7,
        'suggestion_type': 'macro_adjustment',
        'title': 'Reduce daily calories to break the stall',
        'body': 'Your weight has plateaued while adherence is strong.',
        'status': 'pending',
      });

      expect(suggestion.id, 7);
      expect(suggestion.type, PersonalizationSuggestionType.macroAdjustment);
      expect(suggestion.status, PersonalizationSuggestionStatus.pending);
      expect(suggestion.isPending, isTrue);
      expect(suggestion.isResolved, isFalse);
      expect(suggestion.payload, isEmpty);
      expect(suggestion.statusLabel, 'Pending');
    });

    test('creates rich macro adjustment explanation and metric chips', () {
      final suggestion = PersonalizationSuggestion.fromMap(const {
        'id': 8,
        'suggestion_type': 'macro_adjustment',
        'title': 'Reduce daily calories to break the stall',
        'body': 'Your weight has plateaued while adherence is strong.',
        'payload': {
          'action': 'reduce_calories',
          'delta_kcal_min': 100,
          'delta_kcal_max': 150,
          'current_target': 2000,
          'suggested_target': 1875,
          'weight_delta_pct': 0.12,
          'adherence_score': 0.85,
        },
        'status': 'pending',
      });

      expect(suggestion.typeLabel, 'Nutrition intelligence');
      expect(suggestion.coachHeadline, 'AI nutrition adjustment');
      expect(
        suggestion.whyText,
        contains('weight trend is nearly flat at 0.12%'),
      );
      expect(suggestion.whyText, contains('85% nutrition adherence'));
      expect(suggestion.whyText, contains('2,000 kcal to 1,875 kcal'));
      expect(
        suggestion.metricChips.map((chip) => chip.label),
        containsAll(['Weight trend', 'Adherence', 'Target']),
      );
      expect(
        suggestion.metricChips.map((chip) => chip.value),
        containsAll(['0.12%', '85%', '1,875 kcal']),
      );
    });

    test('creates training volume explanation for workout adjustment', () {
      final suggestion = PersonalizationSuggestion.fromMap(const {
        'id': 9,
        'suggestion_type': 'workout_adjustment',
        'title': 'Adjust your training volume',
        'body': 'Your planned training volume is running ahead of completion.',
        'payload': {
          'action': 'reduce_volume',
          'completion_ratio': 0.5,
          'sessions_done': 2,
          'sessions_target': 4,
        },
        'status': 'pending',
      });

      expect(suggestion.typeLabel, 'Training load');
      expect(suggestion.coachHeadline, 'AI training adjustment');
      expect(suggestion.whyText, contains('completed 2 of 4 planned sessions'));
      expect(suggestion.whyText, contains('50% completion rate'));
      expect(
        suggestion.metricChips.map((chip) => chip.value),
        containsAll(['2/4', '50%']),
      );
    });

    test('creates adherence explanation for coaching suggestion', () {
      final suggestion = PersonalizationSuggestion.fromMap(const {
        'id': 10,
        'suggestion_type': 'adherence_coaching',
        'title': "Let's simplify your meal plan",
        'body':
            'Your food logging rhythm suggests the plan needs to feel easier.',
        'payload': {
          'action': 'simplify_meal_plan',
          'adherence_score': 0.42,
          'logged_days': 6,
        },
        'status': 'pending',
      });

      expect(suggestion.typeLabel, 'Consistency coaching');
      expect(suggestion.coachHeadline, 'AI adherence coaching');
      expect(suggestion.whyText, contains('42% adherence'));
      expect(suggestion.whyText, contains('6 logged days'));
      expect(
        suggestion.metricChips.map((chip) => chip.value),
        containsAll(['42%', '6 days']),
      );
    });

    test('classifies resolved statuses for personalization history', () {
      final accepted = PersonalizationSuggestion.fromMap(const {
        'id': 11,
        'suggestion_type': 'workout_adjustment',
        'title': 'Adjust your training volume',
        'body': 'Volume adjusted.',
        'status': 'accepted',
      });
      final dismissed = PersonalizationSuggestion.fromMap(const {
        'id': 12,
        'suggestion_type': 'adherence_coaching',
        'title': 'Simplify your plan',
        'body': 'Saved for later.',
        'status': 'dismissed',
      });

      expect(accepted.isPending, isFalse);
      expect(accepted.isResolved, isTrue);
      expect(accepted.statusLabel, 'Applied');
      expect(dismissed.isResolved, isTrue);
      expect(dismissed.statusLabel, 'Dismissed');
    });
  });
}
