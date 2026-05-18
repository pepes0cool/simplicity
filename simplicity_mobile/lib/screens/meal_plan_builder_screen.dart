import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';

import '../models/nutrition.dart';
import '../services/api_service.dart';
import '../widgets/app_network_image.dart';

class MealPlanBuilderScreen extends StatefulWidget {
  final FoodSearchItem? initialFood;
  final double initialQuantityMultiplier;
  final String initialMealTime;
  final int initialDayNumber;
  final String? initialTitle;
  final String? initialDescription;
  final int? sourceAiPlanId;
  final int? sourceAiPlanDayNumber;
  final List<MealPlanBuilderInitialItem> initialItems;

  const MealPlanBuilderScreen({
    super.key,
    this.initialFood,
    this.initialQuantityMultiplier = 1.0,
    this.initialMealTime = 'BREAKFAST',
    this.initialDayNumber = 1,
    this.initialTitle,
    this.initialDescription,
    this.sourceAiPlanId,
    this.sourceAiPlanDayNumber,
    this.initialItems = const [],
  });

  @override
  State<MealPlanBuilderScreen> createState() => _MealPlanBuilderScreenState();
}

class _MealPlanBuilderScreenState extends State<MealPlanBuilderScreen> {
  static const List<String> _dietTagOptions = [
    'NONE',
    'VEGAN',
    'VEGETARIAN',
    'KETO',
    'PALEO',
    'GLUTEN_FREE',
    'DAIRY_FREE',
  ];

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final List<_MealPlanDraftItem> _items = [];
  final Set<String> _dietTags = {'NONE'};

  bool _submitting = false;
  String? _errorMessage;

  double get _totalCalories => _items.fold<double>(
    0,
    (sum, item) => sum + ((item.food.calories ?? 0) * item.quantityMultiplier),
  );

  @override
  void initState() {
    super.initState();
    _titleController.text = widget.initialTitle ?? '';
    _descriptionController.text = widget.initialDescription ?? '';
    final initialFood = widget.initialFood;
    if (widget.initialItems.isNotEmpty) {
      _items.addAll(
        widget.initialItems.map(
          (item) => _MealPlanDraftItem(
            food: item.food,
            dayNumber: item.dayNumber,
            mealTime: item.mealTime,
            quantityMultiplier: item.quantityMultiplier
                .clamp(0.25, 99.0)
                .toDouble(),
          ),
        ),
      );
    } else if (initialFood != null) {
      _items.add(
        _MealPlanDraftItem(
          food: initialFood,
          dayNumber: widget.initialDayNumber,
          mealTime: widget.initialMealTime,
          quantityMultiplier: widget.initialQuantityMultiplier
              .clamp(0.25, 99.0)
              .toDouble(),
        ),
      );
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _openAddItemSheet() async {
    final draft = await showModalBottomSheet<_MealPlanDraftItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _MealPlanItemSheet(
          initialDayNumber: _items.isNotEmpty ? _items.last.dayNumber : 1,
        );
      },
    );
    if (!mounted || draft == null) return;

    setState(() {
      _items.add(draft);
      _errorMessage = null;
    });
  }

  Future<void> _editItem(int index) async {
    final draft = await showModalBottomSheet<_MealPlanDraftItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _MealPlanItemSheet(
          initialDayNumber: _items[index].dayNumber,
          initialDraftItem: _items[index],
        );
      },
    );
    if (!mounted || draft == null) return;

    setState(() {
      _items[index] = draft;
      _errorMessage = null;
    });
  }

  void _toggleDietTag(String tag) {
    setState(() {
      if (tag == 'NONE') {
        _dietTags
          ..clear()
          ..add('NONE');
        return;
      }

      _dietTags.remove('NONE');
      if (!_dietTags.add(tag)) {
        _dietTags.remove(tag);
      }
      if (_dietTags.isEmpty) {
        _dietTags.add('NONE');
      }
    });
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    if (title.isEmpty) {
      setState(() => _errorMessage = 'Give your meal plan a title.');
      return;
    }
    if (_items.isEmpty) {
      setState(() => _errorMessage = 'Add at least one food item to the plan.');
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final createdPlan = await ApiService.createMealPlan(
        CreateNutritionMealPlanRequest(
          title: title,
          description: description.isEmpty ? null : description,
          dietTags: _dietTags.toList(),
          sourceAiPlanId: widget.sourceAiPlanId,
          sourceAiPlanDayNumber: widget.sourceAiPlanDayNumber,
          items: _buildRequestItems(),
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(createdPlan);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Unable to create meal plan. $error');
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  List<CreateNutritionMealPlanItemRequest> _buildRequestItems() {
    final counters = <String, int>{};
    return _items.map((item) {
      final key = '${item.dayNumber}|${item.mealTime}';
      final nextOrder = (counters[key] ?? 0) + 1;
      counters[key] = nextOrder;
      return CreateNutritionMealPlanItemRequest(
        foodId: item.food.id,
        dayNumber: item.dayNumber,
        mealTime: item.mealTime,
        quantityMultiplier: item.quantityMultiplier,
        orderNo: nextOrder,
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTextField(
                      controller: _titleController,
                      label: 'Plan title',
                      hint: 'Lean cut weekdays',
                    ),
                    const SizedBox(height: AppSpacing.s14),
                    _buildTextField(
                      controller: _descriptionController,
                      label: 'Description',
                      hint: 'Optional notes for this plan',
                      minLines: 3,
                      maxLines: 5,
                    ),
                    const SizedBox(height: AppSpacing.s18),
                    const Text(
                      'Diet tags',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: _dietTagOptions
                          .map(
                            (tag) => _DietTagChip(
                              label: _prettyTag(tag),
                              selected: _dietTags.contains(tag),
                              onTap: () => _toggleDietTag(tag),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Plan items',
                                style: TextStyle(
                                  fontFamily: 'Barlow',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                '${_totalCalories.round()} kcal total',
                                style: const TextStyle(
                                  fontFamily: 'Barlow',
                                  fontSize: 12,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _submitting ? null : _openAddItemSheet,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primary,
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text(
                            'Add food',
                            style: TextStyle(
                              fontFamily: 'Barlow',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (_items.isEmpty)
                      _buildEmptyItemsState()
                    else
                      Column(
                        children: List.generate(_items.length, (index) {
                          final item = _items[index];
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: index == _items.length - 1 ? 0 : 12,
                            ),
                            child: _MealPlanDraftItemCard(
                              item: item,
                              orderNo: _orderNoForIndex(index),
                              onEdit: _submitting
                                  ? null
                                  : () => _editItem(index),
                              onRemove: _submitting
                                  ? null
                                  : () =>
                                        setState(() => _items.removeAt(index)),
                            ),
                          );
                        }),
                      ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildErrorCard(_errorMessage!),
                    ],
                    const SizedBox(height: AppSpacing.s28),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _submitting ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.md,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadii.xl),
                          ),
                        ),
                        child: Text(
                          _submitting ? 'Creating...' : 'Create meal plan',
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _orderNoForIndex(int index) {
    final target = _items[index];
    var count = 0;
    for (var i = 0; i <= index; i++) {
      final current = _items[i];
      if (current.dayNumber == target.dayNumber &&
          current.mealTime == target.mealTime) {
        count++;
      }
    }
    return count;
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          IconButton(
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
            splashRadius: 22,
          ),
          const SizedBox(width: AppSpacing.xs),
          const Expanded(
            child: Text(
              'CREATE MEAL PLAN',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    int minLines = 1,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.buttonLabel),
        const SizedBox(height: AppSpacing.s10),
        TextField(
          controller: controller,
          minLines: minLines,
          maxLines: maxLines,
          style: const TextStyle(fontFamily: 'Barlow', color: Colors.white),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontFamily: 'Barlow',
              color: Color(0xFF8C9198),
            ),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadii.xl),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.all(AppSpacing.md),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyItemsState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: const Text(
        'Search foods and add each meal item with its day, meal time, and portion multiplier.',
        style: TextStyle(
          fontFamily: 'Barlow',
          fontSize: 13,
          height: 1.45,
          color: Color(0xFFB1B6BC),
        ),
      ),
    );
  }

  Widget _buildErrorCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s14),
      decoration: BoxDecoration(
        color: const Color(0xFF2A1619),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: const Color(0xFF63343B)),
      ),
      child: Text(
        message,
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 13,
          color: Color(0xFFE7C0C7),
        ),
      ),
    );
  }
}

class MealPlanBuilderInitialItem {
  final FoodSearchItem food;
  final int dayNumber;
  final String mealTime;
  final double quantityMultiplier;

  const MealPlanBuilderInitialItem({
    required this.food,
    required this.dayNumber,
    required this.mealTime,
    required this.quantityMultiplier,
  });
}

class _MealPlanDraftItem {
  final FoodSearchItem food;
  final int dayNumber;
  final String mealTime;
  final double quantityMultiplier;

  const _MealPlanDraftItem({
    required this.food,
    required this.dayNumber,
    required this.mealTime,
    required this.quantityMultiplier,
  });

  _MealPlanDraftItem copyWith({
    FoodSearchItem? food,
    int? dayNumber,
    String? mealTime,
    double? quantityMultiplier,
  }) {
    return _MealPlanDraftItem(
      food: food ?? this.food,
      dayNumber: dayNumber ?? this.dayNumber,
      mealTime: mealTime ?? this.mealTime,
      quantityMultiplier: quantityMultiplier ?? this.quantityMultiplier,
    );
  }
}

class _MealPlanDraftItemCard extends StatelessWidget {
  final _MealPlanDraftItem item;
  final int orderNo;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  const _MealPlanDraftItemCard({
    required this.item,
    required this.orderNo,
    required this.onEdit,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(AppRadii.xl),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.xl),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppNetworkImage(
              imageUrl: ApiService.resolveFoodImageUrl(item.food.imageUrl),
              width: 66,
              height: 66,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              fallback: const _FoodImageFallback(),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.food.name, style: AppTextStyles.buttonLabel),
                  const SizedBox(height: AppSpacing.s6),
                  Text(
                    'Day ${item.dayNumber} • ${_mealTimeLabel(item.mealTime)} • #$orderNo',
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s6),
                  Text(
                    '${_formatMacro((item.food.calories ?? 0) * item.quantityMultiplier)} kcal • ${_formatQuantity(item.quantityMultiplier)}x portion',
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              children: [
                IconButton(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, color: Colors.white54),
                  tooltip: 'Edit item',
                ),
                IconButton(
                  onPressed: onRemove,
                  icon: const Icon(Icons.close, color: Colors.white54),
                  tooltip: 'Remove item',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DietTagChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DietTagChip({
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
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _MealPlanItemSheet extends StatefulWidget {
  final int initialDayNumber;
  final _MealPlanDraftItem? initialDraftItem;

  const _MealPlanItemSheet({
    required this.initialDayNumber,
    this.initialDraftItem,
  });

  @override
  State<_MealPlanItemSheet> createState() => _MealPlanItemSheetState();
}

class _MealPlanItemSheetState extends State<_MealPlanItemSheet> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  List<FoodSearchItem> _results = const [];
  FoodSearchItem? _selectedFood;
  bool _loading = false;
  String? _errorMessage;
  int _dayNumber = 1;
  String _mealTime = 'BREAKFAST';
  double _quantityMultiplier = 1.0;

  @override
  void initState() {
    super.initState();
    _dayNumber = widget.initialDayNumber;
    final initialDraftItem = widget.initialDraftItem;
    if (initialDraftItem != null) {
      _selectedFood = initialDraftItem.food;
      _dayNumber = initialDraftItem.dayNumber;
      _mealTime = initialDraftItem.mealTime;
      _quantityMultiplier = initialDraftItem.quantityMultiplier;
      _searchController.text = initialDraftItem.food.name;
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 260), () {
      _runSearch(value);
    });
  }

  Future<void> _runSearch(String value) async {
    final query = value.trim();
    if (query.isEmpty) {
      if (!mounted) return;
      setState(() {
        _results = const [];
        _errorMessage = null;
        _loading = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final foods = await ApiService.searchFoods(query: query, limit: 12);
      if (!mounted) return;
      setState(() {
        _results = foods;
        _loading = false;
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
        _errorMessage = 'Unable to search foods. $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          height: mediaQuery.size.height * 0.86,
          decoration: const BoxDecoration(
            color: AppColors.screenBackground,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppRadii.xxxl),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: Container(
                  width: 46,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'ADD MEAL ITEM',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 18,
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
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search foods',
                    hintStyle: const TextStyle(
                      fontFamily: 'Barlow',
                      color: Color(0xFF8C9198),
                    ),
                    prefixIcon: const Icon(Icons.search, color: Colors.white70),
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadii.xl),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: _selectedFood == null
                    ? _buildSearchState()
                    : _buildSelectedFoodState(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchState() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              color: Color(0xFFE7C0C7),
            ),
          ),
        ),
      );
    }
    if (_searchController.text.trim().isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Text(
            'Search for a food from the backend dataset, then set the day, meal time, and portion.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              height: 1.45,
              color: Colors.white70,
            ),
          ),
        ),
      );
    }
    if (_results.isEmpty) {
      return const Center(
        child: Text(
          'No foods found',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 13,
            color: Colors.white70,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      itemCount: _results.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.s10),
      itemBuilder: (context, index) {
        final food = _results[index];
        return GestureDetector(
          onTap: () => setState(() => _selectedFood = food),
          child: _FoodSearchResultTile(food: food),
        );
      },
    );
  }

  Widget _buildSelectedFoodState() {
    final food = _selectedFood!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      physics: const BouncingScrollPhysics(),
      children: [
        _FoodSearchResultTile(food: food),
        const SizedBox(height: AppSpacing.md),
        _buildControlCard(),
        const SizedBox(height: AppSpacing.md),
        TextButton(
          onPressed: () => setState(() => _selectedFood = null),
          style: TextButton.styleFrom(foregroundColor: Colors.white70),
          child: const Text(
            'Choose a different food',
            style: TextStyle(fontFamily: 'Barlow'),
          ),
        ),
        const SizedBox(height: AppSpacing.s10),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop(
              _MealPlanDraftItem(
                food: food,
                dayNumber: _dayNumber,
                mealTime: _mealTime,
                quantityMultiplier: _quantityMultiplier,
              ),
            );
          },
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.xl),
            ),
          ),
          child: const Text(
            'Add to plan',
            style: TextStyle(fontFamily: 'Barlow', fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _buildControlCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Schedule',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.s14),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Day number',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 13,
                    color: Colors.white70,
                  ),
                ),
              ),
              _StepperButton(
                icon: Icons.remove,
                onTap: _dayNumber > 1
                    ? () => setState(() => _dayNumber--)
                    : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s14),
                child: Text('$_dayNumber', style: AppTextStyles.buttonLabel),
              ),
              _StepperButton(
                icon: Icons.add,
                onTap: () => setState(() => _dayNumber++),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s18),
          const Text(
            'Meal time',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: AppSpacing.s10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _mealTimeOptions
                .map(
                  (mealTime) => _MealTimeChip(
                    label: _mealTimeLabel(mealTime),
                    selected: _mealTime == mealTime,
                    onTap: () => setState(() => _mealTime = mealTime),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: AppSpacing.s18),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Portion multiplier',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 13,
                    color: Colors.white70,
                  ),
                ),
              ),
              _StepperButton(
                icon: Icons.remove,
                onTap: _quantityMultiplier > 0.25
                    ? () => setState(() {
                        _quantityMultiplier = (_quantityMultiplier - 0.25)
                            .clamp(0.25, 99.0)
                            .toDouble();
                      })
                    : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s14),
                child: Text(
                  '${_formatQuantity(_quantityMultiplier)}x',
                  style: AppTextStyles.buttonLabel,
                ),
              ),
              _StepperButton(
                icon: Icons.add,
                onTap: () => setState(() {
                  _quantityMultiplier = (_quantityMultiplier + 0.25)
                      .clamp(0.25, 99.0)
                      .toDouble();
                }),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FoodSearchResultTile extends StatelessWidget {
  final FoodSearchItem food;

  const _FoodSearchResultTile({required this.food});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppNetworkImage(
            imageUrl: ApiService.resolveFoodImageUrl(food.imageUrl),
            width: 70,
            height: 70,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            fallback: const _FoodImageFallback(),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(food.name, style: AppTextStyles.buttonLabel),
                const SizedBox(height: AppSpacing.s6),
                Text(
                  _prettyTag(food.category ?? 'UNKNOWN'),
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 12,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: AppSpacing.s6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _NutritionChip(
                      label: '${_formatMacro(food.calories)} kcal',
                    ),
                    _NutritionChip(label: 'P ${_formatMacro(food.proteinG)}g'),
                    _NutritionChip(label: 'C ${_formatMacro(food.carbsG)}g'),
                    _NutritionChip(label: 'F ${_formatMacro(food.fatG)}g'),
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

class _FoodImageFallback extends StatelessWidget {
  const _FoodImageFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 70,
      height: 70,
      decoration: BoxDecoration(
        color: const Color(0xFF24272B),
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: const Icon(Icons.restaurant_menu, color: Colors.white70, size: 28),
    );
  }
}

class _NutritionChip extends StatelessWidget {
  final String label;

  const _NutritionChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 11,
          color: Colors.white,
        ),
      ),
    );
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
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.white12,
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _StepperButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}

const List<String> _mealTimeOptions = [
  'BREAKFAST',
  'LUNCH',
  'DINNER',
  'SNACK',
  'PRE_WORKOUT',
  'POST_WORKOUT',
];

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
    case 'PRE_WORKOUT':
      return 'Pre workout';
    case 'POST_WORKOUT':
      return 'Post workout';
    default:
      return mealTime.replaceAll('_', ' ');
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

String _formatQuantity(double value) {
  if (value == value.truncateToDouble()) {
    return value.toStringAsFixed(0);
  }
  if ((value * 10) == (value * 10).truncateToDouble()) {
    return value.toStringAsFixed(1);
  }
  return value.toStringAsFixed(2);
}

String _formatMacro(double? value) {
  if (value == null) return '0';
  if (value == value.truncateToDouble()) {
    return value.toStringAsFixed(0);
  }
  return value.toStringAsFixed(1);
}
