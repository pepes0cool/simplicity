import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:image_picker/image_picker.dart';

import '../models/nutrition.dart';
import '../screens/meal_plan_builder_screen.dart';
import '../services/api_service.dart';
import '../services/challenge_sync_service.dart';
import '../utils/route_transitions.dart';
import '../widgets/meal/meal_log_confirmation_sheet.dart';

class MealPhotoAnalysisScreen extends StatefulWidget {
  const MealPhotoAnalysisScreen({super.key});

  @override
  State<MealPhotoAnalysisScreen> createState() =>
      _MealPhotoAnalysisScreenState();
}

class _MealPhotoAnalysisScreenState extends State<MealPhotoAnalysisScreen> {
  final ImagePicker _imagePicker = ImagePicker();

  Uint8List? _selectedImageBytes;
  String? _selectedFilename;
  NutritionPhotoAnalysis? _analysis;
  String? _errorMessage;
  String? _successMessage;
  int? _selectedFoodId;
  bool _analyzing = false;
  bool _logging = false;

  Future<void> _pickAndAnalyze(ImageSource source) async {
    try {
      final file = await _imagePicker.pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 1800,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        if (!mounted) return;
        setState(() {
          _errorMessage = 'The selected image is empty. Try another photo.';
        });
        return;
      }

      await _runAnalysis(
        imageBytes: bytes,
        filename: file.name.isNotEmpty ? file.name : _fallbackFilename(source),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to access that photo right now. $error';
      });
    }
  }

  Future<void> _runAnalysis({
    required Uint8List imageBytes,
    required String filename,
  }) async {
    setState(() {
      _selectedImageBytes = imageBytes;
      _selectedFilename = filename;
      _analysis = null;
      _errorMessage = null;
      _successMessage = null;
      _selectedFoodId = null;
      _analyzing = true;
    });

    try {
      final analysis = await ApiService.analyzeFoodPhoto(
        bytes: imageBytes,
        filename: filename,
      );
      if (!mounted) return;
      setState(() {
        _analysis = analysis;
        _selectedFoodId = analysis.foodCandidates.isNotEmpty
            ? analysis.foodCandidates.first.foodId
            : null;
        _analyzing = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.message;
        _analyzing = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Photo analysis failed. $error';
        _analyzing = false;
      });
    }
  }

  Future<void> _reanalyzeCurrentPhoto() async {
    final imageBytes = _selectedImageBytes;
    final filename = _selectedFilename;
    if (imageBytes == null || filename == null) return;
    await _runAnalysis(imageBytes: imageBytes, filename: filename);
  }

  String _fallbackFilename(ImageSource source) {
    final prefix = source == ImageSource.camera ? 'camera' : 'gallery';
    return '$prefix-meal-photo.jpg';
  }

  NutritionFoodCandidate? get _selectedCandidate {
    final candidates = _analysis?.foodCandidates ?? const [];
    if (_selectedFoodId == null || candidates.isEmpty) return null;
    for (final candidate in candidates) {
      if (candidate.foodId == _selectedFoodId) {
        return candidate;
      }
    }
    return candidates.first;
  }

  Future<void> _openLogConfirmation() async {
    final candidate = _selectedCandidate;
    if (candidate == null || _logging) return;

    final draft = await showModalBottomSheet<MealLogConfirmationDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.r18)),
      ),
      builder: (context) {
        return MealLogConfirmationSheet(
          candidate: candidate,
          initialLogDate: DateTime.now(),
          initialMealTime: _suggestMealTimeForNow(),
        );
      },
    );
    if (!mounted || draft == null) return;

    setState(() {
      _logging = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final entry = await ApiService.logFood(
        ManualNutritionLogRequest(
          foodId: draft.candidate.foodId,
          logDate: draft.logDate,
          mealTime: draft.mealTime,
          portionConsumed: draft.portionConsumed,
        ),
      );
      ChallengeSyncService.syncNutritionLog(
        note: 'Logged ${entry.name} via photo analysis',
      ).ignore();

      if (!mounted) return;
      final successMessage =
          '${entry.name} logged to ${_labelForMealTime(draft.mealTime).toLowerCase()}.';
      setState(() {
        _logging = false;
        _successMessage = successMessage;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(successMessage)));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _logging = false;
        _errorMessage = error.message;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Log failed: ${error.message}')));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _logging = false;
        _errorMessage = 'Unable to log that meal right now. $error';
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Log failed: $error')));
    }
  }

  Future<void> _openMealPlanBuilder() async {
    final candidate = _selectedCandidate;
    if (candidate == null) return;

    await Navigator.of(context).push(
      softFadeSlideRoute(
        MealPlanBuilderScreen(
          initialFood: FoodSearchItem(
            id: candidate.foodId,
            name: candidate.name,
            imageUrl: candidate.imageUrl,
            category: candidate.category,
            ingredients: candidate.ingredients,
            cookingMethod: candidate.cookingMethod,
            portionDescription: candidate.portionDescription,
            calories: candidate.calories,
            proteinG: candidate.proteinG,
            carbsG: candidate.carbsG,
            fatG: candidate.fatG,
          ),
          initialQuantityMultiplier: candidate.suggestedPortionMultiplier,
          initialMealTime: _suggestMealTimeForNow(),
        ),
      ),
    );
  }

  String _suggestMealTimeForNow() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'BREAKFAST';
    if (hour < 16) return 'LUNCH';
    if (hour < 21) return 'DINNER';
    return 'SNACK';
  }

  String _labelForMealTime(String mealTime) {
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
        return mealTime;
    }
  }

  @override
  Widget build(BuildContext context) {
    final analysis = _analysis;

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
                    _buildHeroCard(),
                    const SizedBox(height: AppSpacing.md),
                    _buildSourceActions(),
                    if (_selectedImageBytes != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildPreviewCard(),
                    ],
                    if (_analyzing) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildLoadingCard(),
                    ],
                    if (_errorMessage != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildErrorCard(),
                    ],
                    if (_successMessage != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildSuccessCard(),
                    ],
                    if (analysis != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildAnalysisCard(analysis.analysis),
                      const SizedBox(height: AppSpacing.md),
                      _buildCandidateSection(analysis),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
            splashRadius: 22,
          ),
          const SizedBox(width: AppSpacing.xs),
          const Expanded(
            child: Text(
              'MEAL PHOTO',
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

  Widget _buildHeroCard() {
    final hasSelection = _selectedImageBytes != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.r18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadii.xl),
            ),
            child: const Icon(
              Icons.camera_alt_outlined,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.s14),
          Text(
            hasSelection ? 'Review AI meal analysis' : 'Analyze a meal photo',
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            hasSelection
                ? 'We keep this step read-only for now. Review the AI prediction and food matches before logging anything.'
                : 'Take a new photo or choose one from your library. We will send it to the backend analyzer and show likely food matches from the local dataset.',
            style: const TextStyle(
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

  Widget _buildSourceActions() {
    return Row(
      children: [
        Expanded(
          child: _MealPhotoActionButton(
            label: 'Take photo',
            icon: Icons.photo_camera_outlined,
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            onTap: _analyzing
                ? null
                : () => _pickAndAnalyze(ImageSource.camera),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _MealPhotoActionButton(
            label: 'Choose photo',
            icon: Icons.photo_library_outlined,
            backgroundColor: const Color(0xFF24272B),
            foregroundColor: Colors.white,
            onTap: _analyzing
                ? null
                : () => _pickAndAnalyze(ImageSource.gallery),
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s14),
      decoration: BoxDecoration(
        color: const Color(0xFF17191C),
        borderRadius: BorderRadius.circular(AppRadii.r16),
        border: Border.all(color: const Color(0xFF2A2E34)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.xl),
            child: AspectRatio(
              aspectRatio: 1.15,
              child: Image.memory(_selectedImageBytes!, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  _selectedFilename ?? 'Selected image',
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!_analyzing)
                TextButton(
                  onPressed: _reanalyzeCurrentPhoto,
                  child: const Text('Analyze again'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF171314),
        borderRadius: BorderRadius.circular(AppRadii.r16),
      ),
      child: const Row(
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AppColors.primary,
            ),
          ),
          SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Analyzing your meal photo...',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF2A1619),
        borderRadius: BorderRadius.circular(AppRadii.r16),
        border: Border.all(color: const Color(0xFF63343B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Analysis failed',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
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

  Widget _buildSuccessCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF10251A),
        borderRadius: BorderRadius.circular(AppRadii.r16),
        border: Border.all(color: const Color(0xFF2E6A45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Meal logged',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _successMessage!,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              height: 1.4,
              color: Color(0xFFC4E2CF),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalysisCard(NutritionPhotoAI analysis) {
    final primaryPrediction = analysis.predictions.isNotEmpty
        ? analysis.predictions.first
        : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.r16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'AI analysis',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.s14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _AnalysisMetricChip(
                label: 'Dish',
                value: analysis.dishName?.trim().isNotEmpty == true
                    ? analysis.dishName!
                    : 'Unknown',
              ),
              _AnalysisMetricChip(
                label: 'Calories',
                value: analysis.caloriesKcal != null
                    ? '${analysis.caloriesKcal!.round()} kcal'
                    : 'Unavailable',
              ),
              _AnalysisMetricChip(
                label: 'Latency',
                value: '${analysis.latencyMs} ms',
              ),
            ],
          ),
          if (primaryPrediction != null) ...[
            const SizedBox(height: AppSpacing.s14),
            Text(
              'Top prediction: ${primaryPrediction.label} (${_asPercent(primaryPrediction.score)})',
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13,
                color: Color(0xFFB8BDC4),
              ),
            ),
          ],
          if (analysis.predictions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: analysis.predictions
                  .take(4)
                  .map(
                    (prediction) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s10,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF24272B),
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                      child: Text(
                        '${prediction.label} ${_asPercent(prediction.score)}',
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCandidateSection(NutritionPhotoAnalysis analysis) {
    final candidates = analysis.foodCandidates;
    if (candidates.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: const Color(0xFF17191C),
          borderRadius: BorderRadius.circular(AppRadii.r16),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'No local food matches',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            SizedBox(height: AppSpacing.xs),
            Text(
              'The AI returned a result, but we could not match it to the local foods dataset yet.',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13,
                height: 1.45,
                color: Color(0xFFA9AFB6),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Food candidates',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: AppSpacing.s6),
        const Text(
          'Choose the closest match, then confirm meal time and portion.',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 13,
            color: Color(0xFF9DA3AA),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        ...candidates
            .take(5)
            .map(
              (candidate) => _buildCandidateCard(
                candidate,
                selected: candidate.foodId == _selectedCandidate?.foodId,
              ),
            ),
        _buildConfirmationPanel(),
      ],
    );
  }

  Widget _buildConfirmationPanel() {
    final candidate = _selectedCandidate;
    if (candidate == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF15181B),
        borderRadius: BorderRadius.circular(AppRadii.r16),
        border: Border.all(color: const Color(0xFF2A2E34)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Selected food',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 12,
              color: Color(0xFF9EA4AB),
            ),
          ),
          const SizedBox(height: AppSpacing.s6),
          Text(
            candidate.name,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.s6),
          Text(
            'Suggested portion ${_formatMultiplier(candidate.suggestedPortionMultiplier)}x',
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              color: Color(0xFFA5ABB2),
            ),
          ),
          const SizedBox(height: AppSpacing.s14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _logging ? null : _openMealPlanBuilder,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFF34393F)),
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.s14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.xl),
                    ),
                  ),
                  child: const Text(
                    'Add to meal plan',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: ElevatedButton(
                  onPressed: _logging ? null : _openLogConfirmation,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFF6F2A35),
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.s14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.xl),
                    ),
                  ),
                  child: _logging
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Log food',
                          style: TextStyle(
                            fontFamily: 'Barlow',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCandidateCard(
    NutritionFoodCandidate candidate, {
    required bool selected,
  }) {
    final portionHint = _firstNonEmpty(candidate.portionDescription);
    final portionText =
        '${_formatMultiplier(candidate.suggestedPortionMultiplier)}x suggested portion';
    final borderColor = selected ? AppColors.primary : AppColors.surface;

    return GestureDetector(
      onTap: () => setState(() {
        _selectedFoodId = candidate.foodId;
        _successMessage = null;
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.r16),
          border: Border.all(color: borderColor, width: selected ? 1.4 : 1),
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
                      Text(candidate.name, style: AppTextStyles.buttonLabel),
                      const SizedBox(height: AppSpacing.s6),
                      Text(
                        'Matched from ${candidate.matchedLabel} via ${candidate.matchType}',
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 12,
                          color: Color(0xFFA6ABB2),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (candidate.aiScore != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s10,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF24272B),
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      _asPercent(candidate.aiScore!),
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                _SelectionIndicator(selected: selected),
              ],
            ),
            const SizedBox(height: AppSpacing.s14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _CandidateStatPill(
                  label: 'Calories',
                  value: candidate.calories != null
                      ? '${candidate.calories!.round()} kcal'
                      : 'Unknown',
                ),
                _CandidateStatPill(
                  label: 'Protein',
                  value: candidate.proteinG != null
                      ? '${candidate.proteinG!.round()} g'
                      : 'Unknown',
                ),
                _CandidateStatPill(
                  label: 'Carbs',
                  value: candidate.carbsG != null
                      ? '${candidate.carbsG!.round()} g'
                      : 'Unknown',
                ),
                _CandidateStatPill(
                  label: 'Fat',
                  value: candidate.fatG != null
                      ? '${candidate.fatG!.round()} g'
                      : 'Unknown',
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              portionText,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            if (candidate.suggestedLoggedCalories != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Estimated logged calories: ${candidate.suggestedLoggedCalories!.round()} kcal',
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 12,
                    color: Color(0xFF9DA3AA),
                  ),
                ),
              ),
            if (portionHint != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Dataset portion: $portionHint',
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 12,
                    color: Color(0xFF9DA3AA),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _asPercent(double value) {
    return '${(value * 100).round()}%';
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

  String? _firstNonEmpty(List<String> values) {
    for (final value in values) {
      final trimmed = value.trim();
      if (trimmed.isNotEmpty) return trimmed;
    }
    return null;
  }
}

class _MealPhotoActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback? onTap;

  const _MealPhotoActionButton({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(AppRadii.lg),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: foregroundColor),
              const SizedBox(width: AppSpacing.xs),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: foregroundColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnalysisMetricChip extends StatelessWidget {
  final String label;
  final String value;

  const _AnalysisMetricChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.s10,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF24272B),
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 11,
              color: Color(0xFF8E949B),
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _CandidateStatPill extends StatelessWidget {
  final String label;
  final String value;

  const _CandidateStatPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF24272B),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _SelectionIndicator extends StatelessWidget {
  final bool selected;

  const _SelectionIndicator({required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 22,
      height: 22,
      margin: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? AppColors.primary : Colors.transparent,
        border: Border.all(
          color: selected ? AppColors.primary : const Color(0xFF5A6068),
          width: 1.2,
        ),
      ),
      child: selected
          ? const Icon(Icons.check, size: 14, color: Colors.white)
          : null,
    );
  }
}
