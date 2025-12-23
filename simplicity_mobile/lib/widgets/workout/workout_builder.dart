import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/exercise.dart';

class WorkoutDraft {
  final String title;
  final List<WorkoutExerciseInput> exercises;

  const WorkoutDraft({
    required this.title,
    required this.exercises,
  });
}

class WorkoutExerciseInput {
  final ExerciseSummary exercise;
  int sets;
  int reps;

  WorkoutExerciseInput({
    required this.exercise,
    this.sets = 3,
    this.reps = 12,
  });

  Map<String, dynamic> toPayload(int orderNo) {
    final minReps = reps - 2 < 1 ? 1 : reps - 2;
    final maxReps = reps + 3;
    return {
      'exercise_id': exercise.id,
      'order_no': orderNo,
      'sets': sets,
      'reps': reps,
      'min_reps': minReps,
      'max_reps': maxReps,
      'rest_seconds': 60,
      'tempo': '2-1-1',
      'unilateral': false,
    };
  }

  CreatedExercise toCreatedExercise() {
    return CreatedExercise(name: exercise.name, sets: sets, reps: reps);
  }
}

class CreatedWorkout {
  final String title;
  final DateTime createdAt;
  final List<CreatedExercise> exercises;

  const CreatedWorkout({
    required this.title,
    required this.createdAt,
    required this.exercises,
  });
}

class CreatedExercise {
  final String name;
  final int sets;
  final int reps;

  const CreatedExercise({
    required this.name,
    required this.sets,
    required this.reps,
  });

  String get summaryLabel => '$name ${sets}x$reps';
}

class SelectedExerciseCard extends StatelessWidget {
  final String name;
  final int sets;
  final int reps;
  final VoidCallback onRemove;
  final VoidCallback onSetsDown;
  final VoidCallback onSetsUp;
  final VoidCallback onRepsDown;
  final VoidCallback onRepsUp;

  const SelectedExerciseCard({
    super.key,
    required this.name,
    required this.sets,
    required this.reps,
    required this.onRemove,
    required this.onSetsDown,
    required this.onSetsUp,
    required this.onRepsDown,
    required this.onRepsUp,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1D1F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: onRemove,
                icon: const Icon(Icons.close, color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              StepCounter(
                label: 'Sets',
                value: sets,
                onDecrement: onSetsDown,
                onIncrement: onSetsUp,
              ),
              StepCounter(
                label: 'Reps',
                value: reps,
                onDecrement: onRepsDown,
                onIncrement: onRepsUp,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class StepCounter extends StatelessWidget {
  final String label;
  final int value;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const StepCounter({
    super.key,
    required this.label,
    required this.value,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF131416),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white70,
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: onDecrement,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            iconSize: 18,
            icon: const Icon(Icons.remove, color: Colors.white70),
          ),
          const SizedBox(width: 6),
          Text(
            value.toString(),
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: onIncrement,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            iconSize: 18,
            icon: const Icon(Icons.add, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class ExerciseChip extends StatelessWidget {
  final String label;

  const ExerciseChip({
    super.key,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF131416),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Barlow',
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
