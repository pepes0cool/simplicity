import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';

import '../../models/nutrition.dart';

class MealLogConfirmationDraft {
  final NutritionFoodCandidate candidate;
  final String mealTime;
  final double portionConsumed;
  final DateTime logDate;

  const MealLogConfirmationDraft({
    required this.candidate,
    required this.mealTime,
    required this.portionConsumed,
    required this.logDate,
  });
}

class MealLogConfirmationSheet extends StatefulWidget {
  final NutritionFoodCandidate candidate;
  final DateTime initialLogDate;
  final String initialMealTime;

  const MealLogConfirmationSheet({
    super.key,
    required this.candidate,
    required this.initialLogDate,
    required this.initialMealTime,
  });

  @override
  State<MealLogConfirmationSheet> createState() =>
      _MealLogConfirmationSheetState();
}

class _MealLogConfirmationSheetState extends State<MealLogConfirmationSheet> {
  static const List<String> _mealTimes = [
    'BREAKFAST',
    'LUNCH',
    'DINNER',
    'SNACK',
  ];

  late String _mealTime;
  late double _portionConsumed;

  @override
  void initState() {
    super.initState();
    _mealTime = _mealTimes.contains(widget.initialMealTime)
        ? widget.initialMealTime
        : _mealTimes.first;
    _portionConsumed = widget.candidate.suggestedPortionMultiplier > 0
        ? widget.candidate.suggestedPortionMultiplier
        : 1.0;
  }

  void _updatePortion(double value) {
    setState(() {
      _portionConsumed = value.clamp(0.25, 4.0);
    });
  }

  void _nudgePortion(double delta) {
    final nextValue = ((_portionConsumed + delta) * 4).round() / 4;
    _updatePortion(nextValue);
  }

  @override
  Widget build(BuildContext context) {
    final candidate = widget.candidate;
    final estimatedCalories = candidate.calories != null
        ? candidate.calories! * _portionConsumed
        : candidate.suggestedLoggedCalories;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Confirm meal log',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white70),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              candidate.name,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: AppSpacing.s6),
            Text(
              'Matched from ${candidate.matchedLabel}',
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13,
                color: Color(0xFFA5ABB2),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const Text(
              'Meal time',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: AppSpacing.s10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _mealTimes
                  .map(
                    (mealTime) => _MealTimeChip(
                      label: _labelForMealTime(mealTime),
                      selected: _mealTime == mealTime,
                      onTap: () => setState(() => _mealTime = mealTime),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: AppSpacing.s18),
            const Text(
              'Portion consumed',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: AppSpacing.s10),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: const Color(0xFF24272B),
                borderRadius: BorderRadius.circular(AppRadii.r16),
              ),
              child: Row(
                children: [
                  _PortionButton(
                    icon: Icons.remove,
                    onTap: _portionConsumed <= 0.25
                        ? null
                        : () => _nudgePortion(-0.25),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          '${_formatPortion(_portionConsumed)}x',
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          estimatedCalories != null
                              ? '${estimatedCalories.round()} kcal estimated'
                              : 'Calories unavailable',
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontSize: 12,
                            color: Color(0xFFA0A6AD),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _PortionButton(
                    icon: Icons.add,
                    onTap: _portionConsumed >= 4.0
                        ? null
                        : () => _nudgePortion(0.25),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                activeTrackColor: AppColors.primary,
                inactiveTrackColor: const Color(0xFF34393F),
                thumbColor: Colors.white,
                overlayColor: Colors.white10,
              ),
              child: Slider(
                value: _portionConsumed,
                min: 0.25,
                max: 4.0,
                divisions: 15,
                onChanged: _updatePortion,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop(
                    MealLogConfirmationDraft(
                      candidate: candidate,
                      mealTime: _mealTime,
                      portionConsumed: _portionConsumed,
                      logDate: widget.initialLogDate,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.s14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.xl),
                  ),
                ),
                child: const Text(
                  'Confirm and log food',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _labelForMealTime(String mealTime) {
    switch (mealTime) {
      case 'BREAKFAST':
        return 'Breakfast';
      case 'LUNCH':
        return 'Lunch';
      case 'DINNER':
        return 'Dinner';
      case 'SNACK':
        return 'Snack';
      default:
        return mealTime;
    }
  }

  String _formatPortion(double value) {
    if (value == value.truncateToDouble()) {
      return value.toStringAsFixed(0);
    }
    if ((value * 10) == (value * 10).truncateToDouble()) {
      return value.toStringAsFixed(1);
    }
    return value.toStringAsFixed(2);
  }
}

class _MealTimeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MealTimeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s14,
          vertical: AppSpacing.s10,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : const Color(0xFF24272B),
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _PortionButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _PortionButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFF17191C),
            borderRadius: BorderRadius.circular(AppRadii.lg),
          ),
          child: Icon(icon, color: Colors.white),
        ),
      ),
    );
  }
}
