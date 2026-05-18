import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/models/ai_plan.dart';
import 'package:simplicity_mobile/screens/ai_plan_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class AiAnalysisScreen extends StatefulWidget {
  final AiProfile profile;
  final bool archiveCurrentPlan;

  const AiAnalysisScreen({
    super.key,
    required this.profile,
    this.archiveCurrentPlan = false,
  });

  @override
  State<AiAnalysisScreen> createState() => _AiAnalysisScreenState();
}

class _AiAnalysisScreenState extends State<AiAnalysisScreen> {
  double _progress = 0.0;
  String _currentStep = 'Reading your profile';
  Timer? _timer;

  final _steps = const [
    'Reading your profile',
    'Calculating energy needs',
    'Building weekly blocks',
    'Balancing recovery',
  ];

  @override
  void initState() {
    super.initState();
    _startTimeline();
    _runGeneration();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimeline() {
    int stepIndex = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 650), (timer) {
      setState(() {
        _progress = (_progress + 0.18).clamp(0.0, 1.0);
        _currentStep = _steps[stepIndex];
      });
      stepIndex = (stepIndex + 1) % _steps.length;
    });
  }

  Future<void> _runGeneration() async {
    try {
      final plan = await ApiService.generateAiPlan(
        preferences: AiPlanPreferences(
          startDate: DateTime.now(),
          primaryGoal: widget.profile.goal,
          sessionsPerWeek: widget.profile.sessionsPerWeek,
          experience: widget.profile.experience,
          location: widget.profile.trainingLocation,
        ),
        archiveCurrentPlan: widget.archiveCurrentPlan,
      );
      if (!mounted) return;
      _timer?.cancel();
      _progress = 1.0;
      Future.delayed(const Duration(milliseconds: 400), () {
        if (!mounted) return;
        Navigator.of(
          context,
        ).pushReplacement(softFadeSlideRoute(AiPlanScreen(plan: plan)));
      });
    } catch (error) {
      if (!mounted) return;
      _timer?.cancel();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to generate your AI plan. $error')),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0C0C0C),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'AI is crafting your plan',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              const Text(
                'We blend your goal, weekly cadence, and training location to balance stress & recovery.',
                style: TextStyle(fontFamily: 'Barlow', color: Colors.white70),
              ),
              const SizedBox(height: AppSpacing.xl),
              LinearPercentIndicator(
                padding: EdgeInsets.zero,
                percent: _progress.clamp(0.0, 1.0),
                barRadius: const Radius.circular(AppRadii.lg),
                lineHeight: 10,
                backgroundColor: Colors.white12,
                progressColor: AppColors.primary,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _currentStep,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Expanded(
                child: ListView.separated(
                  itemCount: _steps.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final active = index == 0;
                    return _buildSkeletonRow(
                      title: _steps[index],
                      active: active,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSkeletonRow({required String title, required bool active}) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s14),
      decoration: BoxDecoration(
        color: const Color(0xFF171314),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? AppColors.primary : Colors.white12,
            ),
            child: active
                ? const Center(
                    child: SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  )
                : const Icon(Icons.check, size: 16, color: Colors.white60),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                _shimmerBar(width: 0.85),
                const SizedBox(height: AppSpacing.s6),
                _shimmerBar(width: 0.55),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _shimmerBar({required double width}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOut,
          width: constraints.maxWidth * width,
          height: 10,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppRadii.sm),
          ),
        );
      },
    );
  }
}
