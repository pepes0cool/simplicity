import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/recipe_item.dart';
import 'package:simplicity_mobile/screens/recipe_detail_screen.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class RecipeScreen extends StatefulWidget {
  const RecipeScreen({super.key});

  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final List<String> _filters = [
    'All',
    'Breakfast',
    'Lunch',
    'Dinner',
    'Snack',
  ];
  int _selectedFilter = 0;
  String _searchQuery = '';
  Timer? _searchDebounce;

  late final List<RecipeItem> _recipes;

  @override
  void initState() {
    super.initState();
    _recipes = [
      RecipeItem(
        name: 'Avocado Egg Toast',
        category: 'Breakfast',
        image: Assets.images.meal.avocadoEggToastPng,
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
        image: Assets.images.meal.mushroomLightSaladPng,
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
        image: Assets.images.meal.fruitMixedSaladPng,
        ingredients: const ['Mixed berries', 'Kiwi slices', 'Greek yogurt'],
      ),
      RecipeItem(
        name: 'Strawberry Detox Smoothie',
        category: 'Breakfast',
        image: Assets.images.meal.strawberryDetoxPng,
        ingredients: const ['Strawberries', 'Banana', 'Almond milk', 'Honey'],
      ),
      RecipeItem(
        name: 'Protein Oat Bowl',
        category: 'Breakfast',
        image: Assets.images.meal.proteinOatBowlPng,
      ),
      RecipeItem(
        name: 'Chickpea Green Bean Rice',
        category: 'Lunch',
        image: Assets.images.meal.chickpeaFreshSaladPng,
      ),
      RecipeItem(
        name: 'Turkey Quinoa Salad',
        category: 'Dinner',
        image: Assets.images.meal.turkeyQuinnPng,
      ),
      RecipeItem(
        name: 'Tuna Brown Rice',
        category: 'Dinner',
        image: Assets.images.meal.tunaBrownRicePng,
      ),
      RecipeItem(
        name: 'Chickpea Fresh Salad',
        category: 'Lunch',
        image: Assets.images.meal.chickpeaFreshSaladPng,
      ),
      RecipeItem(
        name: 'Greek Yogurt Cup',
        category: 'Snack',
        image: Assets.images.meal.greekYogurtCupPng,
      ),
      RecipeItem(
        name: 'Garlic Shrimp Rice',
        category: 'Dinner',
        image: Assets.images.meal.garlicShrimpRicePng,
      ),
    ];
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<RecipeItem> get _filteredRecipes {
    final query = _searchQuery;
    return _recipes.where((recipe) {
      final matchesFilter =
          _selectedFilter == 0 ||
          recipe.category.toLowerCase() ==
              _filters[_selectedFilter].toLowerCase();
      final matchesSearch = recipe.name.toLowerCase().contains(query);
      return matchesFilter && matchesSearch;
    }).toList();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      setState(() => _searchQuery = value.toLowerCase().trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            const SizedBox(height: AppSpacing.sm),
            _buildSearchBar(),
            const SizedBox(height: AppSpacing.sm),
            _buildFilterChips(),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                physics: const BouncingScrollPhysics(),
                itemCount: _filteredRecipes.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final recipe = _filteredRecipes[index];
                  return GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        softFadeSlideRoute(RecipeDetailScreen(recipe: recipe)),
                      );
                    },
                    child: _RecipeCard(recipe: recipe),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Center(
              child: TextButton.icon(
                onPressed: () {},
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                icon: const Icon(Icons.expand_more, color: Colors.white),
                label: const Text(
                  'Load more',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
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

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: const Color(0xFF51565B)),
        ),
        child: Row(
          children: [
            const Icon(Icons.search, color: Colors.white70),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                decoration: const InputDecoration(
                  hintText: 'Search....',
                  hintStyle: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    color: Color(0xFF8C9198),
                  ),
                  border: InputBorder.none,
                ),
                style: const TextStyle(
                  fontFamily: 'Barlow',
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
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        scrollDirection: Axis.horizontal,
        itemCount: _filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final selected = index == _selectedFilter;
          return GestureDetector(
            onTap: () => setState(() => _selectedFilter = index),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFF4A4E57) : Colors.transparent,
                border: Border.all(
                  color: selected
                      ? Colors.transparent
                      : const Color(0xFF4A4E57),
                ),
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: Center(
                child: Text(
                  _filters[index],
                  style: TextStyle(
                    fontFamily: 'Barlow',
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
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.r16),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.r32),
            child: recipe.image.image(width: 64, height: 64, fit: BoxFit.cover),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  recipe.name,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _RecipeStat(
                      icon: Assets.images.meal.caloriesRed,
                      label: recipe.calories,
                    ),
                    _RecipeStat(
                      icon: Assets.images.meal.protein,
                      label: recipe.protein,
                    ),
                    _RecipeStat(
                      icon: Assets.images.meal.caloriesGreen,
                      label: recipe.carbs,
                    ),
                    _RecipeStat(
                      icon: Assets.images.meal.fat,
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
  final SvgGenImage icon;
  final String label;

  const _RecipeStat({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        icon.svg(width: 16, height: 16),
        const SizedBox(width: AppSpacing.xxs),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 12,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}
