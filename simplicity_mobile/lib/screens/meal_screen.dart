import 'package:flutter/material.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/ai_plan.dart';
import 'package:simplicity_mobile/screens/recipe_screen.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:flutter_svg/flutter_svg.dart';

class MealScreen extends StatefulWidget {
  const MealScreen({super.key});

  @override
  State<MealScreen> createState() => _MealScreenState();
}

class _MealScreenState extends State<MealScreen> {
  List<MealPlanDay>? _categories;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadMeals();
  }

  Future<void> _loadMeals() async {
    setState(() => _loading = true);
    final seeded = await AiPersonalizationService.seedMeals();
    if (!mounted) return;
    setState(() {
      _categories = seeded;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final meals = _categories;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSummaryCard(),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _loading ? null : _loadMeals,
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDD0426),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        _loading ? 'Generating...' : 'Generate my day',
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
                    Navigator.of(context)
                        .push(softFadeSlideRoute(const RecipeScreen()));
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
          ),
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
          if (_loading || meals == null)
            ...List.generate(
              3,
              (index) => _SkeletonMealCard(isLast: index == 2),
            )
          else
            ...List.generate(meals.length, (index) {
              final category = meals[index];
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == meals.length - 1 ? 0 : 14,
                ),
                child: _MealCategoryCard(category: category),
              );
            }),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildSummaryCard() {
    final plan = AiPersonalizationService.cachedPlan;
    final targets = plan?.targets;
    final caloriesLeft = targets != null ? '${targets.calories - 93} ' : '1,708 ';
    final protein = targets?.protein ?? 150;
    final carbs = targets?.carbs ?? 200;
    final fat = targets?.fat ?? 60;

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
                caloriesLeft,
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(
                  'left',
                  style: TextStyle(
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
                children: const [
                  Text(
                    '93 eaten',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                  Text(
                    '0 burned',
                    style: TextStyle(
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
                widthFactor: 0.85,
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
              FractionallySizedBox(
                widthFactor: 0.45,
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
                  value: '60/${carbs}g',
                  color: const Color(0xFF66D167),
                  progress: 0.3,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MacroColumn(
                  icon: 'assets/images/meal/Protein.svg',
                  label: 'Protein',
                  value: '13/${protein}g',
                  color: const Color(0xFFF9C74F),
                  progress: 0.4,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MacroColumn(
                  icon: 'assets/images/meal/Fat.svg',
                  label: 'Fat',
                  value: '20/${fat}g',
                  color: const Color(0xFF4DA1FF),
                  progress: 0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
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
  final MealPlanDay category;

  const _MealCategoryCard({required this.category});

  @override
  Widget build(BuildContext context) {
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
                category.title,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              Text(
                '${category.totalKcal} kcal',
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
            children: category.meals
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
}

class _MealRow extends StatelessWidget {
  final MealItem meal;

  const _MealRow({required this.meal});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.asset(
            meal.image,
            width: 68,
            height: 68,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                meal.name,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                meal.calories,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 12,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  _tag('P', meal.protein),
                  const SizedBox(width: 6),
                  _tag('C', meal.carbs),
                  const SizedBox(width: 6),
                  _tag('F', meal.fat),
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
        color: Colors.white.withOpacity(0.08),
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
          children: [
            Row(
              children: [
                _shimmer(width: 120, height: 16),
                const Spacer(),
                _shimmer(width: 60, height: 14),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _shimmer(width: 68, height: 68, radius: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _shimmer(width: 140, height: 12),
                      const SizedBox(height: 6),
                      _shimmer(width: 120, height: 10),
                      const SizedBox(height: 6),
                      _shimmer(width: 100, height: 10),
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

  Widget _shimmer({required double width, required double height, double radius = 8}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(radius),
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
    return SvgPicture.asset(asset,
        width: size,
        height: size,
        colorFilter:
            const ColorFilter.mode(Colors.white, BlendMode.srcIn));
  }
}
