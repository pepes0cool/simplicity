import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/models/personalization_suggestion.dart';
import 'package:simplicity_mobile/widgets/personalization/ai_coach_recommendation_card.dart';

void main() {
  testWidgets('shows why text, metric chips, and locked Apply affordance', (
    tester,
  ) async {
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

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiCoachRecommendationCard(
            suggestion: suggestion,
            isApplyLocked: true,
            onOutcome: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Why this suggestion'), findsOneWidget);
    expect(find.textContaining('85% nutrition adherence'), findsOneWidget);
    expect(find.text('Weight trend'), findsOneWidget);
    expect(find.text('0.12%'), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    expect(find.text('Premium'), findsOneWidget);
  });
}
