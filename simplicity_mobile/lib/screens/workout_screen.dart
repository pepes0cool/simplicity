import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/models/workout.dart';
import 'package:simplicity_mobile/models/workout_session.dart';
import 'package:simplicity_mobile/screens/exercise_library_screen.dart';
import 'package:simplicity_mobile/screens/workout_ai_history_screen.dart';
import 'package:simplicity_mobile/screens/workout_history_screen.dart';
import 'package:simplicity_mobile/screens/workout_program_detail_screen.dart';
import 'package:simplicity_mobile/screens/workout_session_detail_screen.dart';
import 'package:simplicity_mobile/services/ai_plan_sync_service.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';
import 'package:simplicity_mobile/widgets/workout/workout_builder.dart';

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  static const _screenColor = AppColors.scaffold;
  static const _ctaColor = AppColors.primaryAccent;
  static const _cardRadius = 14.0;
  static const _ctaBarHeight = 74.0;
  static const _compactCtaBarHeight = 118.0;
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _manualWorkoutTitleController =
      TextEditingController(text: 'Custom workout');
  final TextEditingController _manualWorkoutSearchController =
      TextEditingController();
  static const _tiles = [
    _WorkoutListTile(
      title: 'Full Body',
      searchText: 'full body',
      description:
          'A balanced full-body program built to improve strength, stamina, and coordination across every major muscle group.',
      caloriesLabel: '245 kcal',
      durationLabel: '45 min',
      levelLabel: 'Beginner',
      tags: ['Chest', 'Shoulder', 'Back', 'Legs', 'Core'],
    ),
    _WorkoutListTile(
      title: 'Upper Body',
      searchText: 'upper body',
      description:
          'Target your chest, shoulders, back, and arms with a focused split that keeps upper-body volume high and structured.',
      caloriesLabel: '215 kcal',
      durationLabel: '40 min',
      levelLabel: 'Intermediate',
      tags: ['Chest', 'Back', 'Arms', 'Shoulders'],
    ),
    _WorkoutListTile(
      title: 'Lower Body',
      searchText: 'lower body',
      description:
          'Build lower-body power with a leg-focused routine centered around quads, glutes, hamstrings, and balance work.',
      caloriesLabel: '230 kcal',
      durationLabel: '42 min',
      levelLabel: 'Beginner',
      tags: ['Quads', 'Glutes', 'Hamstrings', 'Calves'],
    ),
    _WorkoutListTile(
      title: 'Core & Abs',
      searchText: 'core abs',
      description:
          'A core-dominant session designed to improve trunk stability, abdominal control, and rotational strength.',
      caloriesLabel: '170 kcal',
      durationLabel: '32 min',
      levelLabel: 'Beginner',
      tags: ['Core', 'Abs', 'Obliques'],
    ),
    _WorkoutListTile(
      title: 'Cardio & HIIT',
      searchText: 'cardio hiit',
      description:
          'High-energy intervals to push conditioning, calorie burn, and athletic recovery through short explosive blocks.',
      caloriesLabel: '320 kcal',
      durationLabel: '35 min',
      levelLabel: 'Advance',
      tags: ['Cardio', 'HIIT', 'Endurance'],
    ),
    _WorkoutListTile(
      title: 'Strength\nTraining',
      searchText: 'strength training',
      description:
          'A progressive strength block emphasizing compound lifts, better tension control, and steady overload.',
      caloriesLabel: '260 kcal',
      durationLabel: '48 min',
      levelLabel: 'Intermediate',
      tags: ['Power', 'Strength', 'Compound'],
    ),
    _WorkoutListTile(
      title: 'Mobility &\nStretching',
      searchText: 'mobility stretching',
      description:
          'A recovery-driven session to open tight joints, improve movement quality, and restore range of motion.',
      caloriesLabel: '110 kcal',
      durationLabel: '25 min',
      levelLabel: 'Beginner',
      tags: ['Mobility', 'Stretch', 'Recovery'],
    ),
    _WorkoutListTile(
      title: 'Glutes Focus',
      searchText: 'glutes',
      description:
          'A glute-first program mixing activation and loaded work to shape strength, stability, and hip drive.',
      caloriesLabel: '205 kcal',
      durationLabel: '38 min',
      levelLabel: 'Intermediate',
      tags: ['Glutes', 'Legs', 'Hip drive'],
    ),
    _WorkoutListTile(
      title: 'Arms &\nShoulders',
      searchText: 'arms shoulders',
      description:
          'A focused upper-session for delts, biceps, and triceps with clean volume and time-efficient supersets.',
      caloriesLabel: '190 kcal',
      durationLabel: '35 min',
      levelLabel: 'Intermediate',
      tags: ['Biceps', 'Triceps', 'Shoulders'],
    ),
    _WorkoutListTile(
      title: 'Back & Chest',
      searchText: 'back chest',
      description:
          'A push-pull style program that balances chest pressing with back work for posture, size, and strength.',
      caloriesLabel: '235 kcal',
      durationLabel: '43 min',
      levelLabel: 'Intermediate',
      tags: ['Back', 'Chest', 'Push', 'Pull'],
    ),
  ];

  bool _creating = false;
  List<ExerciseSummary> _exercisePool = const [];
  List<WorkoutSummary> _publicWorkouts = const [];
  List<WorkoutSummary> _myWorkouts = const [];
  bool _isLoadingCatalog = true;
  WorkoutActiveSession? _activeSession;
  _WorkoutCatalogScope _catalogScope = _WorkoutCatalogScope.explore;

  @override
  void initState() {
    super.initState();
    _loadWorkoutCatalog();
    _loadActiveSession();
    _preloadExercises();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _consumePendingAiDraft(),
    );
  }

  @override
  void dispose() {
    _manualWorkoutTitleController.dispose();
    _manualWorkoutSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _screenColor,
      body: ColoredBox(
        color: _screenColor,
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final horizontalPadding = width < 360 ? 14.0 : 18.0;
              final gridSpacing = width < 360 ? 12.0 : 16.0;
              final stackCtaButtons = width < 340;
              final ctaHeight = stackCtaButtons
                  ? _compactCtaBarHeight
                  : _ctaBarHeight;
              final crossAxisCount = width >= 560 ? 3 : 2;
              final cardWidth =
                  (width -
                      (horizontalPadding * 2) -
                      (gridSpacing * (crossAxisCount - 1))) /
                  crossAxisCount;
              final childAspectRatio = cardWidth / (cardWidth * 1.62);

              return Column(
                children: [
                  _buildHeader(horizontalPadding),
                  _buildCatalogScopeSelector(horizontalPadding),
                  SizedBox(height: width < 360 ? 12 : 16),
                  Expanded(
                    child: Stack(
                      children: [
                        _buildCatalogBody(
                          horizontalPadding: horizontalPadding,
                          ctaHeight: ctaHeight,
                          crossAxisCount: crossAxisCount,
                          gridSpacing: gridSpacing,
                          childAspectRatio: childAspectRatio,
                        ),
                        if (_isLoadingCatalog && _activeCatalog.isEmpty)
                          const Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: LinearProgressIndicator(
                              minHeight: 2,
                              color: _ctaColor,
                              backgroundColor: Colors.transparent,
                            ),
                          ),
                        Positioned(
                          left: horizontalPadding,
                          right: horizontalPadding,
                          bottom: 10,
                          child: _buildCtaBar(stackButtons: stackCtaButtons),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(double horizontalPadding) {
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 12, horizontalPadding, 0),
      child: Row(
        children: [
          const SizedBox(width: AppSpacing.xl),
          const Expanded(
            child: Text(
              'WORKOUT LIST',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: _openHistory,
                icon: const Icon(
                  Icons.history_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              IconButton(
                onPressed: _openAiHistory,
                tooltip: 'AI session history',
                icon: const Icon(
                  Icons.insights_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              IconButton(
                onPressed: _openExploreExercises,
                icon: const Icon(
                  Icons.tune_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCatalogScopeSelector(double horizontalPadding) {
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 10, horizontalPadding, 0),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xxs),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(AppRadii.r16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            Expanded(
              child: _buildScopeChip(
                label: 'Explore',
                selected: _catalogScope == _WorkoutCatalogScope.explore,
                onTap: () => setState(
                  () => _catalogScope = _WorkoutCatalogScope.explore,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _buildScopeChip(
                label: 'My Workouts',
                badgeCount: _myWorkouts.length,
                selected: _catalogScope == _WorkoutCatalogScope.mine,
                onTap: () =>
                    setState(() => _catalogScope = _WorkoutCatalogScope.mine),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScopeChip({
    required String label,
    int? badgeCount,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.s10,
        ),
        decoration: BoxDecoration(
          color: selected ? _ctaColor : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : Colors.white70,
              ),
            ),
            if (badgeCount != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: AppSpacing.s2,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.18)
                        : Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : Colors.white70,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCatalogBody({
    required double horizontalPadding,
    required double ctaHeight,
    required int crossAxisCount,
    required double gridSpacing,
    required double childAspectRatio,
  }) {
    if (_catalogScope == _WorkoutCatalogScope.mine &&
        !_isLoadingCatalog &&
        _myWorkouts.isEmpty) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          0,
          horizontalPadding,
          ctaHeight + 28,
        ),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(AppRadii.xxl),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.playlist_add_check_circle_outlined,
                  color: Colors.white54,
                  size: 28,
                ),
                SizedBox(height: AppSpacing.sm),
                Text(
                  'No workouts created yet',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: AppSpacing.s6),
                Text(
                  'Create a workout and it will appear here. From this list you can open it and start a session.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 13,
                    color: Colors.white60,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return GridView.builder(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        0,
        horizontalPadding,
        ctaHeight + 28,
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        mainAxisSpacing: gridSpacing,
        crossAxisSpacing: gridSpacing,
        childAspectRatio: childAspectRatio,
      ),
      itemCount: _catalogLength,
      itemBuilder: (context, index) {
        final tile = _fallbackTileAt(index);
        if (tile != null) {
          return _WorkoutCard(
            title: tile.title,
            imageUrl: _tileImageUrl(tile, index),
            metaLabel: '${tile.durationLabel} · ${tile.caloriesLabel}',
            onTap: () => _openLegacyCategory(tile, index),
          );
        }

        final workout = _workoutAt(index)!;
        return _WorkoutCard(
          title: workout.title,
          imageUrl: ApiService.resolveWorkoutImageUrl(workout.imageUrl),
          metaLabel: '${workout.durationMin} min · ${workout.caloriesBurned} kcal',
          onTap: () => _openWorkout(workout),
        );
      },
    );
  }

  List<WorkoutSummary> get _activeCatalog =>
      _catalogScope == _WorkoutCatalogScope.mine
      ? _myWorkouts
      : _publicWorkouts;

  int get _catalogLength {
    if (_catalogScope == _WorkoutCatalogScope.mine) {
      return _myWorkouts.length;
    }
    return _publicWorkouts.isNotEmpty ? _publicWorkouts.length : _tiles.length;
  }

  WorkoutSummary? _workoutAt(int index) {
    final activeCatalog = _activeCatalog;
    if (index < activeCatalog.length) return activeCatalog[index];
    return null;
  }

  _WorkoutListTile? _fallbackTileAt(int index) {
    if (_catalogScope == _WorkoutCatalogScope.mine) return null;
    if (_publicWorkouts.isNotEmpty) return null;
    return _tiles[index];
  }

  Widget _buildCtaBar({required bool stackButtons}) {
    return Container(
      constraints: BoxConstraints(
        minHeight: stackButtons ? _compactCtaBarHeight : _ctaBarHeight,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: stackButtons ? 10 : 8,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: const Color(0xED17181C),
        borderRadius: BorderRadius.circular(AppRadii.xxxl),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: stackButtons
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildCtaButton(
                  label: 'Add custom',
                  icon: _creating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.add, color: Colors.white, size: 20),
                  onPressed: _creating ? null : _manualCreate,
                  isPrimary: true,
                ),
                const SizedBox(height: AppSpacing.xs),
                _buildCtaButton(
                  label: _hasActiveSession ? 'Resume session' : 'History',
                  icon: const Icon(
                    Icons.history_toggle_off_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  onPressed: _hasActiveSession ? _resumeSession : _openHistory,
                  isPrimary: false,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: _buildCtaButton(
                    label: 'Add custom',
                    icon: _creating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.add, color: Colors.white, size: 20),
                    onPressed: _creating ? null : _manualCreate,
                    isPrimary: true,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: _buildCtaButton(
                    label: _hasActiveSession ? 'Resume session' : 'History',
                    icon: const Icon(
                      Icons.history_toggle_off_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    onPressed: _hasActiveSession
                        ? _resumeSession
                        : _openHistory,
                    isPrimary: false,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildCtaButton({
    required String label,
    required Widget icon,
    required VoidCallback? onPressed,
    required bool isPrimary,
  }) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(46),
        backgroundColor: isPrimary
            ? _ctaColor
            : Colors.white.withValues(alpha: 0.06),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s14,
          vertical: AppSpacing.s10,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.r16),
          side: isPrimary
              ? BorderSide.none
              : BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          icon,
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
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
    );
  }

  Widget _buildSheetSectionHeader({
    required String title,
    required String subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTextStyles.sectionTitle),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          subtitle,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 12,
            color: Colors.white54,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  void _openLegacyCategory(_WorkoutListTile tile, int index) {
    Navigator.of(context).push(
      softFadeSlideRoute(
        WorkoutProgramDetailScreen(
          program: WorkoutProgramViewData(
            title: tile.title.replaceAll('\n', ' '),
            description: tile.description,
            authorName: 'Username',
            heroImageUrl: _tileImageUrl(tile, index),
            categoryQuery: '',
            initialQuery: tile.searchText,
            caloriesLabel: tile.caloriesLabel,
            durationLabel: tile.durationLabel,
            levelLabel: tile.levelLabel,
            tags: tile.tags,
          ),
        ),
      ),
    );
  }

  Future<void> _openWorkout(WorkoutSummary workout) async {
    await Navigator.of(context).push(
      softFadeSlideRoute(
        WorkoutProgramDetailScreen(
          program: WorkoutProgramViewData(
            workoutId: workout.id,
            title: workout.title,
            description: workout.description,
            authorName: _authorLabel(workout.createdBy),
            heroImageUrl: workout.imageUrl,
            categoryQuery: '',
            initialQuery: '',
            caloriesLabel: '${workout.caloriesBurned} kcal',
            durationLabel: '${workout.durationMin} min',
            levelLabel: _prettyLabel(workout.difficulty),
            tags: _buildWorkoutTags(workout),
            likeCount: workout.likeCount,
            dislikeCount: workout.dislikeCount,
          ),
        ),
      ),
    );
    if (!mounted) return;
    await _loadWorkoutCatalog();
    await _loadActiveSession();
  }

  void _openExploreExercises() {
    Navigator.of(context).push(
      softFadeSlideRoute(const ExerciseLibraryScreen(title: 'EXERCISE LIST')),
    );
  }

  bool get _hasActiveSession => _activeSession?.hasActiveSession == true;

  void _openHistory() {
    Navigator.of(
      context,
    ).push(softFadeSlideRoute(const WorkoutHistoryScreen()));
  }

  void _openAiHistory() {
    Navigator.of(
      context,
    ).push(softFadeSlideRoute(const WorkoutAiHistoryScreen()));
  }

  String? _tileImageUrl(_WorkoutListTile tile, int index) {
    final match = _matchExercise(tile.searchText);
    if (match != null) {
      return ApiService.resolveExerciseImageUrl(match.imageUrl);
    }
    if (_exercisePool.isEmpty) return null;
    final fallback = _exercisePool[index % _exercisePool.length];
    return ApiService.resolveExerciseImageUrl(fallback.imageUrl);
  }

  ExerciseSummary? _matchExercise(String searchText) {
    if (_exercisePool.isEmpty) return null;
    final tokens = searchText
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((token) => token.isNotEmpty)
        .toList();

    for (final exercise in _exercisePool) {
      final haystack = [
        exercise.name,
        exercise.category ?? '',
        exercise.equipment ?? '',
        exercise.level ?? '',
      ].join(' ').toLowerCase();
      if (tokens.any(haystack.contains)) {
        return exercise;
      }
    }
    return _exercisePool.firstWhere(
      (exercise) => (exercise.imageUrl ?? '').isNotEmpty,
      orElse: () => _exercisePool.first,
    );
  }

  int _clampInt(int value, int min, int max) {
    if (value < min) return min;
    if (value > max) return max;
    return value;
  }

  Future<void> _preloadExercises() async {
    try {
      final list = await ApiService.fetchExercises(page: 1, limit: 40);
      if (mounted) {
        setState(() => _exercisePool = list);
      }
    } catch (_) {
      // Ignore preview image preload failures. Cards will use the fallback asset.
    }
  }

  Future<void> _loadWorkoutCatalog() async {
    setState(() => _isLoadingCatalog = true);
    try {
      final publicWorkouts = ApiService.getWorkouts(
        page: 1,
        pageSize: 12,
        isPublished: true,
      );
      final myWorkouts = ApiService.getWorkouts(
        page: 1,
        pageSize: 24,
        isPublished: false,
      );
      final results = await Future.wait([publicWorkouts, myWorkouts]);
      if (!mounted) return;
      setState(() {
        _publicWorkouts = results[0];
        _myWorkouts = results[1];
        _isLoadingCatalog = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingCatalog = false);
    }
  }

  Future<void> _loadActiveSession() async {
    try {
      final activeSession = await ApiService.getActiveWorkoutSession();
      if (!mounted) return;
      setState(() => _activeSession = activeSession);
    } catch (_) {
      if (!mounted) return;
      setState(() => _activeSession = null);
    }
  }

  void _resumeSession() {
    final session = _activeSession?.session;
    if (session == null) return;
    Navigator.of(context).push(
      softFadeSlideRoute(
        WorkoutSessionDetailScreen(
          sessionId: session.sessionId,
          workoutId: session.workoutId,
        ),
      ),
    );
  }

  String _authorLabel(int createdBy) {
    if (createdBy <= 0) return 'Simplicity Coach';
    return 'Coach #$createdBy';
  }

  List<String> _buildWorkoutTags(WorkoutSummary workout) {
    final tags = <String>[
      _prettyLabel(workout.category),
      _prettyLabel(workout.difficulty),
      if (workout.published) 'Public',
    ];
    return tags.where((tag) => tag.isNotEmpty).toList();
  }

  String _prettyLabel(String raw) {
    return raw
        .split('_')
        .where((part) => part.isNotEmpty)
        .map(
          (part) =>
              '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  Future<WorkoutDraft?> _promptManualWorkoutDraft({
    WorkoutDraft? initialDraft,
  }) async {
    final titleController = _manualWorkoutTitleController;
    final searchController = _manualWorkoutSearchController;
    titleController.text = initialDraft?.title ?? 'Custom workout';
    searchController.clear();
    final selected = initialDraft == null
        ? <WorkoutExerciseInput>[]
        : initialDraft.exercises
              .map(
                (item) => WorkoutExerciseInput(
                  exercise: item.exercise,
                  sets: item.sets,
                  reps: item.reps,
                ),
              )
              .toList();
    List<int>? selectedImageBytes = initialDraft?.imageBytes == null
        ? null
        : List<int>.from(initialDraft!.imageBytes!);
    String? selectedImageFilename = initialDraft?.imageFilename;
    String? selectedImageFileType = initialDraft?.imageFileType;
    var searchQuery = '';
    var searchResults = List<ExerciseSummary>.from(_exercisePool);
    var isSearchingExercises = false;
    var searchEpoch = 0;
    var modalActive = true;
    Timer? searchDebounce;

    List<ExerciseSummary> filterLoadedExercises(String query) {
      final normalized = query.trim().toLowerCase();
      if (normalized.isEmpty) return _exercisePool;
      return _exercisePool.where((exercise) {
        final haystack = [
          exercise.name,
          exercise.category ?? '',
          exercise.equipment ?? '',
          exercise.level ?? '',
        ].join(' ').toLowerCase();
        return haystack.contains(normalized);
      }).toList();
    }

    final draft = await showModalBottomSheet<WorkoutDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            void addExercise(ExerciseSummary exercise) {
              final exists = selected.any(
                (item) => item.exercise.id == exercise.id,
              );
              if (exists) return;
              setModalState(() {
                selected.add(WorkoutExerciseInput(exercise: exercise));
              });
            }

            void removeExerciseById(String id) {
              setModalState(() {
                selected.removeWhere((item) => item.exercise.id == id);
              });
            }

            void submit() {
              if (selected.isEmpty) return;
              searchDebounce?.cancel();
              final title = titleController.text.trim().isEmpty
                  ? 'Custom workout'
                  : titleController.text.trim();
              Navigator.pop(
                context,
                WorkoutDraft(
                  title: title,
                  exercises: List<WorkoutExerciseInput>.from(selected),
                  imageBytes: selectedImageBytes == null
                      ? null
                      : List<int>.from(selectedImageBytes!),
                  imageFilename: selectedImageFilename,
                  imageFileType: selectedImageFileType,
                ),
              );
            }

            void scheduleExerciseSearch(String value) {
              final normalized = value.trim();
              searchDebounce?.cancel();
              final epoch = ++searchEpoch;

              setModalState(() {
                searchQuery = value;
                if (normalized.isEmpty) {
                  searchResults = _exercisePool;
                  isSearchingExercises = false;
                } else {
                  searchResults = filterLoadedExercises(normalized);
                  isSearchingExercises = true;
                }
              });

              if (normalized.isEmpty) return;

              searchDebounce = Timer(
                const Duration(milliseconds: 350),
                () async {
                  try {
                    final results = await ApiService.searchExercises(
                      category: '',
                      query: normalized,
                      limit: 50,
                    );
                    if (!modalActive || epoch != searchEpoch) return;
                    setModalState(() {
                      searchResults = results;
                      isSearchingExercises = false;
                    });
                  } catch (_) {
                    if (!modalActive || epoch != searchEpoch) return;
                    setModalState(() {
                      searchResults = filterLoadedExercises(normalized);
                      isSearchingExercises = false;
                    });
                  }
                },
              );
            }

            Future<void> pickWorkoutImage() async {
              final picked = await _imagePicker.pickImage(
                source: ImageSource.gallery,
                imageQuality: 88,
                maxWidth: 1800,
              );
              if (picked == null) return;

              final rawBytes = await picked.readAsBytes();
              if (rawBytes.isEmpty) return;

              final payload = _prepareWorkoutImageUploadPayload(
                rawName: picked.name,
                rawBytes: rawBytes,
              );
              setModalState(() {
                selectedImageBytes = payload.bytes;
                selectedImageFilename = payload.filename;
                selectedImageFileType = payload.fileType;
              });
            }

            final filteredExercises = searchQuery.trim().isEmpty
                ? _exercisePool
                : searchResults;

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.94,
                minChildSize: 0.68,
                maxChildSize: 0.97,
                builder: (context, controller) {
                  final bottomPadding = MediaQuery.of(context).padding.bottom;
                  return Container(
                    decoration: const BoxDecoration(
                      color: AppColors.sheetBackground,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(AppRadii.r30),
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 44,
                          height: 4,
                          margin: const EdgeInsets.only(top: 10, bottom: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                          child: Row(
                            children: [
                              IconButton(
                                onPressed: () {
                                  searchDebounce?.cancel();
                                  Navigator.pop(context);
                                },
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'ADD WORKOUT',
                                      style: TextStyle(
                                        fontFamily: 'Barlow',
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(height: AppSpacing.s2),
                                    Text(
                                      'Design the workout and keep the exercise mapping intact.',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Barlow',
                                        fontSize: 12,
                                        color: Colors.white54,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              FilledButton(
                                onPressed: selected.isEmpty ? null : submit,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  disabledBackgroundColor: Colors.white12,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: AppSpacing.sm,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.xl,
                                    ),
                                  ),
                                ),
                                child: const Text(
                                  'Done',
                                  style: TextStyle(
                                    fontFamily: 'Barlow',
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView(
                            controller: controller,
                            padding: EdgeInsets.fromLTRB(
                              16,
                              8,
                              16,
                              24 + bottomPadding,
                            ),
                            children: [
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceAlt,
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.r22,
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.06),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Workout name',
                                      style: TextStyle(
                                        fontFamily: 'Barlow',
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.s10),
                                    TextField(
                                      controller: titleController,
                                      style: const TextStyle(
                                        fontFamily: 'Barlow',
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: 'Type a title',
                                        hintStyle: const TextStyle(
                                          fontFamily: 'Barlow',
                                          color: Colors.white38,
                                        ),
                                        prefixIcon: const Icon(
                                          Icons.edit_outlined,
                                          color: Colors.white54,
                                          size: 18,
                                        ),
                                        filled: true,
                                        fillColor: AppColors.controlFill,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.s14,
                                              vertical: AppSpacing.s14,
                                            ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          borderSide: BorderSide(
                                            color: Colors.white.withValues(
                                              alpha: 0.08,
                                            ),
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          borderSide: BorderSide(
                                            color: Colors.white.withValues(
                                              alpha: 0.08,
                                            ),
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          borderSide: const BorderSide(
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              _buildSheetSectionHeader(
                                title: 'Cover image',
                                subtitle:
                                    'Optional. Add a hero image for this workout.',
                              ),
                              const SizedBox(height: AppSpacing.s10),
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.s14),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceAlt,
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.r22,
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.06),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (selectedImageBytes != null)
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          AppRadii.r16,
                                        ),
                                        child: AspectRatio(
                                          aspectRatio: 16 / 10,
                                          child: Image.memory(
                                            Uint8List.fromList(
                                              selectedImageBytes!,
                                            ),
                                            fit: BoxFit.cover,
                                            filterQuality: FilterQuality.medium,
                                            gaplessPlayback: true,
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.s14,
                                          vertical: AppSpacing.s18,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.controlFill,
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withValues(
                                              alpha: 0.08,
                                            ),
                                          ),
                                        ),
                                        child: const Row(
                                          children: [
                                            Icon(
                                              Icons.image_outlined,
                                              color: Colors.white54,
                                            ),
                                            SizedBox(width: AppSpacing.sm),
                                            Expanded(
                                              child: Text(
                                                'No cover selected. A default workout image will be used.',
                                                style: TextStyle(
                                                  fontFamily: 'Barlow',
                                                  color: Colors.white54,
                                                  height: 1.35,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: pickWorkoutImage,
                                            style: OutlinedButton.styleFrom(
                                              side: BorderSide(
                                                color: Colors.white.withValues(
                                                  alpha: 0.12,
                                                ),
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: AppSpacing.sm,
                                                  ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      AppRadii.xl,
                                                    ),
                                              ),
                                            ),
                                            icon: const Icon(
                                              Icons.photo_library_outlined,
                                              color: Colors.white,
                                              size: 18,
                                            ),
                                            label: Text(
                                              selectedImageBytes == null
                                                  ? 'Choose image'
                                                  : 'Change image',
                                              style: const TextStyle(
                                                fontFamily: 'Barlow',
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (selectedImageBytes != null) ...[
                                          const SizedBox(width: AppSpacing.s10),
                                          TextButton(
                                            onPressed: () {
                                              setModalState(() {
                                                selectedImageBytes = null;
                                                selectedImageFilename = null;
                                                selectedImageFileType = null;
                                              });
                                            },
                                            child: const Text(
                                              'Remove',
                                              style: TextStyle(
                                                fontFamily: 'Barlow',
                                                color: Colors.white70,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpacing.s18),
                              _buildSheetSectionHeader(
                                title: 'Selected exercises',
                                subtitle: selected.isEmpty
                                    ? 'Pick exercises from the library below.'
                                    : '${selected.length} exercise${selected.length == 1 ? '' : 's'} in this workout',
                              ),
                              const SizedBox(height: AppSpacing.s10),
                              if (selected.isEmpty)
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.s18),
                                  decoration: BoxDecoration(
                                    color: AppColors.card,
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.r18,
                                    ),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.06,
                                      ),
                                    ),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(
                                        Icons.playlist_add_rounded,
                                        color: Colors.white54,
                                      ),
                                      SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          'No exercise selected yet. Add from the library to build your workout.',
                                          style: TextStyle(
                                            fontFamily: 'Barlow',
                                            color: Colors.white54,
                                            height: 1.35,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                ...selected.map(
                                  (item) => SelectedExerciseCard(
                                    name: item.exercise.name,
                                    sets: item.sets,
                                    reps: item.reps,
                                    onRemove: () =>
                                        removeExerciseById(item.exercise.id),
                                    onSetsDown: () => setModalState(() {
                                      item.sets = _clampInt(
                                        item.sets - 1,
                                        1,
                                        12,
                                      );
                                    }),
                                    onSetsUp: () => setModalState(() {
                                      item.sets = _clampInt(
                                        item.sets + 1,
                                        1,
                                        12,
                                      );
                                    }),
                                    onRepsDown: () => setModalState(() {
                                      item.reps = _clampInt(
                                        item.reps - 1,
                                        1,
                                        50,
                                      );
                                    }),
                                    onRepsUp: () => setModalState(() {
                                      item.reps = _clampInt(
                                        item.reps + 1,
                                        1,
                                        50,
                                      );
                                    }),
                                  ),
                                ),
                              const SizedBox(height: AppSpacing.s18),
                              _buildSheetSectionHeader(
                                title: 'Exercise library',
                                subtitle: isSearchingExercises
                                    ? 'Searching exercises...'
                                    : searchQuery.trim().isEmpty
                                    ? 'Tap an exercise to add it. Existing data flow stays unchanged.'
                                    : '${filteredExercises.length} result${filteredExercises.length == 1 ? '' : 's'}',
                              ),
                              const SizedBox(height: AppSpacing.s10),
                              TextField(
                                controller: searchController,
                                onChanged: scheduleExerciseSearch,
                                style: const TextStyle(
                                  fontFamily: 'Barlow',
                                  color: Colors.white,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Search name, category, equipment',
                                  hintStyle: const TextStyle(
                                    fontFamily: 'Barlow',
                                    color: Colors.white38,
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.search_rounded,
                                    color: Colors.white54,
                                  ),
                                  suffixIcon: searchQuery.isEmpty
                                      ? null
                                      : IconButton(
                                          onPressed: () {
                                            searchController.clear();
                                            scheduleExerciseSearch('');
                                          },
                                          icon: const Icon(
                                            Icons.close,
                                            color: Colors.white54,
                                            size: 18,
                                          ),
                                        ),
                                  filled: true,
                                  fillColor: AppColors.surfaceAlt,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.s14,
                                    vertical: AppSpacing.s14,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.r16,
                                    ),
                                    borderSide: BorderSide(
                                      color: Colors.white.withValues(
                                        alpha: 0.06,
                                      ),
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.r16,
                                    ),
                                    borderSide: BorderSide(
                                      color: Colors.white.withValues(
                                        alpha: 0.06,
                                      ),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.r16,
                                    ),
                                    borderSide: const BorderSide(
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Container(
                                decoration: BoxDecoration(
                                  color: AppColors.card,
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.xxl,
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.06),
                                  ),
                                ),
                                child: filteredExercises.isEmpty
                                    ? isSearchingExercises
                                          ? const Padding(
                                              padding: EdgeInsets.all(
                                                AppSpacing.s18,
                                              ),
                                              child: Center(
                                                child: SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color:
                                                            AppColors.primary,
                                                      ),
                                                ),
                                              ),
                                            )
                                          : const Padding(
                                              padding: EdgeInsets.all(
                                                AppSpacing.s18,
                                              ),
                                              child: Text(
                                                'No exercises match this search.',
                                                style: TextStyle(
                                                  fontFamily: 'Barlow',
                                                  color: Colors.white54,
                                                ),
                                              ),
                                            )
                                    : Column(
                                        children: filteredExercises
                                            .asMap()
                                            .entries
                                            .map((entry) {
                                              final exercise = entry.value;
                                              final isSelected = selected.any(
                                                (item) =>
                                                    item.exercise.id ==
                                                    exercise.id,
                                              );
                                              return _ExerciseLibraryTile(
                                                exercise: exercise,
                                                isSelected: isSelected,
                                                showDivider:
                                                    entry.key !=
                                                    filteredExercises.length -
                                                        1,
                                                onTap: () {
                                                  if (isSelected) {
                                                    removeExerciseById(
                                                      exercise.id,
                                                    );
                                                  } else {
                                                    addExercise(exercise);
                                                  }
                                                },
                                              );
                                            })
                                            .toList(),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
    modalActive = false;
    searchDebounce?.cancel();
    return draft;
  }

  Future<void> _manualCreate() async {
    if (_exercisePool.isEmpty) {
      await _preloadExercises();
    }
    if (_exercisePool.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No exercises available. Check connection.'),
          ),
        );
      }
      return;
    }

    final draft = await _promptManualWorkoutDraft();
    if (!mounted || draft == null || draft.exercises.isEmpty) return;
    await _createWorkoutFromDraft(draft);
  }

  Future<void> _consumePendingAiDraft() async {
    final draft = AiPlanSyncService.takePendingWorkoutDraft();
    if (draft == null || !mounted) return;
    if (_exercisePool.isEmpty) {
      await _preloadExercises();
    }
    if (!mounted) return;
    final resolved = await _promptManualWorkoutDraft(initialDraft: draft);
    if (!mounted || resolved == null || resolved.exercises.isEmpty) return;
    await _createWorkoutFromDraft(resolved);
  }

  /// Estimates workout duration in minutes based on sets × (reps + rest) per exercise.
  /// Formula: each exercise ≈ sets × (45 s work + restSeconds warm-up padding).
  static int _estimateDurationMin(List<WorkoutExerciseInput> inputs) {
    if (inputs.isEmpty) return 30;
    // Per-set estimate: ~45 s work + 60 s rest → 105 s → ≈1.75 min per set
    const secondsPerSet = 105;
    final totalSeconds = inputs.fold<int>(
      0,
      (sum, input) => sum + input.sets * secondsPerSet,
    );
    // Add 3 min warm-up + 2 min cool-down
    final estimated = (totalSeconds / 60).ceil() + 5;
    // Clamp to a sane range [15, 120]
    return estimated.clamp(15, 120);
  }

  /// Estimates calorie burn using a rough MET value × avg body weight (70 kg).
  /// Strength training MET ≈ 3.5. Formula: MET × weight × hours.
  static int _estimateCaloriesBurned(List<WorkoutExerciseInput> inputs) {
    final durationHours = _estimateDurationMin(inputs) / 60.0;
    const met = 3.5;
    const weightKg = 70.0;
    final kcal = (met * weightKg * durationHours).round();
    return kcal.clamp(80, 900);
  }

  Future<void> _createWorkoutFromDraft(WorkoutDraft draft) async {
    setState(() => _creating = true);
    final exercises = draft.exercises.asMap().entries.map((entry) {
      return entry.value.toPayload(entry.key + 1);
    }).toList();
    final computedDuration = _estimateDurationMin(draft.exercises);
    final computedCalories = _estimateCaloriesBurned(draft.exercises);
    try {
      String? workoutImageUrl;
      final draftImageBytes = draft.imageBytes;
      if (draftImageBytes != null && draftImageBytes.isNotEmpty) {
        final upload = await ApiService.requestUploadUrl(
          filename:
              draft.imageFilename ??
              'workout_${DateTime.now().millisecondsSinceEpoch}.jpg',
          fileType: draft.imageFileType ?? 'image/jpeg',
          uploadType: 'workout',
        );
        await ApiService.uploadBinary(
          uploadUrl: upload.uploadUrl,
          bytes: draftImageBytes,
          fileType: draft.imageFileType ?? 'image/jpeg',
        );
        workoutImageUrl = upload.publicUrl;
      }

      final createdWorkout = await ApiService.createWorkout(
        title: draft.title,
        description: 'Built from your library',
        difficulty: 'BEGINNER',
        category: 'STRENGTH',
        durationMin: computedDuration,
        caloriesBurned: computedCalories,
        exercises: exercises,
        imageUrl: workoutImageUrl,
      );
      if (!mounted) return;
      final created = CreatedWorkout(
        title: draft.title,
        createdAt: DateTime.now(),
        exercises: draft.exercises
            .map((item) => item.toCreatedExercise())
            .toList(),
      );
      await _showCreatedWorkoutSummary(created);
      if (!mounted) return;
      await _loadWorkoutCatalog();
      if (!mounted) return;
      setState(() => _catalogScope = _WorkoutCatalogScope.mine);
      await _openWorkout(createdWorkout);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Workout created!')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyWorkoutImageErrorMessage(e))),
      );
    } finally {
      if (mounted) {
        setState(() => _creating = false);
      }
    }
  }

  ({List<int> bytes, String filename, String fileType})
  _prepareWorkoutImageUploadPayload({
    required String rawName,
    required List<int> rawBytes,
  }) {
    final decoded = img.decodeImage(Uint8List.fromList(rawBytes));
    if (decoded == null) {
      final filename = _normalizedWorkoutUploadFileName(rawName);
      return (
        bytes: rawBytes,
        filename: filename,
        fileType: ApiService.guessImageMimeType(filename),
      );
    }

    final normalized = img.bakeOrientation(decoded);
    final filename = 'workout_${DateTime.now().millisecondsSinceEpoch}.jpg';
    return (
      bytes: img.encodeJpg(normalized, quality: 88),
      filename: filename,
      fileType: 'image/jpeg',
    );
  }

  String _normalizedWorkoutUploadFileName(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      return 'workout_${DateTime.now().millisecondsSinceEpoch}.jpg';
    }
    if (trimmed.contains('.')) {
      return trimmed;
    }
    return '$trimmed.jpg';
  }

  String _friendlyWorkoutImageErrorMessage(Object error) {
    if (error is ApiException) {
      return error.message;
    }
    return 'Unable to save the workout right now.';
  }

  Future<void> _showCreatedWorkoutSummary(CreatedWorkout workout) async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.r16)),
      ),
      builder: (context) {
        final maxHeight = MediaQuery.of(context).size.height * 0.75;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Workout created',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s6),
                  Text(
                    workout.title,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: workout.exercises.isEmpty
                            ? const Text(
                                'Exercises not available.',
                                style: TextStyle(
                                  fontFamily: 'Barlow',
                                  color: Colors.white54,
                                ),
                              )
                            : Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: workout.exercises
                                    .map(
                                      (exercise) => ExerciseChip(
                                        label: exercise.summaryLabel,
                                      ),
                                    )
                                    .toList(),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadii.md),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Done',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WorkoutListTile {
  final String title;
  final String searchText;
  final String description;
  final String caloriesLabel;
  final String durationLabel;
  final String levelLabel;
  final List<String> tags;

  const _WorkoutListTile({
    required this.title,
    required this.searchText,
    required this.description,
    required this.caloriesLabel,
    required this.durationLabel,
    required this.levelLabel,
    this.tags = const [],
  });
}

enum _WorkoutCatalogScope { explore, mine }

class _WorkoutCard extends StatelessWidget {
  final String title;
  final String? imageUrl;
  final String metaLabel;
  final VoidCallback onTap;

  const _WorkoutCard({
    required this.title,
    required this.imageUrl,
    required this.metaLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width < 360 ? 14.0 : 18.0;
    final gridSpacing = width < 360 ? 12.0 : 16.0;
    final crossAxisCount = width >= 560 ? 3 : 2;
    final cardWidth =
        (width -
            (horizontalPadding * 2) -
            (gridSpacing * (crossAxisCount - 1))) /
        crossAxisCount;
    final cardHeight = cardWidth * 1.62;
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_WorkoutScreenState._cardRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFF0F0F0), Color(0xFF919191)],
                ),
              ),
              child: AppNetworkImage(
                imageUrl: imageUrl,
                cacheWidth: cardWidth,
                cacheHeight: cardHeight,
                fallback: Image.asset(
                  'assets/images/workout_list.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    Color(0xB3121213),
                  ],
                  stops: [0.0, 0.58, 1.0],
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          metaLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 2),
                    child: Icon(
                      Icons.arrow_forward,
                      color: Colors.white,
                      size: 20,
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

class _ExerciseLibraryTile extends StatelessWidget {
  final ExerciseSummary exercise;
  final bool isSelected;
  final bool showDivider;
  final VoidCallback onTap;

  const _ExerciseLibraryTile({
    required this.exercise,
    required this.isSelected,
    required this.showDivider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final meta = [
      if ((exercise.category ?? '').isNotEmpty) exercise.category!,
      if ((exercise.level ?? '').isNotEmpty) exercise.level!,
      if ((exercise.equipment ?? '').isNotEmpty) exercise.equipment!,
    ];

    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadii.xxl),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s14,
                vertical: AppSpacing.s14,
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary.withValues(alpha: 0.16)
                          : Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(AppRadii.xl),
                    ),
                    child: Icon(
                      isSelected
                          ? Icons.check_rounded
                          : Icons.fitness_center_rounded,
                      size: 18,
                      color: isSelected
                          ? const Color(0xFFFF4F6C)
                          : Colors.white70,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exercise.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: Colors.white,
                          ),
                        ),
                        if (meta.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.s6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: meta
                                .map(
                                  (label) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.xs,
                                      vertical: AppSpacing.xxs,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.05,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        AppRadii.pill,
                                      ),
                                    ),
                                    child: Text(
                                      label,
                                      style: const TextStyle(
                                        fontFamily: 'Barlow',
                                        fontSize: 11,
                                        color: Colors.white60,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s10),
                  Icon(
                    isSelected
                        ? Icons.remove_circle_outline_rounded
                        : Icons.add_circle_outline_rounded,
                    color: isSelected
                        ? Colors.white70
                        : const Color(0xFFFF4F6C),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            thickness: 1,
            color: Colors.white.withValues(alpha: 0.05),
          ),
      ],
    );
  }
}
