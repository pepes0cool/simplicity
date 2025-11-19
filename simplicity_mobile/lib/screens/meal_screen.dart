import 'package:flutter/material.dart';
import 'package:simplicity_mobile/screens/recipe_screen.dart';

class MealScreen extends StatefulWidget {
  const MealScreen({super.key});

  @override
  State<MealScreen> createState() => _MealScreenState();
}

class _MealScreenState extends State<MealScreen> {
  late final List<_MealCategory> _categories;

  @override
  void initState() {
    super.initState();
    _categories = [
      _MealCategory(
        title: 'Breakfast',
        totalKcal: '530 kcal',
        icon: 'assets/images/meal/breakfast.png',
        meals: [
          _MealItem(
            name: 'Avocado Egg Toast',
            calories: '320kcal',
            protein: '42g',
            carbs: '24g',
            fat: '9g',
            image: 'assets/images/meal/avocado_egg_toast.png',
          ),
          _MealItem(
            name: 'Banana Smoothie',
            calories: '210kcal',
            protein: '26g',
            carbs: '18g',
            fat: '4g',
            image: 'assets/images/meal/banana_smoothie.png',
          ),
        ],
      ),
      _MealCategory(
        title: 'Lunch',
        totalKcal: '530 kcal',
        icon: 'assets/images/meal/lunch.png',
        meals: [
          _MealItem(
            name: 'Grill Chicken Salad',
            calories: '560kcal',
            protein: '62g',
            carbs: '44g',
            fat: '14g',
            image: 'assets/images/meal/grill_chicken_salad.png',
          ),
        ],
      ),
      _MealCategory(
        title: 'Snack',
        totalKcal: '530 kcal',
        icon: 'assets/images/meal/snack.png',
        meals: [
          _MealItem(
            name: 'Greek Yogurt Cup',
            calories: '180kcal',
            protein: '22g',
            carbs: '14g',
            fat: '4g',
            image: 'assets/images/meal/greek_yogurt_cup.png',
          ),
        ],
      ),
      _MealCategory(
        title: 'Dinner',
        totalKcal: '530 kcal',
        icon: 'assets/images/meal/dinner.png',
        meals: [
          _MealItem(
            name: 'Garlic Shrimp Rice',
            calories: '560kcal',
            protein: '62g',
            carbs: '44g',
            fat: '14g',
            image: 'assets/images/meal/garlic_shrimp_rice.png',
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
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
                  onTap: () {
                    Navigator.of(context).push(
                      PageRouteBuilder(
                        pageBuilder: (context, animation, secondaryAnimation) =>
                            const RecipeScreen(),
                        transitionsBuilder: (context, animation,
                            secondaryAnimation, child) {
                          final curvedAnimation = CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeInOut,
                          );
                          return FadeTransition(
                            opacity: curvedAnimation,
                            child: child,
                          );
                        },
                        transitionDuration:
                            const Duration(milliseconds: 250),
                      ),
                    );
                  },
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDD0426),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Center(
                      child: Text(
                        'Generate my day',
                        style: TextStyle(
                          fontFamily: 'Inter',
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
                  onTap: () {},
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2A2D31),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          'assets/images/meal/calories_food.png',
                          width: 20,
                          height: 20,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'View recipe',
                          style: TextStyle(
                            fontFamily: 'Inter',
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
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          ...List.generate(_categories.length, (index) {
            final category = _categories[index];
            return Padding(
              padding: EdgeInsets.only(bottom: index == _categories.length - 1 ? 0 : 14),
              child: _MealCategoryCard(
                category: category,
                onToggle: () {
                  setState(() {
                    category.isExpanded = !category.isExpanded;
                  });
                },
              ),
            );
          }),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildSummaryCard() {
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
              fontFamily: 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Image.asset(
                'assets/images/meal/calories_red.png',
                width: 18,
                height: 18,
              ),
              const SizedBox(width: 6),
              const Text(
                'Calories',
                style: TextStyle(
                  fontFamily: 'Inter',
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
              const Text(
                '1,708 ',
                style: TextStyle(
                  fontFamily: 'Inter',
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
                    fontFamily: 'Inter',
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
                      fontFamily: 'Inter',
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                  Text(
                    '0 burned',
                    style: TextStyle(
                      fontFamily: 'Inter',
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
              fontFamily: 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: const [
              Expanded(
                child: _MacroColumn(
                  icon: 'assets/images/meal/calories_green.png',
                  label: 'Carbs',
                  value: '60/200g',
                  color: Color(0xFF66D167),
                  progress: 0.3,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: _MacroColumn(
                  icon: 'assets/images/meal/Protein.png',
                  label: 'Protein',
                  value: '13/150g',
                  color: Color(0xFFF9C74F),
                  progress: 0.4,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: _MacroColumn(
                  icon: 'assets/images/meal/Fat.png',
                  label: 'Fat',
                  value: '20/60g',
                  color: Color(0xFF4DA1FF),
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
            Image.asset(icon, width: 18, height: 18),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            color: color,
            backgroundColor: const Color(0xFF2D3034),
          ),
        ),
      ],
    );
  }
}

class _MealCategoryCard extends StatelessWidget {
  final _MealCategory category;
  final VoidCallback onToggle;

  const _MealCategoryCard({
    required this.category,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1B1D1F),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: onToggle,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Image.asset(
                    category.icon,
                    width: 28,
                    height: 28,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          category.title,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Total intake ${category.totalKcal}',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            color: Color(0xFFDD0426),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: category.isExpanded ? 0.0 : 0.5,
                    duration: const Duration(milliseconds: 200),
                    child: Image.asset(
                      'assets/images/meal/arrow.png',
                      width: 18,
                      height: 18,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (category.isExpanded)
            Column(
              children: category.meals.map((meal) {
                final isLast =
                    category.meals.indexOf(meal) == category.meals.length - 1;
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    border: isLast
                        ? null
                        : const Border(
                            bottom: BorderSide(color: Color(0xFF2D3034)),
                          ),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: Image.asset(
                          meal.image,
                          width: 56,
                          height: 56,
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
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _MealStat(
                                  icon: 'assets/images/meal/calories_red.png',
                                  value: meal.calories,
                                ),
                                _MealStat(
                                  icon: 'assets/images/meal/Protein.png',
                                  value: meal.protein,
                                ),
                                _MealStat(
                                  icon: 'assets/images/meal/calories_green.png',
                                  value: meal.carbs,
                                ),
                                _MealStat(
                                  icon: 'assets/images/meal/Fat.png',
                                  value: meal.fat,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}

class _MealStat extends StatelessWidget {
  final String icon;
  final String value;

  const _MealStat({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset(icon, width: 16, height: 16),
        const SizedBox(width: 4),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _MealCategory {
  final String title;
  final String totalKcal;
  final String icon;
  final List<_MealItem> meals;
  bool isExpanded;

  _MealCategory({
    required this.title,
    required this.totalKcal,
    required this.icon,
    required this.meals,
    this.isExpanded = true,
  });
}

class _MealItem {
  final String name;
  final String calories;
  final String protein;
  final String carbs;
  final String fat;
  final String image;

  const _MealItem({
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.image,
  });
}
