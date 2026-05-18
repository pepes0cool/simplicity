import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:flutter/services.dart';
import 'package:simplicity_mobile/widgets/home/home_greeting_card.dart';
import 'package:simplicity_mobile/widgets/home/home_program_card.dart';
import 'package:simplicity_mobile/widgets/home/home_summary_card.dart';
import 'package:simplicity_mobile/widgets/home/home_ai_summary_card.dart';
import 'package:simplicity_mobile/widgets/home/home_design.dart';
import 'package:simplicity_mobile/widgets/home/home_weekly_activity_card.dart';
import 'package:simplicity_mobile/widgets/home/home_weight_progress_card.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onOpenMeals;
  final VoidCallback? onOpenWorkouts;

  const HomeScreen({super.key, this.onOpenMeals, this.onOpenWorkouts});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _bgGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF8B0A1D), Color(0xFF2A090E), AppColors.scaffold],
    stops: [0.0, 0.38, 0.78],
  );

  static const _aiCardColor = Color(0xFF171314);

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.of(context).padding;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Container(
        decoration: const BoxDecoration(gradient: _bgGradient),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Stack(
              children: [
                const Positioned(
                  top: -120,
                  left: -40,
                  right: -40,
                  child: IgnorePointer(
                    child: SizedBox(
                      height: 360,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(0, -0.9),
                            radius: 1.15,
                            colors: [
                              Color(0x55D61530),
                              Color(0x11000000),
                              Colors.transparent,
                            ],
                            stops: [0.0, 0.56, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + padding.bottom),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: AppSpacing.s6),
                      const HomeGreetingCard(),
                      const SizedBox(height: AppSpacing.s14),
                      HomeAiSummaryCard(
                        cardColor: _aiCardColor,
                        onOpenMeals: widget.onOpenMeals,
                        onOpenWorkouts: widget.onOpenWorkouts,
                      ),
                      const SizedBox(height: AppSpacing.s14),
                      const HomeProgramCard(cardColor: homeCardColor),
                      const SizedBox(height: AppSpacing.sm),
                      const HomeWeeklyActivityCard(cardColor: homeCardColor),
                      const SizedBox(height: AppSpacing.sm),
                      HomeSummaryCard(
                        cardColor: homeCardColor,
                        onLogFoodTap: widget.onOpenMeals,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const HomeWeightProgressCard(cardColor: homeCardColor),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
