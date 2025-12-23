import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simplicity_mobile/widgets/home/home_greeting_card.dart';
import 'package:simplicity_mobile/widgets/home/home_program_card.dart';
import 'package:simplicity_mobile/widgets/home/home_summary_card.dart';
import 'package:simplicity_mobile/widgets/home/home_weekly_activity_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _bgGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFFA61023),
      Color(0xFF0C0C0C),
    ],
    stops: [0.0, 0.75],
  );

  static const _cardColorDark = Color(0xFF171314);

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
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 10, 16, 24 + padding.bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  _StatusRow(),
                  SizedBox(height: 14),
                  HomeGreetingCard(),
                  SizedBox(height: 14),
                  HomeProgramCard(cardColor: _cardColorDark),
                  SizedBox(height: 14),
                  HomeWeeklyActivityCard(cardColor: _cardColorDark),
                  SizedBox(height: 14),
                  HomeSummaryCard(cardColor: _cardColorDark),
                  SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          '9:41',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: Colors.white,
          ),
        ),
        Row(
          children: const [
            Icon(Icons.signal_cellular_4_bar, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Icon(Icons.wifi, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Icon(Icons.battery_full, color: Colors.white, size: 20),
          ],
        ),
      ],
    );
  }
}
