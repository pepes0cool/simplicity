import 'package:flutter/material.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/nutrition.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/widgets/app_bottom_nav.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';

class RecipeDetailScreen extends StatefulWidget {
  final FoodSearchItem food;

  const RecipeDetailScreen({super.key, required this.food});

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  bool _logging = false;

  @override
  Widget build(BuildContext context) {
    final food = widget.food;
    final portionNotes = food.portionDescription
        .where((item) => item.trim().isNotEmpty)
        .toList();
    final ingredients = food.ingredients
        .where((item) => item.trim().isNotEmpty)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeaderWithHero(context),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildMacroRow(),
                    const SizedBox(height: AppSpacing.lg),
                    _buildAddToDayButton(),
                    const SizedBox(height: AppSpacing.md),
                    _buildMetaCard(portionNotes),
                    const SizedBox(height: AppSpacing.md),
                    _buildIngredientList(ingredients),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: 2,
        onChanged: (index) {
          DashboardScreen.switchToExistingTab(context, index);
        },
      ),
    );
  }

  Widget _buildHeaderWithHero(BuildContext context) {
    final food = widget.food;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      decoration: const BoxDecoration(
        color: Color(0xFF2A2D31),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(AppRadii.r32),
          bottomRight: Radius.circular(AppRadii.r32),
        ),
      ),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: const Icon(
                    Icons.arrow_back_ios_new,
                    color: Colors.white,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 36),
                child: Text(
                  food.name.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                color: const Color(0xFF1E2023),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white12, width: 2),
              ),
              child: ClipOval(
                child: AppNetworkImage(
                  imageUrl: ApiService.resolveFoodImageUrl(food.imageUrl),
                  fit: BoxFit.cover,
                  fallback: const _FoodHeroFallback(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMacroRow() {
    final food = widget.food;
    final tiles = [
      _MacroTile(
        icon: Assets.images.meal.caloriesRed,
        label: 'Calories',
        value: '${_formatMacro(food.calories)} kcal',
        color: AppColors.primary,
      ),
      _MacroTile(
        icon: Assets.images.meal.caloriesGreen,
        label: 'Carbs',
        value: '${_formatMacro(food.carbsG)} g',
        color: AppColors.success,
      ),
      _MacroTile(
        icon: Assets.images.meal.protein,
        label: 'Protein',
        value: '${_formatMacro(food.proteinG)} g',
        color: const Color(0xFFF9C74F),
      ),
      _MacroTile(
        icon: Assets.images.meal.fat,
        label: 'Fat',
        value: '${_formatMacro(food.fatG)} g',
        color: const Color(0xFF4DA1FF),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 8 * 3) / 2;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: tiles
              .map((tile) => SizedBox(width: itemWidth, child: tile))
              .toList(),
        );
      },
    );
  }

  Widget _buildMetaCard(List<String> portionNotes) {
    final food = widget.food;
    final category = food.category?.trim();
    final cookingMethod = food.cookingMethod?.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2023),
        borderRadius: BorderRadius.circular(AppRadii.r16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Details',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (category != null && category.isNotEmpty)
            _MetaLine(label: 'Category', value: _prettyTag(category)),
          if (cookingMethod != null && cookingMethod.isNotEmpty)
            _MetaLine(label: 'Cooking', value: cookingMethod),
          if (portionNotes.isNotEmpty)
            _MetaLine(label: 'Portions', value: portionNotes.join(', ')),
          if ((category == null || category.isEmpty) &&
              (cookingMethod == null || cookingMethod.isEmpty) &&
              portionNotes.isEmpty)
            const Text(
              'No additional metadata available for this food item yet.',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13,
                height: 1.5,
                color: Colors.white70,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildIngredientList(List<String> ingredients) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ingredients',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (ingredients.isEmpty)
            const Text(
              'No ingredient list was provided for this food entry.',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 14,
                color: Colors.white70,
                height: 1.4,
              ),
            )
          else
            ...ingredients.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '• $item',
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    color: Colors.white70,
                    height: 1.4,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAddToDayButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _logging ? null : _openAddToDaySheet,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.xl),
          ),
        ),
        icon: _logging
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.add_circle_outline),
        label: Text(
          _logging ? 'Adding...' : 'Add to my day',
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Future<void> _openAddToDaySheet() async {
    if (_logging) return;
    final draft = await showModalBottomSheet<_FoodLogDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _FoodLogSheet(
          food: widget.food,
          initialLogDate: DateTime.now(),
          initialMealTime: _suggestMealTimeForNow(),
        );
      },
    );
    if (!mounted || draft == null) return;

    setState(() => _logging = true);
    try {
      final entry = await ApiService.logFood(
        ManualNutritionLogRequest(
          foodId: widget.food.id,
          logDate: draft.logDate,
          mealTime: draft.mealTime,
          portionConsumed: draft.portionConsumed,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${entry.name} added to ${_labelForMealTime(draft.mealTime).toLowerCase()}.',
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to log that food right now. $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _logging = false);
      }
    }
  }

  String _suggestMealTimeForNow() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'BREAKFAST';
    if (hour < 16) return 'LUNCH';
    if (hour < 21) return 'DINNER';
    return 'SNACK';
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
}

class _FoodLogDraft {
  final String mealTime;
  final double portionConsumed;
  final DateTime logDate;

  const _FoodLogDraft({
    required this.mealTime,
    required this.portionConsumed,
    required this.logDate,
  });
}

class _FoodLogSheet extends StatefulWidget {
  final FoodSearchItem food;
  final DateTime initialLogDate;
  final String initialMealTime;

  const _FoodLogSheet({
    required this.food,
    required this.initialLogDate,
    required this.initialMealTime,
  });

  @override
  State<_FoodLogSheet> createState() => _FoodLogSheetState();
}

class _FoodLogSheetState extends State<_FoodLogSheet> {
  static const List<String> _mealTimes = [
    'BREAKFAST',
    'LUNCH',
    'DINNER',
    'SNACK',
  ];

  late String _mealTime;
  double _portionConsumed = 1.0;

  @override
  void initState() {
    super.initState();
    _mealTime = _mealTimes.contains(widget.initialMealTime)
        ? widget.initialMealTime
        : _mealTimes.first;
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
    final estimatedCalories = widget.food.calories != null
        ? widget.food.calories! * _portionConsumed
        : null;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.xl),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Log food',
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
              Text(
                widget.food.name,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: AppSpacing.s6),
              Text(
                _prettyTag(widget.food.category ?? 'UNKNOWN'),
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
                      _FoodLogDraft(
                        mealTime: _mealTime,
                        portionConsumed: _portionConsumed,
                        logDate: widget.initialLogDate,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.s14,
                    ),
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
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.s10,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withValues(alpha: 0.2) : null,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(
            color: selected
                ? AppColors.primary
                : Colors.white.withValues(alpha: 0.12),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.primary : Colors.white70,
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
    final enabled = onTap != null;
    return Material(
      color: enabled ? const Color(0xFF2D3136) : const Color(0xFF24272B),
      borderRadius: BorderRadius.circular(AppRadii.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: enabled ? Colors.white : Colors.white24),
        ),
      ),
    );
  }
}

class _MacroTile extends StatelessWidget {
  final SvgGenImage icon;
  final String label;
  final String value;
  final Color color;

  const _MacroTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.md,
        horizontal: AppSpacing.s14,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2023),
        borderRadius: BorderRadius.circular(AppRadii.r16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              icon.svg(width: 16, height: 16),
              const SizedBox(width: AppSpacing.s6),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  final String label;
  final String value;

  const _MetaLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13,
                height: 1.5,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FoodHeroFallback extends StatelessWidget {
  const _FoodHeroFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF24272B),
      child: const Center(
        child: Icon(Icons.restaurant_menu, color: Colors.white70, size: 54),
      ),
    );
  }
}

String _prettyTag(String raw) {
  return raw
      .split('_')
      .map((part) {
        if (part.isEmpty) return '';
        final lower = part.toLowerCase();
        return lower[0].toUpperCase() + lower.substring(1);
      })
      .join(' ');
}

String _formatMacro(double? value) {
  if (value == null) return '0';
  if (value == value.truncateToDouble()) {
    return value.toStringAsFixed(0);
  }
  return value.toStringAsFixed(1);
}

String _formatPortion(double value) {
  if (value == value.truncateToDouble()) {
    return value.toStringAsFixed(0);
  }
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}
