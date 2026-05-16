import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simplicity_mobile/bloc/signup/signup_cubit.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';

class Signup4Screen extends StatefulWidget {
  const Signup4Screen({super.key});

  @override
  State<Signup4Screen> createState() => _Signup4ScreenState();
}

class _Signup4ScreenState extends State<Signup4Screen> {
  bool _preparingPlan = false;
  AiBackendPlan? _readyPlan;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.showTransparentForDuration();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<SignupCubit>().state.phase != SignupPhase.completed) {
        Navigator.of(context).maybePop();
        return;
      }
      _prepareAiPlan();
    });
  }

  @override
  void dispose() {
    StatusBarHelper.show();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final signupState = context.watch<SignupCubit>().state;
    if (signupState.phase != SignupPhase.completed) {
      return const Scaffold(
        backgroundColor: AppColors.scaffold,
        body: SizedBox.shrink(),
      );
    }
    final email = signupState.data.email;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4B0000), Color(0xFF000000)],
            stops: [0.0, 0.82],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpacing.s110),
                const Text(
                  "YOU'RE ALL SET!",
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'Your email has been verified and your Simplicity account is ready.',
                  style: TextStyle(
                    fontFamily: 'FS PF BeauSans Pro',
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    height: 1.6,
                    color: Colors.white70,
                  ),
                ),
                if (_preparingPlan || _readyPlan != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s14,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(AppRadii.lg),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: _preparingPlan
                              ? const CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                )
                              : const Icon(
                                  Icons.auto_awesome,
                                  color: AppColors.primary,
                                  size: 18,
                                ),
                        ),
                        const SizedBox(width: AppSpacing.s10),
                        Expanded(
                          child: Text(
                            _preparingPlan
                                ? 'Preparing your AI Coach plan from the profile you already entered...'
                                : 'Your AI Coach plan is ready on the dashboard.',
                            style: const TextStyle(
                              fontFamily: 'FS PF BeauSans Pro',
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Colors.white70,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.s18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s14,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle,
                        color: AppColors.primary,
                        size: 18,
                      ),
                      const SizedBox(width: AppSpacing.s10),
                      Expanded(
                        child: Text(
                          email,
                          style: const TextStyle(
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
                const Spacer(),
                Center(
                  child: Assets.images.a4Signup4.image(
                    width: 128,
                    height: 128,
                    color: Colors.white,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _preparingPlan
                      ? null
                      : () {
                          Navigator.of(context).pushAndRemoveUntil(
                            softFadeSlideRoute(
                              const DashboardScreen(initialIndex: 0),
                            ),
                            (route) => false,
                          );
                        },
                  child: Container(
                    width: double.infinity,
                    height: 52,
                    decoration: BoxDecoration(
                      color: _preparingPlan
                          ? AppColors.primary.withValues(alpha: 0.55)
                          : AppColors.primary,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Center(
                      child: _preparingPlan
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Go to Dashboard',
                              style: TextStyle(
                                fontFamily: 'Barlow',
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _prepareAiPlan() async {
    final signup = context.read<SignupCubit>().state.data;
    final hasProfileMetrics =
        signup.heightCm != null && signup.weightKg != null;
    if (!hasProfileMetrics || _preparingPlan) return;

    setState(() => _preparingPlan = true);
    final plan = await AiPersonalizationService.ensureBackendPlan();
    if (!mounted) return;
    setState(() {
      _readyPlan = plan;
      _preparingPlan = false;
    });
  }
}
