import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/nutrition.dart';
import 'package:simplicity_mobile/screens/recipe_detail_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';

class RecipeScreen extends StatefulWidget {
  const RecipeScreen({super.key});

  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  static const List<String> _filters = [
    'All',
    'Breakfast',
    'Lunch',
    'Dinner',
    'Snack',
  ];
  static const int _pageSize = 12;

  final TextEditingController _searchController = TextEditingController();
  final List<FoodSearchItem> _foods = [];

  int _selectedFilter = 0;
  int _page = 1;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  bool _showingFallbackFoods = false;
  String _searchQuery = '';
  String? _errorMessage;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    unawaited(_loadFoods(reset: true));
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<FoodSearchItem> get _filteredFoods {
    final selectedFilter = _filters[_selectedFilter].toLowerCase();
    return _foods.where((food) {
      if (_selectedFilter == 0) return true;
      final category = (food.category ?? '').toLowerCase();
      final name = food.name.toLowerCase();
      return category.contains(selectedFilter) || name.contains(selectedFilter);
    }).toList();
  }

  Future<void> _loadFoods({required bool reset}) async {
    final nextPage = reset ? 1 : _page + 1;
    final normalizedQuery = _searchQuery.trim();

    if (reset) {
      setState(() {
        _loading = true;
        _errorMessage = null;
        _hasMore = true;
      });
    } else {
      if (_loadingMore || !_hasMore) return;
      setState(() {
        _loadingMore = true;
        _errorMessage = null;
      });
    }

    try {
      final foods = await ApiService.searchFoods(
        query: normalizedQuery,
        page: nextPage,
        limit: _pageSize,
      );
      final shouldLoadFallback =
          reset && nextPage == 1 && normalizedQuery.isEmpty && foods.isEmpty;
      final resolvedFoods = shouldLoadFallback
          ? await _loadFallbackFoods()
          : foods;
      if (!mounted) return;
      setState(() {
        if (reset) {
          _foods
            ..clear()
            ..addAll(resolvedFoods);
        } else {
          _foods.addAll(resolvedFoods);
        }
        _page = nextPage;
        _hasMore = !shouldLoadFallback && foods.length >= _pageSize;
        _showingFallbackFoods = shouldLoadFallback && resolvedFoods.isNotEmpty;
        _loading = false;
        _loadingMore = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.message;
        _showingFallbackFoods = false;
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to load foods. $error';
        _showingFallbackFoods = false;
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  Future<List<FoodSearchItem>> _loadFallbackFoods() async {
    const seedQueries = ['breakfast', 'lunch', 'dinner', 'snack'];
    final groups = await Future.wait(
      seedQueries.map(
        (query) => ApiService.searchFoods(query: query, limit: 4),
      ),
    );
    final deduped = <int, FoodSearchItem>{};
    for (final foods in groups) {
      for (final food in foods) {
        deduped.putIfAbsent(food.id, () => food);
      }
    }
    return deduped.values.take(_pageSize).toList(growable: false);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      setState(() => _searchQuery = value.toLowerCase().trim());
      unawaited(_loadFoods(reset: true));
    });
  }

  @override
  Widget build(BuildContext context) {
    final foods = _filteredFoods;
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
              child: RefreshIndicator(
                color: AppColors.primary,
                backgroundColor: AppColors.surface,
                onRefresh: () => _loadFoods(reset: true),
                child: _buildBody(foods),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(List<FoodSearchItem> foods) {
    if (_loading && _foods.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    if (_errorMessage != null && _foods.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _RecipeMessageCard(
            title: 'Unable to load recipes',
            message: _errorMessage!,
          ),
        ],
      );
    }

    if (foods.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _RecipeMessageCard(
            title: 'No foods found',
            message: _searchQuery.isEmpty
                ? 'The food dataset is empty for this account right now.'
                : 'Try a broader search term or switch back to All.',
          ),
        ],
      );
    }

    final hasFallbackBanner = _showingFallbackFoods;
    final headerOffset = hasFallbackBanner ? 1 : 0;
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      itemCount: foods.length + 1 + headerOffset,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        if (hasFallbackBanner && index == 0) {
          return const _RecipeFallbackCard();
        }
        final foodIndex = index - headerOffset;
        if (foodIndex == foods.length) {
          return _buildFooter();
        }
        final food = foods[foodIndex];
        return GestureDetector(
          onTap: () {
            Navigator.of(
              context,
            ).push(softFadeSlideRoute(RecipeDetailScreen(food: food)));
          },
          child: _RecipeCard(food: food),
        );
      },
    );
  }

  Widget _buildFooter() {
    if (_loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 2.5,
          ),
        ),
      );
    }

    if (!_hasMore) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Center(
          child: Text(
            'You reached the end of the food results.',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              color: Colors.white54,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xxs,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Center(
        child: TextButton.icon(
          onPressed: () => _loadFoods(reset: false),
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
                  hintText: 'Search foods...',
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
            if (_searchController.text.isNotEmpty)
              GestureDetector(
                onTap: () {
                  _searchDebounce?.cancel();
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                  unawaited(_loadFoods(reset: true));
                },
                child: const Icon(Icons.close, color: Colors.white70),
              )
            else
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
                  style: const TextStyle(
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
  final FoodSearchItem food;

  const _RecipeCard({required this.food});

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
          AppNetworkImage(
            imageUrl: ApiService.resolveFoodImageUrl(food.imageUrl),
            width: 64,
            height: 64,
            borderRadius: BorderRadius.circular(AppRadii.r32),
            fallback: const _FoodImageFallback(size: 64),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  food.name,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  _prettyTag(food.category ?? 'UNKNOWN'),
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 12,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _RecipeStat(
                      icon: Assets.images.meal.caloriesRed,
                      label: '${_formatMacro(food.calories)} kcal',
                    ),
                    _RecipeStat(
                      icon: Assets.images.meal.protein,
                      label: '${_formatMacro(food.proteinG)}g',
                    ),
                    _RecipeStat(
                      icon: Assets.images.meal.caloriesGreen,
                      label: '${_formatMacro(food.carbsG)}g',
                    ),
                    _RecipeStat(
                      icon: Assets.images.meal.fat,
                      label: '${_formatMacro(food.fatG)}g',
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

class _FoodImageFallback extends StatelessWidget {
  final double size;

  const _FoodImageFallback({this.size = 70});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF24272B),
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: const Icon(Icons.restaurant_menu, color: Colors.white70, size: 28),
    );
  }
}

class _RecipeMessageCard extends StatelessWidget {
  final String title;
  final String message;

  const _RecipeMessageCard({required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            style: const TextStyle(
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
}

class _RecipeFallbackCard extends StatelessWidget {
  const _RecipeFallbackCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Showing default recipe picks',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          SizedBox(height: AppSpacing.xxs),
          Text(
            'Your account has no browse feed right now, so this list is built from common food searches that still connect to logging.',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 12,
              height: 1.5,
              color: Colors.white70,
            ),
          ),
        ],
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
