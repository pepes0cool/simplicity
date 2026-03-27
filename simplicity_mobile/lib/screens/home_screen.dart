import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simplicity_mobile/widgets/home/home_greeting_card.dart';
import 'package:simplicity_mobile/widgets/home/home_program_card.dart';
import 'package:simplicity_mobile/widgets/home/home_summary_card.dart';
import 'package:simplicity_mobile/widgets/home/home_ai_summary_card.dart';
import 'package:simplicity_mobile/widgets/home/home_design.dart';
import 'package:simplicity_mobile/widgets/home/home_weekly_activity_card.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onOpenMeals;

  const HomeScreen({super.key, this.onOpenMeals});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _bgGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF8B0A1D), Color(0xFF2A090E), Color(0xFF121213)],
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
                      SizedBox(height: 6),
                      const HomeGreetingCard(),
                      const SizedBox(height: 14),
                      const HomeAiSummaryCard(cardColor: _aiCardColor),
                      const SizedBox(height: 14),
                      const HomeProgramCard(cardColor: homeCardColor),
                      const SizedBox(height: 12),
                      const HomeWeeklyActivityCard(cardColor: homeCardColor),
                      const SizedBox(height: 12),
                      HomeSummaryCard(
                        cardColor: homeCardColor,
                        onLogFoodTap: widget.onOpenMeals,
                      ),
                      const SizedBox(height: 12),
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
