import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/screens/exercise_library_screen.dart';
import 'package:simplicity_mobile/screens/workout_program_detail_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';
import 'package:simplicity_mobile/widgets/workout/workout_builder.dart';

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  static const _screenColor = Color(0xFF121213);
  static const _ctaColor = Color(0xFFF8133C);
  static const _cardRadius = 14.0;
  static const _ctaBarHeight = 74.0;
  static const _compactCtaBarHeight = 118.0;
  static const _tiles = [
    _WorkoutListTile(
      title: 'Full Body',
      searchText: 'full body',
      description:
          'A balanced full-body program built to improve strength, stamina, and coordination across every major muscle group.',
      caloriesLabel: '1200 kcal',
      durationLabel: '06:00 min',
      levelLabel: 'Beginner',
      tags: ['Chest', 'Shoulder', 'Back', 'Legs', 'Core'],
    ),
    _WorkoutListTile(
      title: 'Upper Body',
      searchText: 'upper body',
      description:
          'Target your chest, shoulders, back, and arms with a focused split that keeps upper-body volume high and structured.',
      caloriesLabel: '980 kcal',
      durationLabel: '05:30 min',
      levelLabel: 'Intermediate',
      tags: ['Chest', 'Back', 'Arms', 'Shoulders'],
    ),
    _WorkoutListTile(
      title: 'Lower Body',
      searchText: 'lower body',
      description:
          'Build lower-body power with a leg-focused routine centered around quads, glutes, hamstrings, and balance work.',
      caloriesLabel: '1100 kcal',
      durationLabel: '05:45 min',
      levelLabel: 'Beginner',
      tags: ['Quads', 'Glutes', 'Hamstrings', 'Calves'],
    ),
    _WorkoutListTile(
      title: 'Core & Abs',
      searchText: 'core abs',
      description:
          'A core-dominant session designed to improve trunk stability, abdominal control, and rotational strength.',
      caloriesLabel: '760 kcal',
      durationLabel: '04:40 min',
      levelLabel: 'Beginner',
      tags: ['Core', 'Abs', 'Obliques'],
    ),
    _WorkoutListTile(
      title: 'Cardio & HIIT',
      searchText: 'cardio hiit',
      description:
          'High-energy intervals to push conditioning, calorie burn, and athletic recovery through short explosive blocks.',
      caloriesLabel: '1350 kcal',
      durationLabel: '04:20 min',
      levelLabel: 'Advance',
      tags: ['Cardio', 'HIIT', 'Endurance'],
    ),
    _WorkoutListTile(
      title: 'Strength\nTraining',
      searchText: 'strength training',
      description:
          'A progressive strength block emphasizing compound lifts, better tension control, and steady overload.',
      caloriesLabel: '1240 kcal',
      durationLabel: '06:10 min',
      levelLabel: 'Intermediate',
      tags: ['Power', 'Strength', 'Compound'],
    ),
    _WorkoutListTile(
      title: 'Mobility &\nStretching',
      searchText: 'mobility stretching',
      description:
          'A recovery-driven session to open tight joints, improve movement quality, and restore range of motion.',
      caloriesLabel: '420 kcal',
      durationLabel: '03:40 min',
      levelLabel: 'Beginner',
      tags: ['Mobility', 'Stretch', 'Recovery'],
    ),
    _WorkoutListTile(
      title: 'Glutes Focus',
      searchText: 'glutes',
      description:
          'A glute-first program mixing activation and loaded work to shape strength, stability, and hip drive.',
      caloriesLabel: '900 kcal',
      durationLabel: '05:00 min',
      levelLabel: 'Intermediate',
      tags: ['Glutes', 'Legs', 'Hip drive'],
    ),
    _WorkoutListTile(
      title: 'Arms &\nShoulders',
      searchText: 'arms shoulders',
      description:
          'A focused upper-session for delts, biceps, and triceps with clean volume and time-efficient supersets.',
      caloriesLabel: '860 kcal',
      durationLabel: '04:50 min',
      levelLabel: 'Intermediate',
      tags: ['Biceps', 'Triceps', 'Shoulders'],
    ),
    _WorkoutListTile(
      title: 'Back & Chest',
      searchText: 'back chest',
      description:
          'A push-pull style program that balances chest pressing with back work for posture, size, and strength.',
      caloriesLabel: '1080 kcal',
      durationLabel: '05:55 min',
      levelLabel: 'Intermediate',
      tags: ['Back', 'Chest', 'Push', 'Pull'],
    ),
  ];

  bool _creating = false;
  List<ExerciseSummary> _exercisePool = const [];

  @override
  void initState() {
    super.initState();
    _preloadExercises();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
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
                SizedBox(height: width < 360 ? 14 : 18),
                Expanded(
                  child: Stack(
                    children: [
                      GridView.builder(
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
                        itemCount: _tiles.length,
                        itemBuilder: (context, index) {
                          final tile = _tiles[index];
                          return _WorkoutCard(
                            title: tile.title,
                            imageUrl: _tileImageUrl(tile, index),
                            onTap: () => _openCategory(tile, index),
                          );
                        },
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
    );
  }

  Widget _buildHeader(double horizontalPadding) {
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 12, horizontalPadding, 0),
      child: Row(
        children: [
          const SizedBox(width: 24),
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
          IconButton(
            onPressed: _openExploreExercises,
            icon: const Icon(Icons.tune_rounded, color: Colors.white, size: 22),
          ),
        ],
      ),
    );
  }

  Widget _buildCtaBar({required bool stackButtons}) {
    return Container(
      constraints: BoxConstraints(
        minHeight: stackButtons ? _compactCtaBarHeight : _ctaBarHeight,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: stackButtons ? 10 : 8,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: const Color(0xED17181C),
        borderRadius: BorderRadius.circular(24),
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
                const SizedBox(height: 8),
                _buildCtaButton(
                  label: 'Browse',
                  icon: const Icon(
                    Icons.visibility_outlined,
                    color: Colors.white,
                    size: 18,
                  ),
                  onPressed: _openExploreExercises,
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
                const SizedBox(width: 8),
                Expanded(
                  child: _buildCtaButton(
                    label: 'Browse workouts',
                    icon: const Icon(
                      Icons.visibility_outlined,
                      color: Colors.white,
                      size: 18,
                    ),
                    onPressed: _openExploreExercises,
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: isPrimary
              ? BorderSide.none
              : BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          icon,
          const SizedBox(width: 8),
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
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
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

  void _openCategory(_WorkoutListTile tile, int index) {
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

  void _openExploreExercises() {
    Navigator.of(context).push(
      softFadeSlideRoute(const ExerciseLibraryScreen(title: 'EXERCISE LIST')),
    );
  }

  String? _tileImageUrl(_WorkoutListTile tile, int index) {
    final match = _matchExercise(tile.searchText);
    if (match != null) {
      return ApiService.resolveImageUrl(match.imageUrl);
    }
    if (_exercisePool.isEmpty) return null;
    final fallback = _exercisePool[index % _exercisePool.length];
    return ApiService.resolveImageUrl(fallback.imageUrl);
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

  Future<WorkoutDraft?> _promptManualWorkoutDraft() async {
    final titleController = TextEditingController(text: 'Custom workout');
    final searchController = TextEditingController();
    final selected = <WorkoutExerciseInput>[];
    var searchQuery = '';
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
              final title = titleController.text.trim().isEmpty
                  ? 'Custom workout'
                  : titleController.text.trim();
              Navigator.pop(
                context,
                WorkoutDraft(
                  title: title,
                  exercises: List<WorkoutExerciseInput>.from(selected),
                ),
              );
            }

            final filteredExercises = _exercisePool.where((exercise) {
              if (searchQuery.trim().isEmpty) return true;
              final haystack = [
                exercise.name,
                exercise.category ?? '',
                exercise.equipment ?? '',
                exercise.level ?? '',
              ].join(' ').toLowerCase();
              return haystack.contains(searchQuery.trim().toLowerCase());
            }).toList();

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
                      color: Color(0xFF101113),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(30),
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
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                          child: Row(
                            children: [
                              IconButton(
                                onPressed: () => Navigator.pop(context),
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
                                    SizedBox(height: 2),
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
                                  backgroundColor: const Color(0xFFDD0426),
                                  disabledBackgroundColor: Colors.white12,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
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
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF17191D),
                                  borderRadius: BorderRadius.circular(22),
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
                                    const SizedBox(height: 10),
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
                                        fillColor: const Color(0xFF101215),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 14,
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
                                            color: Color(0xFFDD0426),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              _buildSheetSectionHeader(
                                title: 'Selected exercises',
                                subtitle: selected.isEmpty
                                    ? 'Pick exercises from the library below.'
                                    : '${selected.length} exercise${selected.length == 1 ? '' : 's'} in this workout',
                              ),
                              const SizedBox(height: 10),
                              if (selected.isEmpty)
                                Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF15171B),
                                    borderRadius: BorderRadius.circular(18),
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
                                      SizedBox(width: 12),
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
                              const SizedBox(height: 18),
                              _buildSheetSectionHeader(
                                title: 'Exercise library',
                                subtitle: searchQuery.trim().isEmpty
                                    ? 'Tap an exercise to add it. Existing data flow stays unchanged.'
                                    : '${filteredExercises.length} result${filteredExercises.length == 1 ? '' : 's'}',
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: searchController,
                                onChanged: (value) {
                                  setModalState(() {
                                    searchQuery = value;
                                  });
                                },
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
                                            setModalState(() {
                                              searchQuery = '';
                                            });
                                          },
                                          icon: const Icon(
                                            Icons.close,
                                            color: Colors.white54,
                                            size: 18,
                                          ),
                                        ),
                                  filled: true,
                                  fillColor: const Color(0xFF17191D),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: BorderSide(
                                      color: Colors.white.withValues(
                                        alpha: 0.06,
                                      ),
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: BorderSide(
                                      color: Colors.white.withValues(
                                        alpha: 0.06,
                                      ),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: const BorderSide(
                                      color: Color(0xFFDD0426),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF15171B),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.06),
                                  ),
                                ),
                                child: filteredExercises.isEmpty
                                    ? const Padding(
                                        padding: EdgeInsets.all(18),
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
    titleController.dispose();
    searchController.dispose();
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

    setState(() => _creating = true);
    final exercises = draft.exercises.asMap().entries.map((entry) {
      return entry.value.toPayload(entry.key + 1);
    }).toList();
    try {
      await ApiService.createWorkout(
        title: draft.title,
        description: 'Built from your library',
        difficulty: 'BEGINNER',
        category: 'STRENGTH',
        durationMin: 40,
        caloriesBurned: 300,
        exercises: exercises,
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Workout created!')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Create failed: $e')));
    } finally {
      if (mounted) {
        setState(() => _creating = false);
      }
    }
  }

  Future<void> _showCreatedWorkoutSummary(CreatedWorkout workout) async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1B1D1F),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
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
                  const SizedBox(height: 6),
                  Text(
                    workout.title,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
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
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDD0426),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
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

class _WorkoutCard extends StatelessWidget {
  final String title;
  final String? imageUrl;
  final VoidCallback onTap;

  const _WorkoutCard({
    required this.title,
    required this.imageUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width < 360 ? 14.0 : 18.0;
    final gridSpacing = width < 360 ? 12.0 : 16.0;
    final crossAxisCount = width >= 560 ? 3 : 2;
    final cardWidth =
        (width - (horizontalPadding * 2) - (gridSpacing * (crossAxisCount - 1))) /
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
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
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
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFDD0426).withValues(alpha: 0.16)
                          : Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(14),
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
                  const SizedBox(width: 12),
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
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: meta
                                .map(
                                  (label) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.05,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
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
                  const SizedBox(width: 10),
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
