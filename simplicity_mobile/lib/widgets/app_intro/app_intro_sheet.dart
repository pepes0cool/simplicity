import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';

class AppIntroSheet extends StatefulWidget {
  final Future<void> Function() onComplete;

  const AppIntroSheet({super.key, required this.onComplete});

  @override
  State<AppIntroSheet> createState() => _AppIntroSheetState();
}

class _AppIntroSheetState extends State<AppIntroSheet> {
  final PageController _controller = PageController();
  int _index = 0;

  static const _items = [
    _IntroItem(
      icon: Icons.auto_awesome_rounded,
      title: 'Start with your AI plan',
      body:
          'Review your daily training and nutrition targets, then adjust the plan as your goals change.',
    ),
    _IntroItem(
      icon: Icons.fitness_center_rounded,
      title: 'Build and track workouts',
      body:
          'Choose a workout, start a session, and use progress history to keep each week structured.',
    ),
    _IntroItem(
      icon: Icons.restaurant_menu_rounded,
      title: 'Keep meals aligned',
      body:
          'Create meal plans, log food, and compare your daily intake against calorie and protein targets.',
    ),
    _IntroItem(
      icon: Icons.notifications_active_rounded,
      title: 'Stay connected',
      body:
          'Use notifications and community updates to follow requests, messages, challenges, and reminders.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await widget.onComplete();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _next() async {
    if (_index == _items.length - 1) {
      await _finish();
      return;
    }
    await _controller.nextPage(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == _items.length - 1;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.s10,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Welcome to Simplicity',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _finish,
                  child: const Text(
                    'Skip',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      color: Colors.white60,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 250,
              child: PageView.builder(
                controller: _controller,
                itemCount: _items.length,
                onPageChanged: (value) => setState(() => _index = value),
                itemBuilder: (context, index) =>
                    _IntroCard(item: _items[index]),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Row(
                  children: List.generate(_items.length, (dotIndex) {
                    final selected = dotIndex == _index;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.only(right: AppSpacing.xxs),
                      width: selected ? 22 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.primary
                            : Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                    );
                  }),
                ),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(116, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                  ),
                  onPressed: _next,
                  child: Text(
                    isLast ? 'Get started' : 'Next',
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontWeight: FontWeight.w800,
                    ),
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

class _IntroCard extends StatelessWidget {
  final _IntroItem item;

  const _IntroCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.r18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppRadii.lg),
            ),
            child: Icon(item.icon, color: AppColors.primary, size: 26),
          ),
          const Spacer(),
          Text(
            item.title,
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.s10),
          Text(
            item.body,
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white70,
              fontSize: 14,
              height: 1.45,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroItem {
  final IconData icon;
  final String title;
  final String body;

  const _IntroItem({
    required this.icon,
    required this.title,
    required this.body,
  });
}
