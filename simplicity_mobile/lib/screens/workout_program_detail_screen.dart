import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/models/workout.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/screens/workout_detail_screen.dart';
import 'package:simplicity_mobile/screens/workout_exercise_detail_screen.dart';
import 'package:simplicity_mobile/screens/workout_session_detail_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/utils/delete_confirmation_copy.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/app_bottom_nav.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';
import 'package:simplicity_mobile/widgets/workout/exercise_list_tile.dart';
import 'package:simplicity_mobile/widgets/workout/sort_by_sheet.dart';

class WorkoutProgramViewData {
  final int? workoutId;
  final String title;
  final String description;
  final String authorName;
  final String? heroImageUrl;
  final String categoryQuery;
  final String initialQuery;
  final String caloriesLabel;
  final String durationLabel;
  final String levelLabel;
  final List<String> tags;
  final int likeCount;
  final int dislikeCount;

  const WorkoutProgramViewData({
    this.workoutId,
    required this.title,
    required this.description,
    required this.authorName,
    required this.heroImageUrl,
    required this.categoryQuery,
    required this.initialQuery,
    required this.caloriesLabel,
    required this.durationLabel,
    required this.levelLabel,
    this.tags = const [],
    this.likeCount = 0,
    this.dislikeCount = 0,
  });
}

class WorkoutProgramDetailScreen extends StatefulWidget {
  final WorkoutProgramViewData program;

  const WorkoutProgramDetailScreen({super.key, required this.program});

  @override
  State<WorkoutProgramDetailScreen> createState() =>
      _WorkoutProgramDetailScreenState();
}

class _WorkoutProgramDetailScreenState
    extends State<WorkoutProgramDetailScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  Timer? _searchDebounce;
  List<_ProgramExerciseEntry> _exerciseEntries = const [];
  WorkoutDetail? _workoutDetail;
  bool _isLoading = true;
  bool _isStartingSession = false;
  bool _isUpdatingImage = false;
  bool _isDeletingWorkout = false;
  String? _errorMessage;
  WorkoutExerciseFilters _filters = const WorkoutExerciseFilters();
  final Set<int> _removingExerciseIds = <int>{};
  int _requestEpoch = 0;
  int? _currentUserId;

  bool get _usesBackendWorkout => widget.program.workoutId != null;

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.program.initialQuery;
    _loadViewerProfile();
    _loadProgram();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProgram({String? query}) async {
    if (_usesBackendWorkout) {
      await _fetchWorkoutDetail();
      return;
    }
    await _fetchLegacyExercises(query: query ?? _searchController.text.trim());
  }

  Future<void> _loadViewerProfile() async {
    try {
      final SignupData? profile = await ApiService.fetchUserProfile();
      if (!mounted) return;
      setState(() {
        _currentUserId = profile?.id;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _currentUserId = ApiService.cachedUserProfile?.id;
      });
    }
  }

  Future<void> _fetchWorkoutDetail() async {
    final workoutId = widget.program.workoutId;
    if (workoutId == null) return;

    final requestEpoch = ++_requestEpoch;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final workout = await ApiService.getWorkoutDetail(workoutId);
      if (!mounted || requestEpoch != _requestEpoch) return;
      setState(() {
        _workoutDetail = workout;
        _exerciseEntries = workout.exercises
            .map(
              (exercise) => _ProgramExerciseEntry(
                summary: exercise.toExerciseSummary(
                  workoutDifficulty: workout.difficulty,
                  workoutCategory: workout.category,
                ),
                workoutExercise: exercise,
              ),
            )
            .toList();
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || requestEpoch != _requestEpoch) return;
      setState(() {
        _errorMessage = friendlyErrorMessage(
          error,
          fallback: 'Unable to load workout. Please try again.',
        );
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchLegacyExercises({String query = ''}) async {
    final requestEpoch = ++_requestEpoch;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final normalizedQuery = query.trim();
      final exercises = await ApiService.searchExercises(
        category: widget.program.categoryQuery.trim(),
        query: _isProgramDefaultSearch(normalizedQuery) ? '' : normalizedQuery,
      );
      if (!mounted || requestEpoch != _requestEpoch) return;
      setState(() {
        _exerciseEntries = exercises
            .map((exercise) => _ProgramExerciseEntry(summary: exercise))
            .toList();
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || requestEpoch != _requestEpoch) return;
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
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (_usesBackendWorkout) {
        if (mounted) {
          setState(() {});
        }
        return;
      }
      _fetchLegacyExercises(query: value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final heroImageUrl = _usesBackendWorkout
        ? ApiService.resolveWorkoutImageUrl(
            _workoutDetail?.imageUrl ?? widget.program.heroImageUrl,
          )
        : ApiService.resolveImageUrl(widget.program.heroImageUrl);
    final heroWidth = MediaQuery.sizeOf(context).width - 32;
    final heroHeight = heroWidth * (10 / 16);
    final visibleExercises = _visibleExercises;

    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: _buildHeader(),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.r18),
                      child: AspectRatio(
                        aspectRatio: 16 / 10,
                        child: AppNetworkImage(
                          imageUrl: heroImageUrl,
                          cacheWidth: heroWidth,
                          cacheHeight: heroHeight,
                          fallback: Image.asset(
                            'assets/images/workout_list.png',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                    if (_canManageWorkout)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FilledButton.icon(
                              onPressed: _isUpdatingImage || _isDeletingWorkout
                                  ? null
                                  : _changeWorkoutImage,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xCC111315),
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: const Color(
                                  0x99111315,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: AppSpacing.s10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.pill,
                                  ),
                                ),
                              ),
                              icon: _isUpdatingImage
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.photo_camera_outlined,
                                      size: 16,
                                    ),
                              label: Text(
                                _isUpdatingImage
                                    ? 'Updating...'
                                    : 'Change image',
                                style: const TextStyle(
                                  fontFamily: 'Barlow',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            FilledButton(
                              onPressed: _isUpdatingImage || _isDeletingWorkout
                                  ? null
                                  : _deleteWorkout,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xCC111315),
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: const Color(
                                  0x99111315,
                                ),
                                minimumSize: const Size(42, 38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.pill,
                                  ),
                                ),
                              ),
                              child: _isDeletingWorkout
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 16,
                                    ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: _buildProgramIntro(),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: _buildProgramStats(),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _currentTags
                      .map((tag) => _TagChip(label: tag))
                      .toList(),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: _buildSearchRow(),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                child: const Text(
                  'EXERCISE LIST',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            _buildExerciseSliver(visibleExercises),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
          ],
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed:
                    _isLoading || _errorMessage != null || _isStartingSession
                    ? null
                    : (_usesBackendWorkout
                          ? _startOrResumeSession
                          : _openWorkoutDetail),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.lg),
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
                    : Text(
                        _usesBackendWorkout
                            ? 'Start workout session'
                            : 'Open workout details',
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
              ),
            ),
          ),
          AppBottomNav(
            currentIndex: 1,
            onChanged: (index) {
              DashboardScreen.switchToExistingTab(context, index);
            },
          ),
        ],
      ),
    );
  }

  List<_ProgramExerciseEntry> get _visibleExercises {
    final query = _searchController.text.trim().toLowerCase();
    final isDefaultProgramSearch = _isProgramDefaultSearch(query);
    final programTags = widget.program.tags
        .map((tag) => tag.trim().toLowerCase())
        .where((tag) => tag.isNotEmpty)
        .toList(growable: false);

    return _exerciseEntries.where((entry) {
      final haystack = [
        entry.summary.name,
        entry.summary.category ?? '',
        entry.summary.equipment ?? '',
        entry.summary.level ?? '',
      ].join(' ').toLowerCase();
      final matchesQuery =
          query.isEmpty ||
          haystack.contains(query) ||
          (isDefaultProgramSearch &&
              (programTags.isEmpty || programTags.any(haystack.contains)));
      return matchesQuery && _matchesFilters(entry.summary);
    }).toList();
  }

  bool _isProgramDefaultSearch(String query) {
    final normalizedQuery = query.trim().toLowerCase();
    final normalizedInitialQuery = widget.program.initialQuery
        .trim()
        .toLowerCase();
    return !_usesBackendWorkout &&
        normalizedQuery.isNotEmpty &&
        normalizedQuery == normalizedInitialQuery;
  }

  bool _matchesFilters(ExerciseSummary exercise) {
    final difficultyFilter = _filters.difficulty?.toLowerCase();
    final exerciseDifficulty = (exercise.level ?? '').toLowerCase();
    final matchesDifficulty =
        difficultyFilter == null || exerciseDifficulty == difficultyFilter;

    final matchesCategory =
        _filters.categories.isEmpty ||
        _filters.categories.any((category) {
          final normalized = category.toLowerCase();
          return (exercise.category ?? '').toLowerCase().contains(normalized) ||
              (exercise.equipment ?? '').toLowerCase().contains(normalized) ||
              exercise.name.toLowerCase().contains(normalized);
        });

    return matchesDifficulty && matchesCategory;
  }

  String get _title => _workoutDetail?.title ?? widget.program.title;

  String get _description =>
      _workoutDetail?.description ?? widget.program.description;

  String get _authorName {
    if (_workoutDetail != null) {
      final createdBy = _workoutDetail!.createdBy;
      return createdBy > 0 ? 'Coach #$createdBy' : widget.program.authorName;
    }
    return widget.program.authorName;
  }

  /// Estimates workout duration in minutes dynamically based on actual exercises in the workout.
  static int _dynamicDurationMin(WorkoutDetail? detail) {
    if (detail == null || detail.exercises.isEmpty) return 30;
    // Each exercise ≈ sets × (45s work + restSeconds/warm-up)
    var totalSeconds = 0;
    for (final ex in detail.exercises) {
      final rest = ex.restSeconds > 0 ? ex.restSeconds : 60;
      totalSeconds += ex.sets * (45 + rest);
    }
    final estimated = (totalSeconds / 60).ceil() + 5;
    return estimated.clamp(15, 120);
  }

  /// Estimates calorie burn dynamically based on actual exercises.
  static int _dynamicCaloriesBurned(WorkoutDetail? detail) {
    final durationHours = _dynamicDurationMin(detail) / 60.0;
    const met = 3.5;
    const weightKg = 70.0;
    final kcal = (met * weightKg * durationHours).round();
    return kcal.clamp(80, 900);
  }

  String get _caloriesLabel {
    final workout = _workoutDetail;
    if (workout == null) return widget.program.caloriesLabel;
    final kcal = _dynamicCaloriesBurned(workout);
    return '$kcal kcal';
  }

  String get _durationLabel {
    final workout = _workoutDetail;
    if (workout == null) return widget.program.durationLabel;
    final mins = _dynamicDurationMin(workout);
    return '$mins min';
  }

  String get _levelLabel {
    final workout = _workoutDetail;
    if (workout == null) return widget.program.levelLabel;
    return _prettyLabel(workout.difficulty);
  }

  List<String> get _currentTags {
    final workout = _workoutDetail;
    if (workout == null) return widget.program.tags;

    final tags = <String>[
      _prettyLabel(workout.category),
      _prettyLabel(workout.difficulty),
      '${workout.exercises.length} exercises',
      if (workout.published) 'Public',
    ];
    return tags.where((tag) => tag.trim().isNotEmpty).toList();
  }

  int get _likeCount => _workoutDetail?.likeCount ?? widget.program.likeCount;

  int get _dislikeCount =>
      _workoutDetail?.dislikeCount ?? widget.program.dislikeCount;

  Widget _buildHeader() {
    return Row(
      children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          behavior: HitTestBehavior.opaque,
          child: const Padding(
            padding: EdgeInsets.all(AppSpacing.xs),
            child: Icon(
              Icons.arrow_back_ios_new,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            _title.toUpperCase(),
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
        SizedBox(width: _canManageWorkout ? 96 : AppSpacing.xxl),
      ],
    );
  }

  Widget _buildProgramIntro() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _title.toUpperCase(),
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: AppSpacing.s10),
        Text(
          _description,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 13,
            height: 1.5,
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.10),
                image: const DecorationImage(
                  image: AssetImage('assets/images/avatar.png'),
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s10),
            Expanded(
              child: Text(
                _authorName,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: Colors.white,
                ),
              ),
            ),
            _SocialStat(
              icon: Icons.thumb_up_alt_outlined,
              value: _likeCount.toString(),
            ),
            const SizedBox(width: AppSpacing.s10),
            _SocialStat(
              icon: Icons.thumb_down_alt_outlined,
              value: _dislikeCount.toString(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProgramStats() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ABOUT THE PROGRAM',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _ProgramStatCard(
                icon: Icons.local_fire_department_outlined,
                value: _caloriesLabel,
                label: 'Calories Burn',
              ),
            ),
            const SizedBox(width: AppSpacing.s10),
            Expanded(
              child: _ProgramStatCard(
                icon: Icons.watch_later_outlined,
                value: _durationLabel,
                label: 'Workout Time',
              ),
            ),
            const SizedBox(width: AppSpacing.s10),
            Expanded(
              child: _ProgramStatCard(
                icon: Icons.workspace_premium_outlined,
                value: _levelLabel,
                label: 'Level',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSearchRow() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(color: const Color(0xFF31353A)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              children: [
                const Icon(Icons.search, color: Colors.white70),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      cursorHeight: 16,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 14,
                        color: Colors.white,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Search...',
                        hintStyle: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 14,
                          color: Color(0xFF8C9198),
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        isCollapsed: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.s10),
        GestureDetector(
          onTap: _openFilterSheet,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(color: const Color(0xFF31353A)),
            ),
            child: const Icon(
              Icons.tune_rounded,
              color: Colors.white70,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExerciseSliver(List<_ProgramExerciseEntry> visibleExercises) {
    if (_isLoading) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }
    if (_errorMessage != null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            child: Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 14,
                color: Colors.white70,
              ),
            ),
          ),
        ),
      );
    }
    if (visibleExercises.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Text(
            'No exercises found',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              color: Colors.white70,
            ),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      sliver: SliverList.separated(
        itemCount: visibleExercises.length,
        separatorBuilder: (context, index) =>
            const SizedBox(height: AppSpacing.s10),
        itemBuilder: (context, index) {
          final entry = visibleExercises[index];
          final workoutExercise = entry.workoutExercise;
          final canRemoveExercise =
              _usesBackendWorkout &&
              _canManageWorkout &&
              workoutExercise != null &&
              (_workoutDetail?.exercises.length ?? 0) > 1;
          final isRemoving =
              workoutExercise != null &&
              _removingExerciseIds.contains(workoutExercise.workoutExerciseId);
          return ExerciseListTile(
            exercise: entry.summary,
            subtitle:
                workoutExercise?.equipment ??
                entry.summary.category ??
                _levelLabel,
            durationLabel: workoutExercise?.setAndRepLabel ?? '6 min',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (canRemoveExercise)
                  IconButton(
                    tooltip: 'Remove exercise',
                    onPressed: isRemoving
                        ? null
                        : () => _removeWorkoutExercise(workoutExercise),
                    icon: isRemoving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white70,
                            ),
                          )
                        : const Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.white70,
                            size: 20,
                          ),
                  ),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                  child: const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            onTap: () => _openExerciseDetail(entry.summary),
          );
        },
      ),
    );
  }

  void _openExerciseDetail(ExerciseSummary exercise) {
    Navigator.of(
      context,
    ).push(softFadeSlideRoute(WorkoutExerciseDetailScreen(exercise: exercise)));
  }

  Future<void> _removeWorkoutExercise(WorkoutDetailExercise exercise) async {
    final workout = _workoutDetail;
    if (workout == null ||
        _removingExerciseIds.contains(exercise.workoutExerciseId)) {
      return;
    }
    if (workout.exercises.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Workout must keep at least one exercise.'),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove exercise?'),
        content: Text('Remove ${exercise.name} from this workout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _removingExerciseIds.add(exercise.workoutExerciseId));
    try {
      await ApiService.deleteWorkoutExercise(
        workoutId: workout.id,
        workoutExerciseId: exercise.workoutExerciseId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${exercise.name} removed.')));
      await _fetchWorkoutDetail();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_friendlyErrorMessage(error, 'remove exercise')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _removingExerciseIds.remove(exercise.workoutExerciseId));
      }
    }
  }

  void _openWorkoutDetail() {
    final workout = _workoutDetail;
    if (workout != null) {
      Navigator.of(context).push(
        softFadeSlideRoute(
          WorkoutDetailScreen(
            workoutId: workout.id,
            displayTitle: workout.title,
            initialWorkout: workout,
          ),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      softFadeSlideRoute(
        WorkoutDetailScreen(
          category: widget.program.categoryQuery,
          displayTitle: widget.program.title,
          categoryQuery: widget.program.categoryQuery,
          initialQuery: _searchController.text,
        ),
      ),
    );
  }

  bool get _canManageWorkout {
    final workout = _workoutDetail;
    final currentUserId = _currentUserId;
    if (!_usesBackendWorkout || workout == null || currentUserId == null) {
      return false;
    }
    return workout.createdBy == currentUserId;
  }

  Future<void> _changeWorkoutImage() async {
    final workout = _workoutDetail;
    if (workout == null || !_canManageWorkout || _isUpdatingImage) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 1800,
      );
      if (picked == null) return;

      final rawBytes = await picked.readAsBytes();
      if (rawBytes.isEmpty) {
        throw const ApiException(400, 'Selected image is empty.');
      }

      final payload = _prepareWorkoutImageUploadPayload(
        rawName: picked.name,
        rawBytes: rawBytes,
      );

      if (!mounted) return;
      setState(() => _isUpdatingImage = true);

      final upload = await ApiService.requestUploadUrl(
        filename: payload.filename,
        fileType: payload.fileType,
        uploadType: 'workout',
      );
      await ApiService.uploadBinary(
        uploadUrl: upload.uploadUrl,
        bytes: payload.bytes,
        fileType: payload.fileType,
      );
      await ApiService.updateWorkoutImage(
        workoutId: workout.id,
        imageUrl: upload.publicUrl,
      );
      await _fetchWorkoutDetail();
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Workout image updated successfully.')),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(_friendlyWorkoutImageErrorMessage(error))),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingImage = false);
      }
    }
  }

  Future<void> _deleteWorkout() async {
    final workout = _workoutDetail;
    if (workout == null || !_canManageWorkout || _isDeletingWorkout) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete workout?'),
        content: Text(buildWorkoutDeleteConfirmationMessage(workout)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isDeletingWorkout = true);
    try {
      final message = await ApiService.deleteWorkout(workout.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message ?? '${workout.title} deleted.')),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyErrorMessage(error, 'delete workout'))),
      );
    } finally {
      if (mounted) {
        setState(() => _isDeletingWorkout = false);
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
    return 'Unable to update workout image right now.';
  }

  String _friendlyErrorMessage(Object error, String action) {
    if (error is ApiException) {
      return error.message;
    }
    return 'Unable to $action right now. Please try again.';
  }

  Future<void> _startOrResumeSession() async {
    final workoutId = widget.program.workoutId ?? _workoutDetail?.id;
    if (workoutId == null) return;

    setState(() => _isStartingSession = true);
    try {
      final result = await ApiService.startWorkoutSession(workoutId);
      final activeSession = await ApiService.getActiveWorkoutSession();
      if (!mounted) return;

      final session = activeSession.session;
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
          content: Text(_friendlyErrorMessage(error, 'start workout session')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isStartingSession = false);
      }
    }
  }

  Future<void> _openFilterSheet() async {
    final next = await showWorkoutSortBySheet(
      context,
      initialFilters: _filters,
    );
    if (next == null || !mounted) return;
    setState(() => _filters = next);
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
}

class _ProgramExerciseEntry {
  final ExerciseSummary summary;
  final WorkoutDetailExercise? workoutExercise;

  const _ProgramExerciseEntry({required this.summary, this.workoutExercise});
}

class _SocialStat extends StatelessWidget {
  final IconData icon;
  final String value;

  const _SocialStat({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        color: Colors.white.withValues(alpha: 0.06),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.white70),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgramStatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _ProgramStatCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C20),
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.white70),
          const SizedBox(height: AppSpacing.s14),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 11,
              color: Colors.white60,
            ),
          ),
        ],
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  final String label;

  const _TagChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.s6,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: const Color(0xFF8E2032)),
        color: const Color(0x22DD0426),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 11,
          color: Colors.white70,
        ),
      ),
    );
  }
}
