import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:flutter/services.dart';
import 'package:simplicity_mobile/models/ai_plan.dart';
import 'package:simplicity_mobile/screens/ai_analysis_screen.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/utils/premium_access.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class AiOnboardingScreen extends StatefulWidget {
  final bool archiveCurrentPlan;

  const AiOnboardingScreen({super.key, this.archiveCurrentPlan = false});

  @override
  State<AiOnboardingScreen> createState() => _AiOnboardingScreenState();
}

class _AiOnboardingScreenState extends State<AiOnboardingScreen> {
  static const List<int> _sessionOptions = [3, 4, 5];
  final _formKey = GlobalKey<FormState>();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _sessionsPerWeek = ValueNotifier<int>(4);
  String _goal = 'General fitness';
  String _activity = 'Moderately active';
  String _location = 'Gym';
  String _experience = 'Beginner';
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final cachedProfile = AiPersonalizationService.cachedProfile;
    if (cachedProfile == null) return;

    _heightController.text = _formatMetric(cachedProfile.heightCm);
    _weightController.text = _formatMetric(cachedProfile.weightKg);
    _goal = _normalizeGoal(cachedProfile.goal);
    _activity = _normalizeActivity(cachedProfile.activityLevel);
    _location = _normalizeLocation(cachedProfile.trainingLocation);
    _experience = _normalizeExperience(cachedProfile.experience);
    _sessionsPerWeek.value = cachedProfile.sessionsPerWeek.clamp(3, 5);
  }

  @override
  void dispose() {
    _heightController.dispose();
    _weightController.dispose();
    _sessionsPerWeek.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF0C0C0C),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text(
            'Personalize with AI',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: AppSpacing.md),
                _buildNumberField(
                  label: 'Height (cm)',
                  controller: _heightController,
                  validator: (v) {
                    final value = double.tryParse(v ?? '');
                    if (value == null || value < 120) {
                      return 'Enter a valid height';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildNumberField(
                  label: 'Weight (kg)',
                  controller: _weightController,
                  validator: (v) {
                    final value = double.tryParse(v ?? '');
                    if (value == null || value < 35) {
                      return 'Enter a valid weight';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildDropdown(
                  label: 'Goal',
                  value: _goal,
                  items: const [
                    'General fitness',
                    'Weight loss',
                    'Muscle gain',
                    'Improve endurance',
                  ],
                  onChanged: (v) => setState(() => _goal = v ?? _goal),
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildFrequencySelector(),
                const SizedBox(height: AppSpacing.sm),
                _buildDropdown(
                  label: 'Training location',
                  value: _location,
                  items: const ['Gym', 'Home', 'Outdoor'],
                  onChanged: (v) => setState(() => _location = v ?? _location),
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildDropdown(
                  label: 'Experience level',
                  value: _experience,
                  items: const ['Beginner', 'Intermediate', 'Advanced'],
                  onChanged: (v) =>
                      setState(() => _experience = v ?? _experience),
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildDropdown(
                  label: 'Activity baseline',
                  value: _activity,
                  items: const [
                    'Lightly active',
                    'Moderately active',
                    'Very active',
                  ],
                  onChanged: (v) => setState(() => _activity = v ?? _activity),
                ),
                const SizedBox(height: AppSpacing.lg),
                const SizedBox(height: AppSpacing.xl),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                      ),
                    ),
                    onPressed: _submitting ? null : _submit,
                    child: _submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Generate my plan',
                            style: TextStyle(
                              fontFamily: 'Barlow',
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text(
          'Tell us about you',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        SizedBox(height: AppSpacing.s6),
        Text(
          'We will create an adaptive plan with AI that fits your schedule and recovery.',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 14,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  Widget _buildNumberField({
    required String label,
    required TextEditingController controller,
    required String? Function(String?) validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 14,
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: AppSpacing.s6),
        TextFormField(
          controller: controller,
          validator: validator,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFF1F2124),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadii.md),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.s14,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 14,
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: AppSpacing.s6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          decoration: BoxDecoration(
            color: const Color(0xFF1F2124),
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: DropdownButton<String>(
            value: value,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            dropdownColor: const Color(0xFF1F2124),
            style: const TextStyle(fontFamily: 'Barlow', color: Colors.white),
            icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white70),
            items: items
                .map(
                  (item) =>
                      DropdownMenuItem<String>(value: item, child: Text(item)),
                )
                .toList(),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildFrequencySelector() {
    return ValueListenableBuilder<int>(
      valueListenable: _sessionsPerWeek,
      builder: (context, value, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Activity frequency (sessions/week)',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 14,
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: AppSpacing.s6),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _sessionOptions.map((option) {
                final selected = option == value;
                return InkWell(
                  onTap: () => _sessionsPerWeek.value = option,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  child: Ink(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.s14,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primary.withValues(alpha: 0.18)
                          : const Color(0xFF1F2124),
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      border: Border.all(
                        color: selected
                            ? AppColors.primary
                            : Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                    child: Text(
                      '$option sessions',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : Colors.white70,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        );
      },
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final hasAccess = await ensurePremiumFeatureAccess(
      context,
      featureKey: premiumFeatureAiPlanGeneration,
      sourceLabel: 'AI plan generation',
    );
    if (!hasAccess || !mounted) return;

    final height = double.tryParse(_heightController.text) ?? 0;
    final weight = double.tryParse(_weightController.text) ?? 0;
    final profile = AiProfile(
      heightCm: height,
      weightKg: weight,
      goal: _goal,
      activityLevel: _activity,
      trainingLocation: _location,
      experience: _experience,
      sessionsPerWeek: _sessionsPerWeek.value,
    );
    setState(() => _submitting = true);
    await AiPersonalizationService.saveProfile(profile);
    if (!mounted) return;
    setState(() => _submitting = false);
    Navigator.of(context).pushReplacement(
      softFadeSlideRoute(
        AiAnalysisScreen(
          profile: profile,
          archiveCurrentPlan: widget.archiveCurrentPlan,
        ),
      ),
    );
  }

  String _formatMetric(double value) {
    return value % 1 == 0 ? value.toInt().toString() : value.toString();
  }

  String _normalizeGoal(String value) {
    final normalized = value.trim().toLowerCase();
    switch (normalized) {
      case 'weight_loss':
      case 'weight loss':
        return 'Weight loss';
      case 'muscle_gain':
      case 'muscle gain':
        return 'Muscle gain';
      case 'improve_endurance':
      case 'improve endurance':
        return 'Improve endurance';
      default:
        return 'General fitness';
    }
  }

  String _normalizeActivity(String value) {
    final normalized = value.trim().toLowerCase().replaceAll('_', ' ');
    if (normalized.contains('light')) return 'Lightly active';
    if (normalized.contains('very')) return 'Very active';
    return 'Moderately active';
  }

  String _normalizeLocation(String value) {
    switch (value.trim().toLowerCase()) {
      case 'home':
        return 'Home';
      case 'outdoor':
        return 'Outdoor';
      default:
        return 'Gym';
    }
  }

  String _normalizeExperience(String value) {
    switch (value.trim().toLowerCase()) {
      case 'advanced':
        return 'Advanced';
      case 'intermediate':
        return 'Intermediate';
      default:
        return 'Beginner';
    }
  }
}
