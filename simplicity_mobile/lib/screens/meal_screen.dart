import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/models/nutrition.dart';
import 'package:simplicity_mobile/screens/meal_photo_analysis_screen.dart';
import 'package:simplicity_mobile/screens/meal_plan_builder_screen.dart';
import 'package:simplicity_mobile/screens/recipe_screen.dart';
import 'package:simplicity_mobile/services/ai_plan_sync_service.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/utils/delete_confirmation_copy.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';
import 'package:simplicity_mobile/utils/premium_access.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';
import 'package:simplicity_mobile/widgets/app_state_widgets.dart';

class MealScreen extends StatefulWidget {
  static final ValueNotifier<int?> _requestedMealPlanId = ValueNotifier<int?>(
    null,
  );

  const MealScreen({super.key});

  static void requestMealPlanFromNotification({required int mealPlanId}) {
    _requestedMealPlanId.value = mealPlanId;
  }

  @override
  State<MealScreen> createState() => _MealScreenState();
}

class _MealScreenState extends State<MealScreen> {
  DailyNutritionDiary? _diary;
  List<NutritionMealPlan> _mealPlans = const [];
  Map<int, NutritionMealPlan> _mealPlanDetails = const {};
  final Set<int> _loadingMealPlanDetails = <int>{};
  final Set<int> _consumingLogIds = <int>{};
  final Set<int> _deletingMealPlanIds = <int>{};
  final Set<int> _settingCurrentMealPlanIds = <int>{};
  bool _loading = false;
  bool _applyingMealPlan = false;
  bool _attemptedAiMealPlanBootstrap = false;
  String? _errorMessage;
  String? _mealPlanErrorMessage;
  int? _currentUserId;

  @override
  void initState() {
    super.initState();
    MealScreen._requestedMealPlanId.addListener(_handleRequestedMealPlanChange);
    _loadViewerProfile();
    _loadMealArea();
  }

  @override
  void dispose() {
    MealScreen._requestedMealPlanId.removeListener(
      _handleRequestedMealPlanChange,
    );
    super.dispose();
  }

  Future<void> _handleRequestedMealPlanChange() async {
    final mealPlanId = MealScreen._requestedMealPlanId.value;
    if (mealPlanId == null || !mounted) return;
    MealScreen._requestedMealPlanId.value = null;
    try {
      final detail = await _ensureMealPlanDetail(mealPlanId);
      if (!mounted || detail == null) return;
      await _openMealPlanDetail(detail);
    } catch (_) {}
  }

  Future<void> _loadViewerProfile() async {
    try {
      final profile = await ApiService.fetchUserProfile();
      if (!mounted) return;
      setState(() => _currentUserId = profile?.id);
    } catch (_) {
      if (!mounted) return;
      setState(() => _currentUserId = ApiService.cachedUserProfile?.id);
    }
  }

  Future<void> _loadMealArea({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _loading = true;
        _errorMessage = null;
        _mealPlanErrorMessage = null;
      });
    } else {
      setState(() {
        _errorMessage = null;
        _mealPlanErrorMessage = null;
      });
    }

    DailyNutritionDiary? nextDiary = _diary;
    var nextMealPlans = List<NutritionMealPlan>.from(_mealPlans);
    final nextMealPlanDetails = Map<int, NutritionMealPlan>.from(
      _mealPlanDetails,
    );
    String? diaryError;
    String? mealPlanError;

    try {
      nextDiary = await ApiService.getDailyNutritionDiary(date: DateTime.now());
    } on ApiException catch (error) {
      diaryError = friendlyErrorMessage(
        error,
        fallback: 'Unable to load your meal diary. Please try again.',
      );
    } catch (error) {
      diaryError = friendlyErrorMessage(
        error,
        fallback: 'Unable to load your meal diary. Please try again.',
      );
    }

    try {
      nextMealPlans = await ApiService.listMealPlans(
        pageSize: 10,
        pageNumber: 1,
      );
    } on ApiException catch (error) {
      mealPlanError = friendlyErrorMessage(
        error,
        fallback: 'Unable to load meal plans. Please try again.',
      );
    } catch (error) {
      mealPlanError = friendlyErrorMessage(
        error,
        fallback: 'Unable to load meal plans. Please try again.',
      );
    }

    if (nextMealPlans.isEmpty && !_attemptedAiMealPlanBootstrap) {
      _attemptedAiMealPlanBootstrap = true;
      try {
        final bootstrappedPlan = await _bootstrapMealPlanFromCurrentAiPlan();
        if (bootstrappedPlan != null) {
          nextMealPlans = [bootstrappedPlan];
          nextMealPlanDetails[bootstrappedPlan.id] = bootstrappedPlan;
          nextDiary = await ApiService.getDailyNutritionDiary(
            date: DateTime.now(),
          );
          diaryError = null;
          mealPlanError = null;
        }
      } on ApiException catch (error) {
        mealPlanError ??= friendlyErrorMessage(
          error,
          fallback: 'Unable to generate your AI meal plan. Please try again.',
        );
      } catch (error) {
        mealPlanError ??= friendlyErrorMessage(
          error,
          fallback: 'Unable to generate your AI meal plan. Please try again.',
        );
      }
    }

    final activeMealPlanIds = _mealPlanIdsFromDiary(nextDiary);
    for (final mealPlanId in activeMealPlanIds) {
      final alreadyListed = nextMealPlans.any((plan) => plan.id == mealPlanId);
      if (alreadyListed) continue;
      try {
        final detail = await ApiService.getMealPlanDetail(mealPlanId);
        nextMealPlanDetails[mealPlanId] = detail;
        nextMealPlans = [detail, ...nextMealPlans];
        AiPersonalizationService.cacheMealPlan(detail);
      } catch (_) {
        // Keep the rest of the meal area usable even if a referenced plan
        // detail can no longer be fetched.
      }
    }

    final primaryMealPlanId = activeMealPlanIds.isNotEmpty
        ? activeMealPlanIds.first
        : (nextMealPlans.isNotEmpty ? nextMealPlans.first.id : null);
    if (primaryMealPlanId != null &&
        !nextMealPlanDetails.containsKey(primaryMealPlanId)) {
      try {
        final detail = await ApiService.getMealPlanDetail(primaryMealPlanId);
        nextMealPlanDetails[primaryMealPlanId] = detail;
        if (activeMealPlanIds.contains(primaryMealPlanId)) {
          AiPersonalizationService.cacheMealPlan(detail);
        }
      } catch (_) {
        // Ignore detail hydration failures here. The list and diary can still render.
      }
    }

    if (!mounted) return;
    setState(() {
      _diary = nextDiary;
      _mealPlans = nextMealPlans;
      _mealPlanDetails = nextMealPlanDetails;
      _loading = false;
      _errorMessage = diaryError;
      _mealPlanErrorMessage = mealPlanError;
    });
  }

  Future<NutritionMealPlan?> _bootstrapMealPlanFromCurrentAiPlan() async {
    final currentAiPlan = await ApiService.getCurrentAiPlan(forceRefresh: true);
    if (currentAiPlan == null) return null;

    final hydratedAiPlan = currentAiPlan.days.isEmpty
        ? await ApiService.getAiPlanCalendar(currentAiPlan.id)
        : currentAiPlan;
    final seedDay = _pickAiMealSeedDay(hydratedAiPlan);
    if (seedDay == null) return null;

    final createdPlan = await AiPlanSyncService.createLinkedMealPlanForDay(
      aiPlanId: hydratedAiPlan.id,
      day: seedDay,
      title: '${hydratedAiPlan.title} • Day ${seedDay.dayNumber}',
      description:
          'Auto-generated from your active AI plan for ${_formatDateLabel(seedDay.date)}.',
    );
    try {
      await ApiService.applyMealPlan(
        mealPlanId: createdPlan.id,
        startDate: seedDay.date,
      );
    } catch (_) {
      // Keep the created plan visible even if diary scheduling fails.
    }
    try {
      return await ApiService.getMealPlanDetail(createdPlan.id);
    } catch (_) {
      return createdPlan;
    }
  }

  AiPlanDay? _pickAiMealSeedDay(AiBackendPlan plan) {
    if (plan.days.isEmpty) return null;

    final now = DateTime.now();
    for (final day in plan.days) {
      if (day.meals.isEmpty) continue;
      if (day.date.year == now.year &&
          day.date.month == now.month &&
          day.date.day == now.day) {
        return day;
      }
    }

    for (final day in plan.days) {
      if (day.meals.isNotEmpty) {
        return day;
      }
    }

    return null;
  }

  Future<void> _openPhotoAnalysis() async {
    final hasAccess = await ensurePremiumFeatureAccess(
      context,
      featureKey: premiumFeatureAiMealGeneration,
      sourceLabel: 'AI meal analysis',
    );
    if (!hasAccess || !mounted) return;

    await Navigator.of(
      context,
    ).push(softFadeSlideRoute(const MealPhotoAnalysisScreen()));
    if (!mounted) return;
    await _loadMealArea(showLoading: false);
  }

  Future<void> _openMealPlanDetail(NutritionMealPlan plan) async {
    final detail = await _ensureMealPlanDetail(plan.id);
    if (!mounted || detail == null) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _MealPlanDetailSheet(
          plan: detail,
          canDelete: _canDeleteMealPlan(detail),
          isDeleting: _deletingMealPlanIds.contains(detail.id),
          onApply: () {
            Navigator.of(context).pop();
            _applyMealPlan(detail);
          },
          onDelete: _deletingMealPlanIds.contains(detail.id)
              ? null
              : () {
                  Navigator.of(context).pop();
                  _deleteMealPlan(detail);
                },
        );
      },
    );
  }

  Future<void> _openMealPlanBuilder() async {
    final createdPlan = await Navigator.of(context).push<NutritionMealPlan>(
      softFadeSlideRoute(const MealPlanBuilderScreen()),
    );
    if (!mounted || createdPlan == null) return;

    await _loadMealArea(showLoading: false);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${createdPlan.title} created.')));
  }

  Future<NutritionMealPlan?> _ensureMealPlanDetail(int mealPlanId) async {
    final cached = _mealPlanDetails[mealPlanId];
    if (cached != null && cached.items.isNotEmpty) return cached;
    if (_loadingMealPlanDetails.contains(mealPlanId)) return cached;

    setState(() => _loadingMealPlanDetails.add(mealPlanId));
    try {
      final detail = await ApiService.getMealPlanDetail(mealPlanId);
      if (!mounted) return detail;
      setState(() {
        _mealPlanDetails = {..._mealPlanDetails, mealPlanId: detail};
      });
      return detail;
    } on ApiException catch (error) {
      if (!mounted) return null;
      final message = friendlyErrorMessage(
        error,
        fallback: 'Unable to load that meal plan. Please try again.',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      return null;
    } catch (error) {
      if (!mounted) return null;
      final message = friendlyErrorMessage(
        error,
        fallback: 'Unable to load that meal plan. Please try again.',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      return null;
    } finally {
      if (mounted) {
        setState(() => _loadingMealPlanDetails.remove(mealPlanId));
      }
    }
  }

  Future<void> _applyMealPlan(NutritionMealPlan plan) async {
    if (_applyingMealPlan) return;
    final selectedDate = await _pickMealPlanStartDate();
    if (!mounted || selectedDate == null) return;

    setState(() {
      _applyingMealPlan = true;
      _mealPlanErrorMessage = null;
    });

    try {
      final message = await ApiService.applyMealPlan(
        mealPlanId: plan.id,
        startDate: selectedDate,
      );
      await _loadMealArea(showLoading: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message ??
                '${plan.title} scheduled for ${_formatDateLabel(selectedDate)}.',
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      final message = friendlyErrorMessage(
        error,
        fallback: 'Unable to apply that meal plan. Please try again.',
      );
      setState(() => _mealPlanErrorMessage = message);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      final message = friendlyErrorMessage(
        error,
        fallback: 'Unable to apply that meal plan. Please try again.',
      );
      setState(() => _mealPlanErrorMessage = message);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        setState(() => _applyingMealPlan = false);
      }
    }
  }

  Future<void> _setCurrentMealPlan(NutritionMealPlan plan) async {
    if (_settingCurrentMealPlanIds.contains(plan.id) || plan.isCurrent) return;
    setState(() => _settingCurrentMealPlanIds.add(plan.id));
    try {
      final selected = await ApiService.setCurrentMealPlan(plan.id);
      await _loadMealArea(showLoading: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${selected.title} is now your current AI meal plan.'),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      final message = friendlyErrorMessage(
        error,
        fallback: 'Unable to switch that meal plan. Please try again.',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      final message = friendlyErrorMessage(
        error,
        fallback: 'Unable to switch that meal plan. Please try again.',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        setState(() => _settingCurrentMealPlanIds.remove(plan.id));
      }
    }
  }

  bool _canDeleteMealPlan(NutritionMealPlan plan) {
    final currentUserId = _currentUserId;
    return currentUserId != null && plan.creatorId == currentUserId;
  }

  Future<void> _deleteMealPlan(NutritionMealPlan plan) async {
    if (!_canDeleteMealPlan(plan) || _deletingMealPlanIds.contains(plan.id)) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete meal plan?'),
        content: Text(buildMealPlanDeleteConfirmationMessage(plan)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingMealPlanIds.add(plan.id));
    try {
      final message = await ApiService.deleteMealPlan(plan.id);
      await _loadMealArea(showLoading: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message ?? '${plan.title} deleted.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      final message = friendlyErrorMessage(
        error,
        fallback: 'Unable to delete that meal plan. Please try again.',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      final message = friendlyErrorMessage(
        error,
        fallback: 'Unable to delete that meal plan. Please try again.',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        setState(() => _deletingMealPlanIds.remove(plan.id));
      }
    }
  }

  Future<void> _consumePlannedLog(NutritionLogEntry meal) async {
    if (meal.status != 'PLANNED' || _consumingLogIds.contains(meal.id)) return;

    setState(() => _consumingLogIds.add(meal.id));
    try {
      final entry = await ApiService.consumePlannedLog(meal.id);
      await _loadMealArea(showLoading: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${entry.name} marked as logged.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      final message = friendlyErrorMessage(
        error,
        fallback: 'Unable to update that meal right now. Please try again.',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      final message = friendlyErrorMessage(
        error,
        fallback: 'Unable to update that meal right now. Please try again.',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        setState(() => _consumingLogIds.remove(meal.id));
      }
    }
  }

  Future<DateTime?> _pickMealPlanStartDate() {
    final now = DateTime.now();
    final initialDate = DateTime(now.year, now.month, now.day);

    return showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: initialDate.subtract(const Duration(days: 30)),
      lastDate: initialDate.add(const Duration(days: 365)),
      builder: (context, child) {
        final theme = Theme.of(context);
        return Theme(
          data: theme.copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.primary,
              surface: AppColors.surface,
            ),
            dialogTheme: const DialogThemeData(
              backgroundColor: Color(0xFF15181B),
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }

  Set<int> _mealPlanIdsFromDiary(DailyNutritionDiary? diary) {
    final ids = <int>{};
    for (final mealGroup in diary?.meals ?? const <NutritionMealGroup>[]) {
      for (final item in mealGroup.items) {
        final mealPlanId = item.mealPlanId;
        if (mealPlanId != null) {
          ids.add(mealPlanId);
        }
      }
    }
    return ids;
  }

  @override
  Widget build(BuildContext context) {
    final diary = _diary;
    final meals = diary?.meals ?? const <NutritionMealGroup>[];
    final activeMealPlanIds = _mealPlanIdsFromDiary(diary);

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      onRefresh: () => _loadMealArea(showLoading: false),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_loading && diary == null)
              const _SummarySkeletonCard()
            else
              _buildSummaryCard(diary?.summary),
            const SizedBox(height: AppSpacing.md),
            _buildActionsRow(),
            const SizedBox(height: AppSpacing.md),
            _buildMealPlanSection(activeMealPlanIds),
            const SizedBox(height: AppSpacing.sm),
            _buildScanEntry(),
            if (_errorMessage != null) ...[
              const SizedBox(height: AppSpacing.md),
              _buildSectionErrorCard(
                title: 'Diary unavailable',
                message: _errorMessage!,
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            const Text(
              'Today meals',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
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
                  child: _MealCategoryCard(
                    category: mealGroup,
                    consumingLogIds: _consumingLogIds,
                    onConsume: _consumePlannedLog,
                  ),
                );
              }),
            const SizedBox(height: AppSpacing.md),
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
            onTap: _loading ? null : _loadMealArea,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  child: Text(
                    _loading ? 'Refreshing...' : 'Refresh diary',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
        ),
        const SizedBox(width: AppSpacing.sm),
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
                borderRadius: BorderRadius.circular(AppRadii.sm),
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
                  const SizedBox(width: AppSpacing.xs),
                  const Flexible(
                    child: Text(
                      'View recipe',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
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

  Widget _buildMealPlanSection(Set<int> activeMealPlanIds) {
    final mealPlans = _mealPlans.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Meal plans',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _applyingMealPlan ? null : _openMealPlanBuilder,
              style: TextButton.styleFrom(foregroundColor: AppColors.primary),
              icon: const Icon(Icons.add, size: 18),
              label: const Text(
                'Create',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        if (_mealPlanErrorMessage != null && mealPlans.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          _buildSectionErrorCard(
            title: 'Meal plans limited',
            message: _mealPlanErrorMessage!,
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        if (_loading && _mealPlans.isEmpty)
          ...List.generate(
            2,
            (index) => Padding(
              padding: EdgeInsets.only(bottom: index == 1 ? 0 : 12),
              child: const _MealPlanCardSkeleton(),
            ),
          )
        else if (mealPlans.isEmpty)
          _buildMealPlanEmptyState()
        else
          Column(
            children: List.generate(mealPlans.length, (index) {
              final plan = mealPlans[index];
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == mealPlans.length - 1 ? 0 : 12,
                ),
                child: _MealPlanCard(
                  plan: plan,
                  isTodayPlan: activeMealPlanIds.contains(plan.id),
                  isLoadingDetail: _loadingMealPlanDetails.contains(plan.id),
                  isApplying: _applyingMealPlan,
                  isSettingCurrent: _settingCurrentMealPlanIds.contains(
                    plan.id,
                  ),
                  canDelete: _canDeleteMealPlan(plan),
                  isDeleting: _deletingMealPlanIds.contains(plan.id),
                  onView: () => _openMealPlanDetail(plan),
                  onApply: () => _applyMealPlan(plan),
                  onSetCurrent: plan.source == 'AI_GENERATED'
                      ? () => _setCurrentMealPlan(plan)
                      : null,
                  onDelete: () => _deleteMealPlan(plan),
                ),
              );
            }),
          ),
        if (_mealPlanErrorMessage != null && mealPlans.isEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          _buildSectionErrorCard(
            title: 'Meal plans unavailable',
            message: _mealPlanErrorMessage!,
          ),
        ],
      ],
    );
  }

  Widget _buildMealPlanEmptyState() {
    return AppStateCard(
      icon: Icons.auto_awesome_rounded,
      title: 'No meal plans available',
      message:
          'When a meal plan is assigned to you or created for your account, it will appear here and can be scheduled into your diary.',
      actionLabel: 'Create plan',
      onAction: _openMealPlanBuilder,
      padding: const EdgeInsets.all(AppSpacing.md),
    );
  }

  Widget _buildScanEntry() {
    return GestureDetector(
      onTap: _openPhotoAnalysis,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: BoxDecoration(
          color: const Color(0xFF15181B),
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: const Color(0xFF2A2D31)),
        ),
        child: const Row(
          children: [
            Icon(Icons.camera_alt_outlined, color: AppColors.primary, size: 20),
            SizedBox(width: AppSpacing.s10),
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

  Widget _buildSectionErrorCard({
    required String title,
    required String message,
  }) {
    return AppStateCard(
      icon: Icons.wifi_off_rounded,
      title: title,
      message: message,
      isError: true,
      actionLabel: 'Try again',
      onAction: () => _loadMealArea(showLoading: false),
      padding: const EdgeInsets.all(AppSpacing.md),
    );
  }

  Widget _buildEmptyState() {
    return AppStateCard(
      icon: Icons.restaurant_menu_rounded,
      title: 'No meals logged yet',
      message:
          'Apply a meal plan, scan a meal photo, or log food from the nutrition flow to populate today\'s diary.',
      actionLabel: 'Refresh diary',
      onAction: () => _loadMealArea(showLoading: false),
      padding: const EdgeInsets.all(AppSpacing.md),
    );
  }

  Widget _buildSummaryCard(DailyNutritionSummary? summary) {
    final caloriesConsumed = summary?.caloriesConsumed ?? 0;
    final caloriesBurned = summary?.caloriesBurned ?? 0;
    final netCalories =
        summary?.netCalories ?? caloriesConsumed - caloriesBurned;
    final caloriesPlanned = summary?.caloriesPlanned ?? 0;
    final caloriesHasPlan = caloriesPlanned > 0;
    final headlineCalories = caloriesHasPlan
        ? math.max(
            summary?.caloriesRemaining ?? caloriesPlanned - netCalories,
            0,
          )
        : netCalories;
    final headlineLabel = caloriesHasPlan ? 'left' : 'net';
    final barBaseline = math.max(math.max(caloriesPlanned, netCalories), 1);
    final plannedFactor = caloriesHasPlan ? caloriesPlanned / barBaseline : 1.0;
    final consumedFactor = netCalories / barBaseline;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.r16),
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
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Assets.images.meal.caloriesRed.svg(width: 18, height: 18),
              const SizedBox(width: AppSpacing.s6),
              const Text(
                'Calories',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s10),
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
                    '${caloriesBurned.round()} burned',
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
          const SizedBox(height: AppSpacing.sm),
          Stack(
            children: [
              Container(
                height: 10,
                decoration: BoxDecoration(
                  color: const Color(0xFF2D3034),
                  borderRadius: BorderRadius.circular(AppRadii.xxl),
                ),
              ),
              FractionallySizedBox(
                widthFactor: plannedFactor.clamp(0.0, 1.0),
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadii.xxl),
                  ),
                ),
              ),
              FractionallySizedBox(
                widthFactor: consumedFactor.clamp(0.0, 1.0),
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(AppRadii.xxl),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(color: Color(0xFF2D3034)),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Macronutrients',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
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
                  color: AppColors.success,
                  progress: _macroProgress(
                    consumed: summary?.carbsConsumed ?? 0,
                    planned: summary?.carbsPlanned ?? 0,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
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
              const SizedBox(width: AppSpacing.sm),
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
            fontSize: 13,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Stack(
          children: [
            Container(
              height: 8,
              decoration: BoxDecoration(
                color: Colors.white12,
                borderRadius: BorderRadius.circular(AppRadii.lg),
              ),
            ),
            FractionallySizedBox(
              widthFactor: progress.clamp(0.0, 1.0),
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MealPlanCard extends StatelessWidget {
  final NutritionMealPlan plan;
  final bool isTodayPlan;
  final bool isLoadingDetail;
  final bool isApplying;
  final bool isSettingCurrent;
  final bool canDelete;
  final bool isDeleting;
  final VoidCallback onView;
  final VoidCallback onApply;
  final VoidCallback? onSetCurrent;
  final VoidCallback? onDelete;

  const _MealPlanCard({
    required this.plan,
    required this.isTodayPlan,
    required this.isLoadingDetail,
    required this.isApplying,
    required this.isSettingCurrent,
    required this.canDelete,
    required this.isDeleting,
    required this.onView,
    required this.onApply,
    required this.onSetCurrent,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final calories = plan.totalCalories;
    final subtitle = plan.description?.trim();
    final summaryParts = <String>[
      if (plan.source == 'AI_GENERATED') 'AI meal plan',
      if (plan.sourceAiPlanId != null) 'Linked to AI plan',
      if (calories != null) '${calories.round()} kcal',
    ];
    final summaryLabel = summaryParts.isEmpty
        ? 'Meal plan'
        : summaryParts.join(' • ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plan.title, style: AppTextStyles.buttonLabel),
                    const SizedBox(height: AppSpacing.s6),
                    Text(
                      summaryLabel,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (plan.isRecommended)
                    const _PlanStatePill(
                      label: 'Recommended',
                      color: Color(0xFF1D88FE),
                    ),
                  if (plan.isCurrent)
                    const _PlanStatePill(
                      label: 'Current',
                      color: AppColors.primary,
                    )
                  else if (isTodayPlan)
                    const _PlanStatePill(
                      label: 'Today',
                      color: AppColors.primary,
                    )
                  else
                    _PlanStatePill(
                      label: plan.isPublic ? 'Public' : 'Private',
                      color: const Color(0xFF2D3034),
                    ),
                ],
              ),
              if (canDelete) ...[
                const SizedBox(width: AppSpacing.xs),
                IconButton(
                  onPressed: isDeleting ? null : onDelete,
                  tooltip: 'Delete meal plan',
                  icon: isDeleting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white70,
                          ),
                        )
                      : const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.white54,
                          size: 20,
                        ),
                ),
              ],
            ],
          ),
          if (subtitle != null && subtitle.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s10),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13,
                height: 1.4,
                color: Color(0xFFB1B6BC),
              ),
            ),
          ],
          if (plan.dietTags.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: plan.dietTags
                  .where((tag) => tag.isNotEmpty && tag != 'NONE')
                  .map((tag) => _TagChip(label: _prettyTag(tag)))
                  .toList(),
            ),
          ],
          const SizedBox(height: AppSpacing.s14),
          Row(
            children: [
              if (onSetCurrent != null) ...[
                Expanded(
                  child: _ActionButton(
                    label: plan.isCurrent
                        ? 'Current plan'
                        : (isSettingCurrent ? 'Switching...' : 'Make current'),
                    backgroundColor: const Color(0xFF1E2431),
                    onTap: plan.isCurrent || isSettingCurrent
                        ? null
                        : onSetCurrent,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: _ActionButton(
                  label: isLoadingDetail ? 'Loading...' : 'View plan',
                  backgroundColor: const Color(0xFF24272B),
                  onTap: isLoadingDetail ? null : onView,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _ActionButton(
                  label: isApplying ? 'Scheduling...' : 'Apply',
                  backgroundColor: AppColors.primary,
                  onTap: isApplying ? null : onApply,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final VoidCallback? onTap;

  const _ActionButton({
    required this.label,
    required this.backgroundColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.6 : 1,
        child: Container(
          height: 42,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlanStatePill extends StatelessWidget {
  final String label;
  final Color color;

  const _PlanStatePill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.s6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Barlow',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color == const Color(0xFF2D3034) ? Colors.white70 : color,
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  final String label;

  const _TagChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.s6,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Colors.white70,
        ),
      ),
    );
  }
}

class _MealCategoryCard extends StatelessWidget {
  final NutritionMealGroup category;
  final Set<int> consumingLogIds;
  final Future<void> Function(NutritionLogEntry meal) onConsume;

  const _MealCategoryCard({
    required this.category,
    required this.consumingLogIds,
    required this.onConsume,
  });

  @override
  Widget build(BuildContext context) {
    final totalCalories = category.items.fold<double>(
      0,
      (sum, item) => sum + item.calories,
    );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _mealTimeLabel(category.mealTime),
                style: AppTextStyles.buttonLabel,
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
          const SizedBox(height: AppSpacing.sm),
          Column(
            children: List.generate(category.items.length, (index) {
              final meal = category.items[index];
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == category.items.length - 1 ? 0 : 12,
                ),
                child: _MealRow(
                  meal: meal,
                  isConsuming: consumingLogIds.contains(meal.id),
                  onConsume: meal.status == 'PLANNED'
                      ? () => onConsume(meal)
                      : null,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  final NutritionLogEntry meal;
  final bool isConsuming;
  final VoidCallback? onConsume;

  const _MealRow({
    required this.meal,
    required this.isConsuming,
    required this.onConsume,
  });

  @override
  Widget build(BuildContext context) {
    final imageUrl = ApiService.resolveFoodImageUrl(meal.imageUrl);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MealImage(imageUrl: imageUrl),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(meal.name, style: AppTextStyles.buttonLabel),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _StatusPill(status: meal.status),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${meal.calories.round()} kcal • ${_formatPortion(meal.portionConsumed)}x portion',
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
                  _NutritionTag(label: 'P', value: '${meal.protein.round()}g'),
                  _NutritionTag(label: 'C', value: '${meal.carbs.round()}g'),
                  _NutritionTag(label: 'F', value: '${meal.fat.round()}g'),
                ],
              ),
              if (onConsume != null) ...[
                const SizedBox(height: AppSpacing.s10),
                GestureDetector(
                  onTap: isConsuming ? null : onConsume,
                  child: Opacity(
                    opacity: isConsuming ? 0.7 : 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s10,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF173B22),
                        borderRadius: BorderRadius.circular(AppRadii.md),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isConsuming)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFF87E59D),
                                ),
                              ),
                            )
                          else
                            const Icon(
                              Icons.check_circle_outline,
                              size: 14,
                              color: Color(0xFF87E59D),
                            ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            isConsuming ? 'Logging...' : 'Mark eaten',
                            style: const TextStyle(
                              fontFamily: 'Barlow',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF87E59D),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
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

class _NutritionTag extends StatelessWidget {
  final String label;
  final String value;

  const _NutritionTag({required this.label, required this.value});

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

class _MealImage extends StatelessWidget {
  final String? imageUrl;

  const _MealImage({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return AppNetworkImage(
      imageUrl: imageUrl,
      width: 68,
      height: 68,
      borderRadius: BorderRadius.circular(AppRadii.lg),
      fallback: const _MealImageFallback(),
    );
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
        borderRadius: BorderRadius.circular(AppRadii.lg),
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
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.s5,
      ),
      decoration: BoxDecoration(
        color: isLogged ? const Color(0xFF173B22) : const Color(0xFF32353A),
        borderRadius: BorderRadius.circular(AppRadii.pill),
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

class _MealPlanDetailSheet extends StatelessWidget {
  final NutritionMealPlan plan;
  final bool canDelete;
  final bool isDeleting;
  final VoidCallback onApply;
  final VoidCallback? onDelete;

  const _MealPlanDetailSheet({
    required this.plan,
    required this.canDelete,
    required this.isDeleting,
    required this.onApply,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final dayBlocks = _buildDayBlocks(plan.items);

    return SafeArea(
      top: false,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.88,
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
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plan.title,
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s6),
                        Text(
                          plan.totalCalories != null
                              ? '${plan.totalCalories!.round()} kcal total'
                              : 'Meal plan details',
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontSize: 13,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white70),
                  ),
                  if (canDelete)
                    IconButton(
                      onPressed: isDeleting ? null : onDelete,
                      tooltip: 'Delete meal plan',
                      icon: isDeleting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white70,
                              ),
                            )
                          : const Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.white70,
                            ),
                    ),
                ],
              ),
            ),
            if (plan.description != null && plan.description!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Text(
                  plan.description!,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 13,
                    height: 1.45,
                    color: Color(0xFFB1B6BC),
                  ),
                ),
              ),
            if (plan.dietTags.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: plan.dietTags
                      .where((tag) => tag.isNotEmpty && tag != 'NONE')
                      .map((tag) => _TagChip(label: _prettyTag(tag)))
                      .toList(),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                physics: const BouncingScrollPhysics(),
                children: [
                  if (dayBlocks.isEmpty)
                    const _PlanEmptyDetailState()
                  else
                    ...dayBlocks.map(
                      (dayBlock) => Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _MealPlanDayCard(dayBlock: dayBlock),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: _ActionButton(
                label: 'Apply to diary',
                backgroundColor: AppColors.primary,
                onTap: onApply,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_MealPlanDayBlock> _buildDayBlocks(List<NutritionMealPlanItem> items) {
    final grouped = <int, Map<String, List<NutritionMealPlanItem>>>{};

    for (final item in items) {
      final dayMap = grouped.putIfAbsent(item.dayNumber, () => {});
      final mealItems = dayMap.putIfAbsent(item.mealTime, () => []);
      mealItems.add(item);
    }

    final sortedDays = grouped.keys.toList()..sort();
    return sortedDays.map((dayNumber) {
      final mealMap = grouped[dayNumber]!;
      final mealTimes = mealMap.keys.toList()
        ..sort(
          (left, right) =>
              _mealTimeSortOrder(left).compareTo(_mealTimeSortOrder(right)),
        );
      final meals = mealTimes.map((mealTime) {
        final mealItems = List<NutritionMealPlanItem>.from(mealMap[mealTime]!)
          ..sort((left, right) => left.orderNo.compareTo(right.orderNo));
        return _MealPlanMealBlock(mealTime: mealTime, items: mealItems);
      }).toList();
      return _MealPlanDayBlock(dayNumber: dayNumber, meals: meals);
    }).toList();
  }
}

class _PlanEmptyDetailState extends StatelessWidget {
  const _PlanEmptyDetailState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: const Text(
        'This meal plan does not include any meal items yet.',
        style: TextStyle(
          fontFamily: 'Barlow',
          fontSize: 13,
          color: Colors.white70,
        ),
      ),
    );
  }
}

class _MealPlanDayCard extends StatelessWidget {
  final _MealPlanDayBlock dayBlock;

  const _MealPlanDayCard({required this.dayBlock});

  @override
  Widget build(BuildContext context) {
    final totalCalories = dayBlock.meals.fold<double>(
      0,
      (sum, meal) =>
          sum +
          meal.items.fold<double>(
            0,
            (mealSum, item) => mealSum + item.plannedCalories,
          ),
    );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.r16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Day ${dayBlock.dayNumber}',
                style: AppTextStyles.buttonLabel,
              ),
              const Spacer(),
              Text(
                '${totalCalories.round()} kcal',
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 12,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ...List.generate(dayBlock.meals.length, (index) {
            final mealBlock = dayBlock.meals[index];
            return Padding(
              padding: EdgeInsets.only(
                bottom: index == dayBlock.meals.length - 1 ? 0 : 14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _mealTimeLabel(mealBlock.mealTime),
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s10),
                  ...List.generate(mealBlock.items.length, (mealIndex) {
                    final item = mealBlock.items[mealIndex];
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: mealIndex == mealBlock.items.length - 1
                            ? 0
                            : 10,
                      ),
                      child: _MealPlanItemRow(item: item),
                    );
                  }),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _MealPlanItemRow extends StatelessWidget {
  final NutritionMealPlanItem item;

  const _MealPlanItemRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final imageUrl = ApiService.resolveFoodImageUrl(item.foodImageUrl);
    final portionDescriptions = item.portionDescription.where(
      (text) => text.isNotEmpty,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppNetworkImage(
          imageUrl: imageUrl,
          width: 58,
          height: 58,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          fallback: const _MealImageFallback(),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.foodName ?? 'Planned meal',
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${item.plannedCalories.round()} kcal • ${_formatMultiplier(item.quantityMultiplier)}x portion',
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 12,
                  color: Colors.white70,
                ),
              ),
              if (item.isSourceMissing) ...[
                const SizedBox(height: AppSpacing.xxs),
                const Text(
                  'Original food was removed. This plan is shown from saved nutrition snapshots.',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 11,
                    color: Color(0xFFB1B6BC),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.s6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _NutritionTag(
                    label: 'P',
                    value: '${item.plannedProtein.round()}g',
                  ),
                  _NutritionTag(
                    label: 'C',
                    value: '${item.plannedCarbs.round()}g',
                  ),
                  _NutritionTag(
                    label: 'F',
                    value: '${item.plannedFat.round()}g',
                  ),
                ],
              ),
              if (portionDescriptions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s6),
                Text(
                  portionDescriptions.first,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 11,
                    color: Color(0xFFB1B6BC),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MealPlanDayBlock {
  final int dayNumber;
  final List<_MealPlanMealBlock> meals;

  const _MealPlanDayBlock({required this.dayNumber, required this.meals});
}

class _MealPlanMealBlock {
  final String mealTime;
  final List<NutritionMealPlanItem> items;

  const _MealPlanMealBlock({required this.mealTime, required this.items});
}

class _SummarySkeletonCard extends StatelessWidget {
  const _SummarySkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.r16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          _SkeletonBar(width: 130, height: 14),
          SizedBox(height: AppSpacing.s18),
          _SkeletonBar(width: 90, height: 14),
          SizedBox(height: AppSpacing.md),
          _SkeletonBar(width: 180, height: 32),
          SizedBox(height: AppSpacing.s14),
          _SkeletonBar(width: double.infinity, height: 10, radius: 20),
          SizedBox(height: AppSpacing.s18),
          Divider(color: Color(0xFF2D3034)),
          SizedBox(height: AppSpacing.s18),
          _SkeletonBar(width: 120, height: 14),
          SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(child: _SkeletonMetricColumn()),
              SizedBox(width: AppSpacing.sm),
              Expanded(child: _SkeletonMetricColumn()),
              SizedBox(width: AppSpacing.sm),
              Expanded(child: _SkeletonMetricColumn()),
            ],
          ),
        ],
      ),
    );
  }
}

class _MealPlanCardSkeleton extends StatelessWidget {
  const _MealPlanCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _SkeletonBar(width: 180, height: 16)),
              SizedBox(width: AppSpacing.sm),
              _SkeletonBar(width: 60, height: 26, radius: 999),
            ],
          ),
          SizedBox(height: AppSpacing.s10),
          _SkeletonBar(width: 110, height: 12),
          SizedBox(height: AppSpacing.s10),
          _SkeletonBar(width: double.infinity, height: 12),
          SizedBox(height: AppSpacing.s6),
          _SkeletonBar(width: 220, height: 12),
          SizedBox(height: AppSpacing.s14),
          Row(
            children: [
              Expanded(child: _SkeletonBar(width: double.infinity, height: 42)),
              SizedBox(width: AppSpacing.sm),
              Expanded(child: _SkeletonBar(width: double.infinity, height: 42)),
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
        SizedBox(height: AppSpacing.xs),
        _SkeletonBar(width: 60, height: 12),
        SizedBox(height: AppSpacing.xs),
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
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.xl),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _SkeletonBar(width: 110, height: 16),
                Spacer(),
                _SkeletonBar(width: 72, height: 14),
              ],
            ),
            SizedBox(height: AppSpacing.s14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SkeletonBar(width: 68, height: 68, radius: 12),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SkeletonBar(width: 170, height: 14),
                      SizedBox(height: AppSpacing.xs),
                      _SkeletonBar(width: 120, height: 12),
                      SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          _SkeletonBar(width: 44, height: 22),
                          SizedBox(width: AppSpacing.s6),
                          _SkeletonBar(width: 44, height: 22),
                          SizedBox(width: AppSpacing.s6),
                          _SkeletonBar(width: 44, height: 22),
                        ],
                      ),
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

  const _SvgIcon({required this.asset, this.size = 18});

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

int _mealTimeSortOrder(String mealTime) {
  switch (mealTime) {
    case 'BREAKFAST':
      return 1;
    case 'LUNCH':
      return 2;
    case 'DINNER':
      return 3;
    case 'SNACK':
      return 4;
    case 'PRE_WORKOUT':
      return 5;
    case 'POST_WORKOUT':
      return 6;
    default:
      return 99;
  }
}

String _formatMultiplier(double value) {
  if (value == value.truncateToDouble()) {
    return value.toStringAsFixed(0);
  }
  if ((value * 10) == (value * 10).truncateToDouble()) {
    return value.toStringAsFixed(1);
  }
  return value.toStringAsFixed(2);
}

String _prettyTag(String tag) {
  return tag
      .split('_')
      .map((part) {
        if (part.isEmpty) return '';
        final lower = part.toLowerCase();
        return lower[0].toUpperCase() + lower.substring(1);
      })
      .join(' ');
}

String _formatDateLabel(DateTime value) {
  final local = DateTime(value.year, value.month, value.day);
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day';
}
