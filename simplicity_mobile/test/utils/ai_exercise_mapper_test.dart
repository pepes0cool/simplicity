import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/utils/ai_exercise_mapper.dart';

void main() {
  group('AiExerciseMapper.mapToAiKey', () {
    // Squat variants
    test('Back Squat → squat', () {
      expect(AiExerciseMapper.mapToAiKey('Back Squat'), 'squat');
    });
    test('Barbell Back Squat → squat', () {
      expect(AiExerciseMapper.mapToAiKey('Barbell Back Squat'), 'squat');
    });
    test('Front Squat → squat', () {
      expect(AiExerciseMapper.mapToAiKey('Front Squat'), 'squat');
    });
    test('Goblet Squat → squat', () {
      expect(AiExerciseMapper.mapToAiKey('Goblet Squat'), 'squat');
    });
    test('Bodyweight Squat Jump → squat', () {
      expect(AiExerciseMapper.mapToAiKey('Bodyweight Squat Jump'), 'squat');
    });

    // Pushup variants
    test('Push-up → pushup', () {
      expect(AiExerciseMapper.mapToAiKey('Push-up'), 'pushup');
    });
    test('Push Up → pushup', () {
      expect(AiExerciseMapper.mapToAiKey('Push Up'), 'pushup');
    });
    test('Diamond Push-up → pushup', () {
      expect(AiExerciseMapper.mapToAiKey('Diamond Push-up'), 'pushup');
    });

    // Pullup variants
    test('Chin-up → pullup', () {
      expect(AiExerciseMapper.mapToAiKey('Chin-up'), 'pullup');
    });
    test('Chin Up → pullup', () {
      expect(AiExerciseMapper.mapToAiKey('Chin Up'), 'pullup');
    });
    test('Pull-up → pullup', () {
      expect(AiExerciseMapper.mapToAiKey('Pull-up'), 'pullup');
    });
    test('Pull Up → pullup', () {
      expect(AiExerciseMapper.mapToAiKey('Pull Up'), 'pullup');
    });

    // Bicep curl variants
    test('Dumbbell Bicep Curl → bicep_curl', () {
      expect(AiExerciseMapper.mapToAiKey('Dumbbell Bicep Curl'), 'bicep_curl');
    });
    test('Barbell Curl → bicep_curl', () {
      expect(AiExerciseMapper.mapToAiKey('Barbell Curl'), 'bicep_curl');
    });
    test('Arm Curl → bicep_curl', () {
      expect(AiExerciseMapper.mapToAiKey('Arm Curl'), 'bicep_curl');
    });

    // Unsupported exercises
    test('Sit-up → null', () {
      expect(AiExerciseMapper.mapToAiKey('Sit-up'), isNull);
    });
    test('Bench Press → null', () {
      expect(AiExerciseMapper.mapToAiKey('Bench Press'), isNull);
    });
    test('Deadlift → null', () {
      expect(AiExerciseMapper.mapToAiKey('Deadlift'), isNull);
    });
    test('Plank → null', () {
      expect(AiExerciseMapper.mapToAiKey('Plank'), isNull);
    });
    test('null name → null', () {
      expect(AiExerciseMapper.mapToAiKey(null), isNull);
    });
    test('empty string → null', () {
      expect(AiExerciseMapper.mapToAiKey(''), isNull);
    });
  });

  group('AiExerciseMapper.isSupported', () {
    test('Push-up is supported', () {
      expect(AiExerciseMapper.isSupported('Push-up'), isTrue);
    });
    test('Sit-up is not supported', () {
      expect(AiExerciseMapper.isSupported('Sit-up'), isFalse);
    });
    test('null is not supported', () {
      expect(AiExerciseMapper.isSupported(null), isFalse);
    });
  });
}
