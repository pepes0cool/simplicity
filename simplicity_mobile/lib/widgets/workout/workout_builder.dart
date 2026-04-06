import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';

class WorkoutDraft {
  final String title;
  final List<WorkoutExerciseInput> exercises;
  final List<int>? imageBytes;
  final String? imageFilename;
  final String? imageFileType;

  const WorkoutDraft({
    required this.title,
    required this.exercises,
    this.imageBytes,
    this.imageFilename,
    this.imageFileType,
  });
}

class WorkoutExerciseInput {
  final ExerciseSummary exercise;
  int sets;
  int reps;

  WorkoutExerciseInput({required this.exercise, this.sets = 3, this.reps = 12});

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
      padding: const EdgeInsets.all(AppSpacing.s14),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadii.r18),
        border: Border.all(
          color: AppColors.textPrimary.withValues(alpha: 0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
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
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.textPrimary.withValues(alpha: 0.06),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  onPressed: onRemove,
                  padding: EdgeInsets.zero,
                  iconSize: 18,
                  icon: const Icon(Icons.close, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s6),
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
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(
          color: AppColors.textPrimary.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          _CounterActionButton(icon: Icons.remove, onPressed: onDecrement),
          const SizedBox(width: AppSpacing.xs),
          SizedBox(
            width: 24,
            child: Text(
              value.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          _CounterActionButton(icon: Icons.add, onPressed: onIncrement),
        ],
      ),
    );
  }
}

class _CounterActionButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;

  const _CounterActionButton({required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(AppRadii.sm),
      child: Ink(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: AppColors.textPrimary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
        child: Icon(icon, size: 14, color: AppColors.textSecondary),
      ),
    );
  }
}

class ExerciseChip extends StatelessWidget {
  final String label;

  const ExerciseChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.s6,
      ),
      decoration: BoxDecoration(
        color: AppColors.chip,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(
          color: AppColors.textPrimary.withValues(alpha: 0.12),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Barlow',
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
