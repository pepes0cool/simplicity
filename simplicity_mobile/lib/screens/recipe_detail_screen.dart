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

class RecipeDetailScreen extends StatelessWidget {
  final FoodSearchItem food;

  const RecipeDetailScreen({super.key, required this.food});

  @override
  Widget build(BuildContext context) {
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
