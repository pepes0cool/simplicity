import 'package:flutter/material.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/screens/workout_detail_screen.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class WorkoutScreen extends StatelessWidget {
  const WorkoutScreen({super.key});

  static const List<String> _categories = [
    'Strength',
    'Powerlifting',
    'Olympic Weightlifting',
    'Strongman',
    'Cardio',
    'Plyometrics',
    'Stretching',
    'Bodybuilding',
  ];

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.72,
      ),
      physics: const BouncingScrollPhysics(),
      itemCount: _categories.length,
      itemBuilder: (context, index) {
        final category = _categories[index];
        return _WorkoutCard(
          title: category,
          onTap: () => _openDetail(context, category),
        );
      },
    );
  }

  void _openDetail(BuildContext context, String category) {
    Navigator.of(context)
        .push(softFadeSlideRoute(WorkoutDetailScreen(category: category)));
  }
}

class _WorkoutCard extends StatelessWidget {
  final String title;
  final VoidCallback onTap;

  const _WorkoutCard({required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/workout_list.png',
                    fit: BoxFit.cover,
                  ),
                ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0E0F11).withOpacity(0.8),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_forward,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
