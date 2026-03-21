import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/nutrition.dart';
import 'package:simplicity_mobile/screens/meal_photo_analysis_screen.dart';
import 'package:simplicity_mobile/screens/recipe_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class MealScreen extends StatefulWidget {
  const MealScreen({super.key});

  @override
  State<MealScreen> createState() => _MealScreenState();
}

class _MealScreenState extends State<MealScreen> {
  DailyNutritionDiary? _diary;
  bool _loading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadDiary();
  }

  Future<void> _loadDiary({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _loading = true;
        _errorMessage = null;
      });
    } else {
      setState(() => _errorMessage = null);
    }

    try {
      final diary = await ApiService.getDailyNutritionDiary(
        date: DateTime.now(),
      );
      if (!mounted) return;
      setState(() {
        _diary = diary;
        _loading = false;
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = 'Unable to load your meal diary. $error';
      });
    }
  }

  Future<void> _openPhotoAnalysis() async {
    await Navigator.of(
      context,
    ).push(softFadeSlideRoute(const MealPhotoAnalysisScreen()));
    if (!mounted) return;
    await _loadDiary(showLoading: false);
  }

  @override
  Widget build(BuildContext context) {
    final diary = _diary;
    final meals = diary?.meals ?? const <NutritionMealGroup>[];

    return RefreshIndicator(
      color: const Color(0xFFDD0426),
      backgroundColor: const Color(0xFF1B1D1F),
      onRefresh: () => _loadDiary(showLoading: false),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_loading && diary == null)
              const _SummarySkeletonCard()
            else
              _buildSummaryCard(diary?.summary),
            const SizedBox(height: 16),
            _buildActionsRow(),
            const SizedBox(height: 12),
            _buildScanEntry(),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              _buildErrorCard(),
            ],
            const SizedBox(height: 24),
            const Text(
              'Today meals',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            if (_loading && diary == null)
              ...List.generate(
                3,
                (index) => _SkeletonMealCard(isLast: index == 2),
              )
            else if (meals.isEmpty)
              _buildEmptyState()
            else
              ...List.generate(meals.length, (index) {
                final mealGroup = meals[index];
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == meals.length - 1 ? 0 : 14,
                  ),
                  child: _MealCategoryCard(category: mealGroup),
                );
              }),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildActionsRow() {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: _loading ? null : _loadDiary,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFDD0426),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  _loading ? 'Refreshing...' : 'Refresh diary',
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GestureDetector(
            onTap: () {
              Navigator.of(
                context,
              ).push(softFadeSlideRoute(const RecipeScreen()));
            },
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFF2A2D31),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Assets.images.meal.caloriesFood.svg(
                    width: 20,
                    height: 20,
                    colorFilter: const ColorFilter.mode(
                      Colors.white,
                      BlendMode.srcIn,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'View recipe',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScanEntry() {
    return GestureDetector(
      onTap: _openPhotoAnalysis,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF15181B),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF2A2D31)),
        ),
        child: const Row(
          children: [
            Icon(Icons.camera_alt_outlined, color: Color(0xFFDD0426), size: 20),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Analyze a meal photo',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: Colors.white54, size: 14),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A1619),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF63343B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Diary unavailable',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _errorMessage!,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              height: 1.4,
              color: Color(0xFFE7C0C7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1D1F),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'No meals logged yet',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Scan a meal photo or log food from the next nutrition flow to populate today\'s diary.',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              height: 1.45,
              color: Color(0xFFB1B6BC),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(DailyNutritionSummary? summary) {
    final caloriesConsumed = summary?.caloriesConsumed ?? 0;
    final caloriesPlanned = summary?.caloriesPlanned ?? 0;
    final caloriesHasPlan = caloriesPlanned > 0;
    final headlineCalories = caloriesHasPlan
        ? math.max(caloriesPlanned - caloriesConsumed, 0)
        : caloriesConsumed;
    final headlineLabel = caloriesHasPlan ? 'left' : 'eaten';
    final barBaseline = math.max(
      math.max(caloriesPlanned, caloriesConsumed),
      1,
    );
    final plannedFactor = caloriesHasPlan ? caloriesPlanned / barBaseline : 1.0;
    final consumedFactor = caloriesConsumed / barBaseline;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1D1F),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Today's summary",
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Assets.images.meal.caloriesRed.svg(width: 18, height: 18),
              const SizedBox(width: 6),
              const Text(
                'Calories',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFDD0426),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${headlineCalories.round()} ',
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  headlineLabel,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.white70,
                  ),
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${caloriesConsumed.round()} eaten',
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                  Text(
                    caloriesHasPlan
                        ? '${caloriesPlanned.round()} planned'
                        : 'No planned meals',
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Stack(
            children: [
              Container(
                height: 10,
                decoration: BoxDecoration(
                  color: const Color(0xFF2D3034),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              FractionallySizedBox(
                widthFactor: plannedFactor.clamp(0.0, 1.0),
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
              FractionallySizedBox(
                widthFactor: consumedFactor.clamp(0.0, 1.0),
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDD0426),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: Color(0xFF2D3034)),
          const SizedBox(height: 16),
          const Text(
            'Macronutrients',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _MacroColumn(
                  icon: 'assets/images/meal/calories_green.svg',
                  label: 'Carbs',
                  value: _macroValue(
                    consumed: summary?.carbsConsumed ?? 0,
                    planned: summary?.carbsPlanned ?? 0,
                  ),
                  color: const Color(0xFF66D167),
                  progress: _macroProgress(
                    consumed: summary?.carbsConsumed ?? 0,
                    planned: summary?.carbsPlanned ?? 0,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MacroColumn(
                  icon: 'assets/images/meal/Protein.svg',
                  label: 'Protein',
                  value: _macroValue(
                    consumed: summary?.proteinConsumed ?? 0,
                    planned: summary?.proteinPlanned ?? 0,
                  ),
                  color: const Color(0xFFF9C74F),
                  progress: _macroProgress(
                    consumed: summary?.proteinConsumed ?? 0,
                    planned: summary?.proteinPlanned ?? 0,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MacroColumn(
                  icon: 'assets/images/meal/Fat.svg',
                  label: 'Fat',
                  value: _macroValue(
                    consumed: summary?.fatConsumed ?? 0,
                    planned: summary?.fatPlanned ?? 0,
                  ),
                  color: const Color(0xFF4DA1FF),
                  progress: _macroProgress(
                    consumed: summary?.fatConsumed ?? 0,
                    planned: summary?.fatPlanned ?? 0,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _macroValue({required double consumed, required double planned}) {
    if (planned > 0) {
      return '${consumed.round()}/${planned.round()}g';
    }
    return '${consumed.round()}g';
  }

  double _macroProgress({required double consumed, required double planned}) {
    final baseline = math.max(math.max(consumed, planned), 1);
    return consumed / baseline;
  }
}

class _MacroColumn extends StatelessWidget {
  final String icon;
  final String label;
  final String value;
  final double progress;
  final Color color;

  const _MacroColumn({
    required this.icon,
    required this.label,
    required this.value,
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _SvgIcon(asset: icon, size: 18),
            const SizedBox(width: 6),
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
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 13,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        Stack(
          children: [
            Container(
              height: 8,
              decoration: BoxDecoration(
                color: Colors.white12,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            FractionallySizedBox(
              widthFactor: progress.clamp(0.0, 1.0),
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MealCategoryCard extends StatelessWidget {
  final NutritionMealGroup category;

  const _MealCategoryCard({required this.category});

  @override
  Widget build(BuildContext context) {
    final totalCalories = category.items.fold<double>(
      0,
      (sum, item) => sum + item.calories,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1D1F),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _mealTimeLabel(category.mealTime),
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              Text(
                '${totalCalories.round()} kcal',
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Column(
            children: category.items
                .map(
                  (meal) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _MealRow(meal: meal),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  String _mealTimeLabel(String mealTime) {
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
        return mealTime.replaceAll('_', ' ');
    }
  }
}

class _MealRow extends StatelessWidget {
  final NutritionLogEntry meal;

  const _MealRow({required this.meal});

  @override
  Widget build(BuildContext context) {
    final imageUrl = ApiService.resolveImageUrl(meal.imageUrl);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MealImage(imageUrl: imageUrl),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      meal.name,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusPill(status: meal.status),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${meal.calories.round()} kcal • ${_formatPortion(meal.portionConsumed)}x portion',
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 12,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  _tag('P', '${meal.protein.round()}g'),
                  const SizedBox(width: 6),
                  _tag('C', '${meal.carbs.round()}g'),
                  const SizedBox(width: 6),
                  _tag('F', '${meal.fat.round()}g'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tag(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label $value',
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 11,
          color: Colors.white,
        ),
      ),
    );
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

class _MealImage extends StatelessWidget {
  final String? imageUrl;

  const _MealImage({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final image = imageUrl;
    if (image != null && image.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          image,
          width: 68,
          height: 68,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              const _MealImageFallback(),
        ),
      );
    }
    return const _MealImageFallback();
  }
}

class _MealImageFallback extends StatelessWidget {
  const _MealImageFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        color: const Color(0xFF24272B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.restaurant_menu, color: Colors.white70, size: 26),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String status;

  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final isLogged = status == 'LOGGED';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: isLogged ? const Color(0xFF173B22) : const Color(0xFF32353A),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isLogged ? 'Logged' : 'Planned',
        style: TextStyle(
          fontFamily: 'Barlow',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: isLogged ? const Color(0xFF87E59D) : Colors.white70,
        ),
      ),
    );
  }
}

class _SummarySkeletonCard extends StatelessWidget {
  const _SummarySkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1D1F),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          _SkeletonBar(width: 130, height: 14),
          SizedBox(height: 18),
          _SkeletonBar(width: 90, height: 14),
          SizedBox(height: 16),
          _SkeletonBar(width: 180, height: 32),
          SizedBox(height: 14),
          _SkeletonBar(width: double.infinity, height: 10, radius: 20),
          SizedBox(height: 18),
          Divider(color: Color(0xFF2D3034)),
          SizedBox(height: 18),
          _SkeletonBar(width: 120, height: 14),
          SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _SkeletonMetricColumn()),
              SizedBox(width: 12),
              Expanded(child: _SkeletonMetricColumn()),
              SizedBox(width: 12),
              Expanded(child: _SkeletonMetricColumn()),
            ],
          ),
        ],
      ),
    );
  }
}

class _SkeletonMetricColumn extends StatelessWidget {
  const _SkeletonMetricColumn();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SkeletonBar(width: 70, height: 12),
        SizedBox(height: 8),
        _SkeletonBar(width: 60, height: 12),
        SizedBox(height: 8),
        _SkeletonBar(width: double.infinity, height: 8, radius: 12),
      ],
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  final double width;
  final double height;
  final double radius;

  const _SkeletonBar({
    required this.width,
    required this.height,
    this.radius = 8,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class _SkeletonMealCard extends StatelessWidget {
  final bool isLast;

  const _SkeletonMealCard({required this.isLast});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1D1F),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: const [
            Row(
              children: [
                _SkeletonBar(width: 120, height: 16),
                Spacer(),
                _SkeletonBar(width: 60, height: 14),
              ],
            ),
            SizedBox(height: 12),
            Row(
              children: [
                _SkeletonBar(width: 68, height: 68, radius: 12),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SkeletonBar(width: 140, height: 12),
                      SizedBox(height: 6),
                      _SkeletonBar(width: 120, height: 10),
                      SizedBox(height: 6),
                      _SkeletonBar(width: 100, height: 10),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SvgIcon extends StatelessWidget {
  final String asset;
  final double size;

  const _SvgIcon({required this.asset, required this.size});

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      asset,
      width: size,
      height: size,
      colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
    );
  }
}
