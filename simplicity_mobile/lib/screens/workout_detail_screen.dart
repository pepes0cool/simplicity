import 'package:flutter/material.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/screens/workout_exercise_detail_screen.dart';

class WorkoutDetailScreen extends StatefulWidget {
  final String category;

  const WorkoutDetailScreen({
    super.key,
    required this.category,
  });

  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  final TextEditingController _searchController = TextEditingController();
  late final List<WorkoutExercise> _workouts;
  late final String _bodyFocusLabel;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.show();
    _bodyFocusLabel = _mapBodyFocus(widget.category);
    _workouts = List.generate(
      6,
      (index) => WorkoutExercise(
        title: 'Workout Exercise Name',
        duration: '10 min',
        bodyFocus: _bodyFocusLabel,
        calories: '200 kcal',
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111315),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            const SizedBox(height: 20),
            _buildControlRow(),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                physics: const BouncingScrollPhysics(),
                itemCount: _workouts.length,
                separatorBuilder: (_, __) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  return _WorkoutCard(
                    exercise: _workouts[index],
                    onTap: () => _openExerciseDetail(_workouts[index]),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: const Icon(
                Icons.arrow_back_ios_new,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
          Text(
            '${widget.category.toUpperCase()} WORKOUT',
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              height: 36,
              width: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: const Color(0xFF26282B),
              ),
              child: Center(
                child: Image.asset(
                  'assets/images/workout/detail.png',
                  width: 18,
                  height: 18,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF303437)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const Icon(Icons.search, color: Colors.white70),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        color: Colors.white,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Search....',
                        hintStyle: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          color: Color(0xFF8C9198),
                        ),
                        border: InputBorder.none,
                        isCollapsed: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          _buildSquareButton(
            Image.asset(
              'assets/images/workout/detail.png',
              width: 18,
              height: 18,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          _buildSquareButton(
            const Icon(Icons.tune, color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildSquareButton(Widget child) {
    return Container(
      height: 48,
      width: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF303437)),
      ),
      child: Center(child: child),
    );
  }

  String _mapBodyFocus(String category) {
    switch (category.toLowerCase()) {
      case 'upper body':
        return 'Upper body';
      case 'lower body':
        return 'Lower body';
      case 'core':
        return 'Core';
      case 'glutes':
        return 'Glutes';
      case 'mobility':
        return 'Mobility';
      default:
        return 'All body';
    }
  }

  void _openExerciseDetail(WorkoutExercise exercise) {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            WorkoutExerciseDetailScreen(exercise: exercise),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curvedAnimation =
              CurvedAnimation(parent: animation, curve: Curves.easeInOut);
          return FadeTransition(
            opacity: curvedAnimation,
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 250),
      ),
    );
  }
}

class _WorkoutCard extends StatelessWidget {
  final WorkoutExercise exercise;
  final VoidCallback onTap;

  const _WorkoutCard({required this.exercise, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: const Color(0xFF1B1D1F),
        ),
        clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/images/workout/workout.png',
                        fit: BoxFit.cover,
                      ),
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              Colors.black54,
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: Center(
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white70,
                    ),
                    child: Center(
                      child: Image.asset(
                        'assets/images/workout/play.png',
                        width: 20,
                        height: 20,
                        color: const Color(0xFF111315),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: 8,
                child: IconButton(
                  onPressed: () {},
                  icon: const Icon(
                    Icons.more_horiz,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exercise.title,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _InfoPill(
                      asset: 'assets/images/workout/duration.png',
                      label: exercise.duration,
                    ),
                    _InfoPill(
                      asset: 'assets/images/workout/human.png',
                      label: exercise.bodyFocus,
                    ),
                    _InfoPill(
                      asset: 'assets/images/workout/calories.png',
                      label: exercise.calories,
                    ),
                  ],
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

class _InfoPill extends StatelessWidget {
  final String asset;
  final String label;

  const _InfoPill({
    required this.asset,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset(
          asset,
          width: 16,
          height: 16,
          color: Colors.white,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Color(0xFFCFD2D8),
          ),
        ),
      ],
    );
  }
}

class WorkoutExercise {
  final String title;
  final String duration;
  final String bodyFocus;
  final String calories;

  const WorkoutExercise({
    required this.title,
    required this.duration,
    required this.bodyFocus,
    required this.calories,
  });
}
