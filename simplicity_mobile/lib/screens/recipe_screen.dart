import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/recipe_item.dart';
import 'package:simplicity_mobile/screens/recipe_detail_screen.dart';

class RecipeScreen extends StatefulWidget {
  const RecipeScreen({super.key});

  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final List<String> _filters = ['All', 'Breakfast', 'Lunch', 'Dinner', 'Snack'];
  int _selectedFilter = 0;

  late final List<RecipeItem> _recipes;

  @override
  void initState() {
    super.initState();
    _recipes = [
      RecipeItem(
        name: 'Avocado Egg Toast',
        category: 'Breakfast',
        image: 'assets/images/meal/avocado_egg_toast.png',
        ingredients: const [
          '1 slice whole-grain bread',
          '1/2 avocado',
          '1 egg',
          'Salt & pepper',
        ],
      ),
      RecipeItem(
        name: 'Mushroom Light Salad',
        category: 'Lunch',
        image: 'assets/images/meal/mushroom_light _salad.png',
        ingredients: const [
          'Sautéed mushrooms',
          'Fresh greens',
          'Cherry tomatoes',
          'Balsamic drizzle',
        ],
      ),
      RecipeItem(
        name: 'Fruit Mixed Salad',
        category: 'Snack',
        image: 'assets/images/meal/fruit_mixed_salad.png',
        ingredients: const [
          'Mixed berries',
          'Kiwi slices',
          'Greek yogurt',
        ],
      ),
      RecipeItem(
        name: 'Strawberry Detox Smoothie',
        category: 'Breakfast',
        image: 'assets/images/meal/strawberry_detox.png',
        ingredients: const [
          'Strawberries',
          'Banana',
          'Almond milk',
          'Honey',
        ],
      ),
      RecipeItem(
        name: 'Protein Oat Bowl',
        category: 'Breakfast',
        image: 'assets/images/meal/protein_oat_bowl.png',
      ),
      RecipeItem(
        name: 'Chickpea Green Bean Rice',
        category: 'Lunch',
        image: 'assets/images/meal/chickpea_fresh_salad.png',
      ),
      RecipeItem(
        name: 'Turkey Quinoa Salad',
        category: 'Dinner',
        image: 'assets/images/meal/turkey_quinn.png',
      ),
      RecipeItem(
        name: 'Tuna Brown Rice',
        category: 'Dinner',
        image: 'assets/images/meal/tuna_brown_rice.png',
      ),
      RecipeItem(
        name: 'Chickpea Fresh Salad',
        category: 'Lunch',
        image: 'assets/images/meal/chickpea_fresh_salad.png',
      ),
      RecipeItem(
        name: 'Greek Yogurt Cup',
        category: 'Snack',
        image: 'assets/images/meal/greek_yogurt_cup.png',
      ),
      RecipeItem(
        name: 'Garlic Shrimp Rice',
        category: 'Dinner',
        image: 'assets/images/meal/garlic_shrimp_rice.png',
      ),
    ];
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<RecipeItem> get _filteredRecipes {
    final query = _searchController.text.toLowerCase();
    return _recipes.where((recipe) {
      final matchesFilter = _selectedFilter == 0 ||
          recipe.category.toLowerCase() ==
              _filters[_selectedFilter].toLowerCase();
      final matchesSearch = recipe.name.toLowerCase().contains(query);
      return matchesFilter && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111315),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            const SizedBox(height: 12),
            _buildSearchBar(),
            const SizedBox(height: 12),
            _buildFilterChips(),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                physics: const BouncingScrollPhysics(),
                itemCount: _filteredRecipes.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final recipe = _filteredRecipes[index];
                  return GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        PageRouteBuilder(
                          pageBuilder:
                              (context, animation, secondaryAnimation) =>
                                  RecipeDetailScreen(recipe: recipe),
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
                    child: _RecipeCard(recipe: recipe),
                  );
                },
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton.icon(
                onPressed: () {},
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.expand_more, color: Colors.white),
                label: const Text(
                  'Load more',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
            ),
          ),
          const Text(
            'RECIPE',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF51565B)),
        ),
        child: Row(
          children: [
            const Icon(Icons.search, color: Colors.white70),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Search....',
                  hintStyle: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    color: Color(0xFF8C9198),
                  ),
                  border: InputBorder.none,
                ),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  color: Colors.white,
                ),
              ),
            ),
            const Icon(Icons.tune, color: Colors.white70),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: _filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final selected = index == _selectedFilter;
          return GestureDetector(
            onTap: () => setState(() => _selectedFilter = index),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFF4A4E57) : Colors.transparent,
                border: Border.all(
                  color: selected
                      ? Colors.transparent
                      : const Color(0xFF4A4E57),
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  _filters[index],
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  final RecipeItem recipe;

  const _RecipeCard({required this.recipe});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1D1F),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: Image.asset(
              recipe.image,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  recipe.name,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _RecipeStat(
                      icon: 'assets/images/meal/calories_red.png',
                      label: recipe.calories,
                    ),
                    _RecipeStat(
                      icon: 'assets/images/meal/Protein.png',
                      label: recipe.protein,
                    ),
                    _RecipeStat(
                      icon: 'assets/images/meal/calories_green.png',
                      label: recipe.carbs,
                    ),
                    _RecipeStat(
                      icon: 'assets/images/meal/Fat.png',
                      label: recipe.fat,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecipeStat extends StatelessWidget {
  final String icon;
  final String label;

  const _RecipeStat({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset(icon, width: 16, height: 16),
        const SizedBox(width: 4),
        Text(
          label,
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
