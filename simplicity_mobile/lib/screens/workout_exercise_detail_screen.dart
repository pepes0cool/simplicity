import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class WorkoutExerciseDetailScreen extends StatefulWidget {
  final ExerciseSummary exercise;

  const WorkoutExerciseDetailScreen({super.key, required this.exercise});

  @override
  State<WorkoutExerciseDetailScreen> createState() =>
      _WorkoutExerciseDetailScreenState();
}

class _WorkoutExerciseDetailScreenState
    extends State<WorkoutExerciseDetailScreen> {
  bool _showControls = true;
  Timer? _hideTimer;
  late Future<ExerciseDetail> _detailFuture;

  @override
  void initState() {
    super.initState();
    _startHideTimer();
    _detailFuture = ApiService.getExerciseDetail(widget.exercise.id);
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = true);
    _startHideTimer();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111315),
      body: SafeArea(
        child: FutureBuilder<ExerciseDetail>(
          future: _detailFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return _buildLoading();
            }
            if (snapshot.hasError) {
              return _buildError(snapshot.error.toString());
            }
            final detail = snapshot.data!;
            return _buildContent(detail);
          },
        ),
      ),
      bottomNavigationBar: _BottomNavBar(
        currentIndex: 1,
        onItemSelected: (index) {
          Navigator.of(context).pushAndRemoveUntil(
            softFadeSlideRoute(DashboardScreen(initialIndex: index)),
            (route) => false,
          );
        },
      ),
    );
  }

  Widget _buildLoading() {
    return Column(
      children: [
        _buildHeader(widget.exercise.name),
        const Expanded(
          child: Center(
            child: CircularProgressIndicator(color: Color(0xFFDD0426)),
          ),
        ),
      ],
    );
  }

  Widget _buildError(String message) {
    return Column(
      children: [
        _buildHeader(widget.exercise.name),
        Expanded(
          child: Center(
            child: Text(
              message,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 14,
                color: Colors.white70,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContent(ExerciseDetail detail) {
    final primaryImage = _pickImage(detail, 0);
    final secondaryImage = _pickImage(detail, 1) ?? primaryImage;
    return Column(
      children: [
        _buildHeader(detail.name),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeroImage(primaryImage),
                const SizedBox(height: 24),
                _buildSectionTitle('EXERCISE OVERVIEW'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _MetricCard(
                      value: detail.level ?? 'N/A',
                      unit: '',
                      label: 'Level',
                    ),
                    const SizedBox(width: 12),
                    _MetricCard(
                      value: detail.category ?? 'N/A',
                      unit: '',
                      label: 'Category',
                    ),
                    const SizedBox(width: 12),
                    _MetricCard(
                      value: detail.equipment ?? 'N/A',
                      unit: '',
                      label: 'Equipment',
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _buildSectionTitle('MORE IMAGES'),
                const SizedBox(height: 12),
                _buildHeroImage(secondaryImage),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
              ),
            ),
          ),
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroImage(String? imageUrl) {
    return GestureDetector(
      onTap: _toggleControls,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: imageUrl == null
                  ? Image.asset(
                      'assets/images/workout/workout.png',
                      fit: BoxFit.cover,
                    )
                  : Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Image.asset(
                        'assets/images/workout/workout.png',
                        fit: BoxFit.cover,
                      ),
                    ),
            ),
            Positioned.fill(
              child: Center(
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: _showControls ? 1 : 0,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white70,
                        ),
                        child: const Icon(
                          Icons.skip_previous,
                          color: Color(0xFF111315),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 50,
                        height: 50,
                        decoration: const BoxDecoration(
                          color: Colors.white70,
                          shape: BoxShape.circle,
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
                      const SizedBox(width: 12),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white70,
                        ),
                        child: const Icon(
                          Icons.skip_next,
                          color: Color(0xFF111315),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontFamily: 'Barlow',
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        color: Colors.white,
      ),
    );
  }

  String? _pickImage(ExerciseDetail detail, int index) {
    if (detail.images.length > index) {
      return ApiService.resolveImageUrl(detail.images[index]);
    }
    return ApiService.resolveImageUrl(detail.imageUrl);
  }
}

class _MetricCard extends StatelessWidget {
  final String value;
  final String unit;
  final String label;

  const _MetricCard({
    required this.value,
    required this.unit,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final hasUnit = unit.isNotEmpty;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1D1F),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            const CircleAvatar(
              radius: 18,
              backgroundColor: Color(0xFF303437),
            ),
            const SizedBox(height: 12),
            RichText(
              text: TextSpan(
                text: value,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
                children: [
                  if (hasUnit)
                    TextSpan(
                      text: ' $unit',
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.white70,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 12,
                color: Color(0xFF9EA4AA),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onItemSelected;

  const _BottomNavBar({
    required this.currentIndex,
    required this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      _BottomItem(
        label: 'Home',
        activeAsset: 'assets/images/home/red.png',
        inactiveAsset: 'assets/images/home/white.png',
      ),
      _BottomItem(
        label: 'Workouts',
        activeAsset: 'assets/images/workout/red.png',
        inactiveAsset: 'assets/images/workout/white.png',
      ),
      _BottomItem(
        label: 'Meal plans',
        activeAsset: 'assets/images/meal/red.png',
        inactiveAsset: 'assets/images/meal/white.png',
      ),
      _BottomItem(
        label: 'Community',
        activeAsset: 'assets/images/community/red.png',
        inactiveAsset: 'assets/images/community/white.png',
      ),
      _BottomItem(
        label: 'Profile',
        activeAsset: 'assets/images/profile/red.png',
        inactiveAsset: 'assets/images/profile/white.png',
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141619),
        borderRadius: BorderRadius.circular(24),
      ),
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Row(
        children: List.generate(items.length, (index) {
          final item = items[index];
          final active = index == currentIndex;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onItemSelected(index),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    active ? item.activeAsset : item.inactiveAsset,
                    width: 24,
                    height: 24,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.label,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: active ? const Color(0xFFDD0426) : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _BottomItem {
  final String label;
  final String activeAsset;
  final String inactiveAsset;

  const _BottomItem({
    required this.label,
    required this.activeAsset,
    required this.inactiveAsset,
  });
}
