import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/recipe_item.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';

class RecipeDetailScreen extends StatelessWidget {
  final RecipeItem recipe;

  const RecipeDetailScreen({super.key, required this.recipe});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111315),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeaderWithHero(context),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildMacroRow(),
                    const SizedBox(height: 24),
                    _buildAddToDayButton(),
                    const SizedBox(height: 16),
                    _buildIngredientList(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _BottomNavBar(
        currentIndex: 2,
        onItemSelected: (index) {
          Navigator.of(context).pushAndRemoveUntil(
            PageRouteBuilder(
              pageBuilder: (context, animation, secondaryAnimation) =>
                  DashboardScreen(initialIndex: index),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                final curved = CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeInOut,
                );
                return FadeTransition(opacity: curved, child: child);
              },
              transitionDuration: const Duration(milliseconds: 250),
            ),
            (route) => false,
          );
        },
      ),
    );
  }

  Widget _buildHeaderWithHero(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      decoration: const BoxDecoration(
        color: Color(0xFF2A2D31),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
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
                  child:
                      const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                ),
              ),
              Text(
                recipe.name.toUpperCase(),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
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
                child: Image.asset(
                  recipe.image,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMacroRow() {
    final tiles = [
      _MacroTile(
        icon: 'assets/images/meal/calories_red.png',
        label: 'Calories',
        value: recipe.calories,
        color: const Color(0xFFDD0426),
      ),
      _MacroTile(
        icon: 'assets/images/meal/calories_green.png',
        label: 'Carbs',
        value: recipe.carbs,
        color: const Color(0xFF66D167),
      ),
      _MacroTile(
        icon: 'assets/images/meal/Protein.png',
        label: 'Protein',
        value: recipe.protein,
        color: const Color(0xFFF9C74F),
      ),
      _MacroTile(
        icon: 'assets/images/meal/Fat.png',
        label: 'Fat',
        value: recipe.fat,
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
              .map(
                (tile) => SizedBox(
                  width: itemWidth,
                  child: tile,
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildAddToDayButton() {
    return GestureDetector(
      onTap: () {},
      child: Container(
        width: double.infinity,
        height: 50,
        decoration: BoxDecoration(
          color: const Color(0xFFDD0426),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add, color: Colors.white),
              SizedBox(width: 8),
              Text(
                'Add to my day',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIngredientList() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ingredients',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          ...recipe.ingredients.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '• $item',
                style: const TextStyle(
                  fontFamily: 'Inter',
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
}

class _MacroTile extends StatelessWidget {
  final String icon;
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
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2023),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Image.asset(icon, width: 16, height: 16),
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
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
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
}

class _BottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onItemSelected;

  const _BottomNavBar({
    required this.currentIndex,
    required this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      _BottomItem(
        label: 'Home',
        activeAsset: 'assets/images/home/red.png',
        inactiveAsset: 'assets/images/home/white.png',
      ),
      _BottomItem(
        label: 'Workouts',
        activeAsset: 'assets/images/workout/red.png',
        inactiveAsset: 'assets/images/workout/white.png',
      ),
      _BottomItem(
        label: 'Meal plans',
        activeAsset: 'assets/images/meal/red.png',
        inactiveAsset: 'assets/images/meal/white.png',
      ),
      _BottomItem(
        label: 'Community',
        activeAsset: 'assets/images/community/red.png',
        inactiveAsset: 'assets/images/community/white.png',
      ),
      _BottomItem(
        label: 'Profile',
        activeAsset: 'assets/images/profile/red.png',
        inactiveAsset: 'assets/images/profile/white.png',
      ),
    ];

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141619),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: List.generate(items.length, (index) {
          final item = items[index];
          final active = index == currentIndex;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onItemSelected(index),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    active ? item.activeAsset : item.inactiveAsset,
                    width: 24,
                    height: 24,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.label,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      color: active ? const Color(0xFFDD0426) : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _BottomItem {
  final String label;
  final String activeAsset;
  final String inactiveAsset;

  const _BottomItem({
    required this.label,
    required this.activeAsset,
    required this.inactiveAsset,
  });
}
