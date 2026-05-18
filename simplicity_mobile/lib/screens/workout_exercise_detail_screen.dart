import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/widgets/app_bottom_nav.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';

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
      backgroundColor: AppColors.screenBackground,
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
      bottomNavigationBar: AppBottomNav(
        currentIndex: 1,
        onChanged: (index) {
          DashboardScreen.switchToExistingTab(context, index);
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
            child: CircularProgressIndicator(color: AppColors.primary),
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
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xxs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeroImage(primaryImage),
                const SizedBox(height: AppSpacing.xl),
                _buildSectionTitle('EXERCISE OVERVIEW'),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    _MetricCard(
                      icon: Icons.speed_rounded,
                      value: detail.level ?? 'N/A',
                      unit: '',
                      label: 'Level',
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _MetricCard(
                      icon: Icons.fitness_center_rounded,
                      value: detail.category ?? 'N/A',
                      unit: '',
                      label: 'Category',
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _MetricCard(
                      icon: Icons.handyman_rounded,
                      value: detail.equipment ?? 'N/A',
                      unit: '',
                      label: 'Equipment',
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                _buildSectionTitle('MORE IMAGES'),
                const SizedBox(height: AppSpacing.sm),
                _buildHeroImage(secondaryImage),
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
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
    final heroWidth = MediaQuery.sizeOf(context).width - 32;
    final heroHeight = heroWidth * (9 / 16);
    return GestureDetector(
      onTap: _toggleControls,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.r16),
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: AppNetworkImage(
                imageUrl: imageUrl,
                cacheWidth: heroWidth,
                cacheHeight: heroHeight,
                fallback: Assets.images.workout.workout.svg(fit: BoxFit.cover),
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
                          color: AppColors.screenBackground,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        width: 50,
                        height: 50,
                        decoration: const BoxDecoration(
                          color: Colors.white70,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Assets.images.workout.play.image(
                            width: 20,
                            height: 20,
                            color: AppColors.screenBackground,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white70,
                        ),
                        child: const Icon(
                          Icons.skip_next,
                          color: AppColors.screenBackground,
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
      return ApiService.resolveExerciseImageUrl(detail.images[index]);
    }
    return ApiService.resolveExerciseImageUrl(detail.imageUrl);
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String unit;
  final String label;

  const _MetricCard({
    required this.icon,
    required this.value,
    required this.unit,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final hasUnit = unit.isNotEmpty;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.r16),
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withValues(alpha: 0.14),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.32),
                ),
              ),
              child: Icon(icon, color: AppColors.primaryAccent, size: 20),
            ),
            const SizedBox(height: AppSpacing.sm),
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
            const SizedBox(height: AppSpacing.xxs),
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
