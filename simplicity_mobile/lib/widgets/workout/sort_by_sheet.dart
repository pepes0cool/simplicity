import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/models/exercise.dart';

enum WorkoutPublication { any, public, friendsOnly, privateOnly }

class WorkoutExerciseFilters {
  final WorkoutPublication publication;
  final RangeValues caloriesRange;
  final String? difficulty;
  final Set<String> categories;
  final Set<String> equipment;
  final Set<String> muscles;

  const WorkoutExerciseFilters({
    this.publication = WorkoutPublication.any,
    this.caloriesRange = const RangeValues(0, 100),
    this.difficulty,
    this.categories = const <String>{},
    this.equipment = const <String>{},
    this.muscles = const <String>{},
  });

  bool get hasActiveFilters =>
      difficulty != null ||
      categories.isNotEmpty ||
      equipment.isNotEmpty ||
      muscles.isNotEmpty;

  int get activeCount =>
      (difficulty == null ? 0 : 1) +
      categories.length +
      equipment.length +
      muscles.length;

  List<String> get selectedLabels {
    return [
      if (difficulty != null) _exerciseFilterLabel(difficulty!),
      ...categories.map(_exerciseFilterLabel),
      ...equipment.map(_exerciseFilterLabel),
      ...muscles.map(_exerciseFilterLabel),
    ];
  }

  WorkoutExerciseFilters copyWith({
    WorkoutPublication? publication,
    RangeValues? caloriesRange,
    String? difficulty,
    Set<String>? categories,
    Set<String>? equipment,
    Set<String>? muscles,
    bool clearDifficulty = false,
  }) {
    return WorkoutExerciseFilters(
      publication: publication ?? this.publication,
      caloriesRange: caloriesRange ?? this.caloriesRange,
      difficulty: clearDifficulty ? null : (difficulty ?? this.difficulty),
      categories: categories ?? this.categories,
      equipment: equipment ?? this.equipment,
      muscles: muscles ?? this.muscles,
    );
  }

  List<ExerciseSummary> apply(List<ExerciseSummary> exercises) {
    return exercises.where((exercise) {
      final exerciseLevel = _normalizeExerciseFilterValue(exercise.level);
      final exerciseCategory = _normalizeExerciseFilterValue(exercise.category);
      final exerciseEquipment = _normalizeExerciseFilterValue(
        exercise.equipment,
      );
      final exerciseName = _normalizeExerciseFilterValue(exercise.name);
      final matchesDifficulty =
          difficulty == null || exerciseLevel == difficulty;
      final matchesCategory =
          categories.isEmpty || categories.contains(exerciseCategory);
      final matchesEquipment =
          equipment.isEmpty || equipment.contains(exerciseEquipment);
      final matchesMuscle =
          muscles.isEmpty ||
          muscles.any((item) {
            return exerciseName.contains(item) ||
                exerciseCategory.contains(item);
          });

      return matchesDifficulty &&
          matchesCategory &&
          matchesEquipment &&
          matchesMuscle;
    }).toList();
  }
}

String _normalizeExerciseFilterValue(String? value) {
  return value?.trim().toLowerCase() ?? '';
}

String _exerciseFilterLabel(String value) {
  final parts = value.split(' ');
  return parts
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

Future<WorkoutExerciseFilters?> showWorkoutSortBySheet(
  BuildContext context, {
  required WorkoutExerciseFilters initialFilters,
}) {
  return showModalBottomSheet<WorkoutExerciseFilters>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) => _SortBySheet(initialFilters: initialFilters),
  );
}

class _SortBySheet extends StatefulWidget {
  final WorkoutExerciseFilters initialFilters;

  const _SortBySheet({required this.initialFilters});

  @override
  State<_SortBySheet> createState() => _SortBySheetState();
}

class _SortBySheetState extends State<_SortBySheet> {
  static const _categories = <String>[
    'strength',
    'stretching',
    'plyometrics',
    'strongman',
    'powerlifting',
    'cardio',
    'olympic weightlifting',
  ];

  static const _difficulties = <String>['beginner', 'intermediate', 'expert'];

  static const _equipment = <String>[
    'body only',
    'dumbbell',
    'barbell',
    'machine',
    'cable',
    'kettlebells',
    'bands',
    'exercise ball',
    'medicine ball',
    'e-z curl bar',
    'foam roll',
    'other',
  ];

  static const _muscles = <String>[
    'abdominals',
    'abductors',
    'adductors',
    'biceps',
    'calves',
    'chest',
    'forearms',
    'glutes',
    'hamstrings',
    'lats',
    'lower back',
    'middle back',
    'neck',
    'quadriceps',
    'shoulders',
    'traps',
    'triceps',
  ];

  late WorkoutExerciseFilters _draft;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialFilters;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset + 12),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF111113),
            borderRadius: BorderRadius.circular(AppRadii.xxxl),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                    const Expanded(
                      child: Text(
                        'SORT BY',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s40),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildSelectedFilterSummary(),
                const SizedBox(height: AppSpacing.s18),
                _buildSectionTitle('Published'),
                const SizedBox(height: AppSpacing.s10),
                _buildRadioCard<WorkoutPublication>(
                  values: const [
                    (WorkoutPublication.public, 'Public'),
                    (WorkoutPublication.friendsOnly, 'Friends Only'),
                    (WorkoutPublication.privateOnly, 'Private'),
                  ],
                  selected: _draft.publication,
                  onChanged: (value) => setState(
                    () => _draft = _draft.copyWith(publication: value),
                  ),
                ),
                const SizedBox(height: AppSpacing.s18),
                Row(
                  children: [
                    _buildSectionTitle('Calories burnt'),
                    const Spacer(),
                    Text(
                      '${_draft.caloriesRange.start.round()} - ${_draft.caloriesRange.end.round()}',
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 14,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s10),
                RangeSlider(
                  values: _draft.caloriesRange,
                  min: 0,
                  max: 100,
                  activeColor: AppColors.primary,
                  inactiveColor: Colors.white24,
                  onChanged: (values) {
                    setState(
                      () => _draft = _draft.copyWith(caloriesRange: values),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.s10),
                _buildSectionTitle('Difficulty'),
                const SizedBox(height: AppSpacing.s10),
                Row(
                  children: _difficulties
                      .map(
                        (difficulty) => Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: difficulty == _difficulties.last ? 0 : 10,
                            ),
                            child: _FilterPill(
                              label: _exerciseFilterLabel(difficulty),
                              selected: _draft.difficulty == difficulty,
                              onTap: () {
                                setState(() {
                                  _draft = _draft.difficulty == difficulty
                                      ? _draft.copyWith(clearDifficulty: true)
                                      : _draft.copyWith(difficulty: difficulty);
                                });
                              },
                              compact: false,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: AppSpacing.s18),
                _buildSectionTitle('Category'),
                const SizedBox(height: AppSpacing.s10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _categories
                      .map(
                        (category) => _FilterPill(
                          label: _exerciseFilterLabel(category),
                          selected: _draft.categories.contains(category),
                          onTap: () {
                            final next = Set<String>.from(_draft.categories);
                            if (!next.add(category)) {
                              next.remove(category);
                            }
                            setState(
                              () => _draft = _draft.copyWith(categories: next),
                            );
                          },
                          compact: true,
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: AppSpacing.s18),
                _buildSectionTitle('Equipment'),
                const SizedBox(height: AppSpacing.s10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _equipment
                      .map(
                        (item) => _FilterPill(
                          label: _exerciseFilterLabel(item),
                          selected: _draft.equipment.contains(item),
                          onTap: () {
                            final next = Set<String>.from(_draft.equipment);
                            if (!next.add(item)) {
                              next.remove(item);
                            }
                            setState(
                              () => _draft = _draft.copyWith(equipment: next),
                            );
                          },
                          compact: true,
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: AppSpacing.s18),
                _buildSectionTitle('Muscle'),
                const SizedBox(height: AppSpacing.s10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _muscles
                      .map(
                        (item) => _FilterPill(
                          label: _exerciseFilterLabel(item),
                          selected: _draft.muscles.contains(item),
                          onTap: () {
                            final next = Set<String>.from(_draft.muscles);
                            if (!next.add(item)) {
                              next.remove(item);
                            }
                            setState(
                              () => _draft = _draft.copyWith(muscles: next),
                            );
                          },
                          compact: true,
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: AppSpacing.s22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() {
                          _draft = const WorkoutExerciseFilters();
                        }),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white70,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.md,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadii.xl),
                          ),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text(
                          'Reset',
                          style: TextStyle(
                            fontFamily: 'Barlow',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => Navigator.pop(context, _draft),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.md,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadii.xl),
                          ),
                        ),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text(
                          'Apply filter',
                          style: TextStyle(
                            fontFamily: 'Barlow',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedFilterSummary() {
    final labels = _draft.selectedLabels;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: _draft.hasActiveFilters
            ? AppColors.primary.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: _draft.hasActiveFilters
              ? AppColors.primary.withValues(alpha: 0.28)
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.filter_alt_rounded,
                size: 16,
                color: _draft.hasActiveFilters
                    ? AppColors.primary
                    : Colors.white54,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                _draft.hasActiveFilters
                    ? '${_draft.activeCount} filters selected'
                    : 'No filters selected',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _draft.hasActiveFilters
                      ? AppColors.primary
                      : Colors.white54,
                ),
              ),
            ],
          ),
          if (labels.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: labels
                  .map(
                    (label) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s10,
                        vertical: AppSpacing.s3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontFamily: 'Barlow',
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    );
  }

  Widget _buildRadioCard<T>({
    required List<(T, String)> values,
    required T selected,
    required ValueChanged<T> onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1D1D20),
        borderRadius: BorderRadius.circular(AppRadii.r16),
      ),
      child: Column(
        children: values.asMap().entries.map((entry) {
          final item = entry.value;
          final showDivider = entry.key != values.length - 1;
          return InkWell(
            onTap: () => onChanged(item.$1),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s14,
                vertical: AppSpacing.md,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text(
                        item.$2,
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 15,
                          color: Colors.white70,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        selected == item.$1
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        size: 20,
                        color: Colors.white70,
                      ),
                    ],
                  ),
                  if (showDivider)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Divider(
                        height: 1,
                        thickness: 1,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : const Color(0xFF2B2E33),
      borderRadius: BorderRadius.circular(AppRadii.xl),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 14 : 12,
            vertical: compact ? 10 : 18,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? Colors.white : Colors.white70,
            ),
          ),
        ),
      ),
    );
  }
}
