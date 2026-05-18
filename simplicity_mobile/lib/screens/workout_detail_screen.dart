import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/models/workout.dart';
import 'package:simplicity_mobile/screens/workout_exercise_detail_screen.dart';
import 'package:simplicity_mobile/screens/workout_session_detail_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/utils/status_bar_helper.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';

class WorkoutDetailScreen extends StatefulWidget {
  final String category;
  final String? displayTitle;
  final String? categoryQuery;
  final String initialQuery;
  final int? workoutId;
  final WorkoutDetail? initialWorkout;

  const WorkoutDetailScreen({
    super.key,
    this.category = '',
    this.displayTitle,
    this.categoryQuery,
    this.initialQuery = '',
    this.workoutId,
    this.initialWorkout,
  });

  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  List<ExerciseSummary> _exercises = const [];
  WorkoutDetail? _workout;
  bool _isLoading = true;
  bool _isStartingSession = false;
  String? _errorMessage;

  bool get _usesWorkoutDetail =>
      widget.workoutId != null || widget.initialWorkout != null;

  @override
  void initState() {
    super.initState();
    StatusBarHelper.show();
    _searchController.text = widget.initialQuery;
    _workout = widget.initialWorkout;
    if (_usesWorkoutDetail) {
      _fetchWorkout();
    } else {
      _fetchExercises(query: widget.initialQuery);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchWorkout() async {
    final initialWorkout = widget.initialWorkout;
    if (initialWorkout != null) {
      setState(() {
        _workout = initialWorkout;
        _isLoading = false;
        _errorMessage = null;
      });
      return;
    }

    final workoutId = widget.workoutId;
    if (workoutId == null) {
      setState(() {
        _errorMessage = 'Workout is not available.';
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final workout = await ApiService.getWorkoutDetail(workoutId);
      if (!mounted) return;
      setState(() {
        _workout = workout;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyErrorMessage(
          error,
          fallback: 'Unable to load workout. Please try again.',
        );
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchExercises({String query = ''}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final exercises = await ApiService.searchExercises(
        category: (widget.categoryQuery ?? widget.category.toLowerCase())
            .trim(),
        query: query,
      );
      if (!mounted) return;
      setState(() {
        _exercises = exercises;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyErrorMessage(
          error,
          fallback: 'Unable to load exercises. Please try again.',
        );
        _isLoading = false;
      });
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (_usesWorkoutDetail) {
        if (mounted) {
          setState(() {});
        }
        return;
      }
      _fetchExercises(query: value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            const SizedBox(height: AppSpacing.lg),
            _buildControlRow(),
            const SizedBox(height: AppSpacing.md),
            Expanded(child: _buildBody()),
            const SizedBox(height: AppSpacing.xs),
          ],
        ),
      ),
      bottomNavigationBar: _usesWorkoutDetail && _workout != null
          ? SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _isLoading || _isStartingSession
                        ? null
                        : _startOrResumeSession,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.xl),
                      ),
                    ),
                    child: _isStartingSession
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Start workout session',
                            style: TextStyle(
                              fontFamily: 'Barlow',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_errorMessage != null) {
      return Center(
        child: Text(
          _errorMessage!,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 14,
            color: Colors.white70,
          ),
          textAlign: TextAlign.center,
        ),
      );
    }

    final workoutExercises = _visibleWorkoutExercises;
    if (_usesWorkoutDetail && _workout != null) {
      if (workoutExercises.isEmpty) {
        return const Center(
          child: Text(
            'No exercises found',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              color: Colors.white70,
            ),
          ),
        );
      }

      return ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        physics: const BouncingScrollPhysics(),
        itemCount: workoutExercises.length,
        separatorBuilder: (context, index) =>
            const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          final exercise = workoutExercises[index];
          return _WorkoutCard(
            title: exercise.name,
            imageUrl: ApiService.resolveImageUrl(exercise.firstImageUrl),
            primaryLabel: exercise.setAndRepLabel,
            secondaryLabel: exercise.equipment ?? 'Exercise',
            tertiaryLabel: '${exercise.restSeconds}s rest',
            onTap: () => _openExerciseDetail(
              exercise.toExerciseSummary(
                workoutDifficulty: _workout!.difficulty,
                workoutCategory: _workout!.category,
              ),
            ),
          );
        },
      );
    }

    if (_exercises.isEmpty) {
      return const Center(
        child: Text(
          'No exercises found',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 14,
            color: Colors.white70,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      physics: const BouncingScrollPhysics(),
      itemCount: _exercises.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        final exercise = _exercises[index];
        return _WorkoutCard(
          title: exercise.name,
          imageUrl: ApiService.resolveImageUrl(exercise.imageUrl),
          primaryLabel: _displayValue(exercise.level, 'Level'),
          secondaryLabel: _displayValue(exercise.category, 'Category'),
          tertiaryLabel: _displayValue(exercise.equipment, 'Equipment'),
          onTap: () => _openExerciseDetail(exercise),
        );
      },
    );
  }

  List<WorkoutDetailExercise> get _visibleWorkoutExercises {
    final workout = _workout;
    if (workout == null) return const [];
    final query = _searchController.text.trim().toLowerCase();
    return workout.exercises.where((exercise) {
      if (query.isEmpty) return true;
      final haystack = [
        exercise.name,
        exercise.equipment ?? '',
        exercise.tempo ?? '',
        exercise.setAndRepLabel,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList()..sort((left, right) => left.orderNo.compareTo(right.orderNo));
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: const Align(
                alignment: Alignment.centerLeft,
                child: Icon(
                  Icons.arrow_back_ios_new,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              _headerTitle,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Container(
            height: 36,
            width: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.md),
              color: const Color(0xFF26282B),
            ),
            child: Center(
              child: Assets.images.workout.detail.image(
                width: 18,
                height: 18,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _headerTitle {
    final workout = _workout;
    if (workout != null) {
      return (widget.displayTitle ?? workout.title).toUpperCase();
    }
    return widget.displayTitle ?? '${widget.category.toUpperCase()} WORKOUT';
  }

  Widget _buildControlRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadii.lg),
                border: Border.all(color: AppColors.border),
              ),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                children: [
                  const Icon(Icons.search, color: Colors.white70),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 14,
                        color: Colors.white,
                      ),
                      decoration: InputDecoration(
                        hintText: _usesWorkoutDetail
                            ? 'Search workout exercises...'
                            : 'Search....',
                        hintStyle: const TextStyle(
                          fontFamily: 'Barlow',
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
          const SizedBox(width: AppSpacing.sm),
          _buildSquareButton(
            Image.asset(
              'assets/images/workout/detail.png',
              width: 18,
              height: 18,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          _buildSquareButton(const Icon(Icons.tune, color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _buildSquareButton(Widget child) {
    return Container(
      height: 48,
      width: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(child: child),
    );
  }

  String _displayValue(String? value, String fallback) {
    if (value == null || value.isEmpty) return fallback;
    return value;
  }

  void _openExerciseDetail(ExerciseSummary exercise) {
    Navigator.of(
      context,
    ).push(softFadeSlideRoute(WorkoutExerciseDetailScreen(exercise: exercise)));
  }

  Future<void> _startOrResumeSession() async {
    final workoutId = widget.workoutId ?? _workout?.id;
    if (workoutId == null) return;

    setState(() => _isStartingSession = true);
    try {
      final result = await ApiService.startWorkoutSession(workoutId);
      final activeSession = await ApiService.getActiveWorkoutSession();
      final session = activeSession.session;
      if (!mounted) return;
      if (!activeSession.hasActiveSession || session == null) {
        throw Exception(
          result.message ?? 'Unable to start or resume workout session.',
        );
      }

      Navigator.of(context).push(
        softFadeSlideRoute(
          WorkoutSessionDetailScreen(
            sessionId: session.sessionId,
            workoutId: session.workoutId ?? workoutId,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Unable to start workout session. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isStartingSession = false);
      }
    }
  }
}

class _WorkoutCard extends StatelessWidget {
  final String title;
  final String? imageUrl;
  final String primaryLabel;
  final String secondaryLabel;
  final String tertiaryLabel;
  final VoidCallback onTap;

  const _WorkoutCard({
    required this.title,
    required this.imageUrl,
    required this.primaryLabel,
    required this.secondaryLabel,
    required this.tertiaryLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.r16),
          color: AppColors.surface,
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
                      topLeft: Radius.circular(AppRadii.r16),
                      topRight: Radius.circular(AppRadii.r16),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (imageUrl != null)
                          AppNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            cacheWidth: 320,
                            cacheHeight: 180,
                            fallback: Assets.images.workout.workout.svg(
                              fit: BoxFit.cover,
                            ),
                          )
                        else
                          Assets.images.workout.workout.svg(fit: BoxFit.cover),
                        Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [Colors.black54, Colors.transparent],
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
                        child: Assets.images.workout.play.image(
                          width: 20,
                          height: 20,
                          color: AppColors.screenBackground,
                        ),
                      ),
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
                    title,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _InfoPill(
                        asset: Assets.images.workout.duration,
                        label: primaryLabel,
                      ),
                      _InfoPill(
                        asset: Assets.images.workout.human,
                        label: secondaryLabel,
                      ),
                      _InfoPill(
                        asset: Assets.images.workout.calories,
                        label: tertiaryLabel,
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
  final SvgGenImage asset;
  final String label;

  const _InfoPill({required this.asset, required this.label});

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          asset.svg(
            width: 16,
            height: 16,
            colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
          ),
          const SizedBox(width: AppSpacing.xxs),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFFCFD2D8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
