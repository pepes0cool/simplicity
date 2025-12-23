import 'package:flutter/material.dart';
import 'package:simplicity_mobile/screens/workout_detail_screen.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/widgets/workout/workout_builder.dart';
import 'package:simplicity_mobile/widgets/workout/workout_sections.dart';
import 'package:table_calendar/table_calendar.dart';

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  final List<String> _categories = const [
    'Strength',
    'Powerlifting',
    'Olympic Weightlifting',
    'Strongman',
    'Cardio',
    'Plyometrics',
    'Stretching',
    'Bodybuilding',
  ];

  String _query = '';
  bool _loading = false;
  bool _creating = false;
  List<ExerciseSummary> _exercisePool = const [];
  final List<CreatedWorkout> _createdWorkouts = [];
  final Map<DateTime, List<String>> _planEvents = {};
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  List<String> get _recommended {
    final plan = AiPersonalizationService.cachedPlan;
    if (plan == null) {
      return const ['Mobility reset', 'Low-impact conditioning', 'Core stability'];
    }
    final tags = plan.goalTags;
    return [
      ...plan.recommendedWorkouts,
      ..._categories.where((c) =>
          tags.any((t) => c.toLowerCase().contains(t.replaceAll('_', ' ')))),
    ].toSet().toList();
  }

  @override
  void initState() {
    super.initState();
    _preloadExercises();
    _recomputeEvents();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _categories
        .where((c) => c.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WorkoutCreateSection(
            creating: _creating,
            onAuto: _quickCreateWorkout,
            onManual: _manualCreate,
          ),
          const SizedBox(height: 12),
          WorkoutSearchBar(
            onChanged: (value) {
              setState(() => _query = value);
              if (value.isNotEmpty) _simulateLoading();
            },
          ),
          const SizedBox(height: 12),
          WorkoutFilterChips(
            tags: _categories.take(5).toList(),
            selected: _query,
            onSelected: (tag) {
              setState(() => _query = tag);
              _simulateLoading();
            },
          ),
          const SizedBox(height: 12),
          _buildCalendarSection(),
          const SizedBox(height: 12),
          _buildDayEventsList(),
          const SizedBox(height: 12),
          WorkoutRecommendedList(
            items: _recommended,
            onTap: (name) => _openDetail(context, name),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const WorkoutSkeletonGrid()
          else
            Column(
              children: [
                WorkoutGridHeader(
                  onViewAll: () => setState(() => _query = ''),
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: 0.72,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final category = filtered[index];
                    return _WorkoutCard(
                      title: category,
                      onTap: () => _openDetail(context, category),
                    );
                  },
                ),
              ],
            ),
        ],
      ),
    );
  }

  void _openDetail(BuildContext context, String category) {
    Navigator.of(context)
        .push(softFadeSlideRoute(WorkoutDetailScreen(category: category)));
  }

  Widget _buildCalendarSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Workout calendar',
          style: TextStyle(
            fontFamily: 'Barlow',
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 10),
        TableCalendar<String>(
          firstDay: DateTime.now().subtract(const Duration(days: 365)),
          lastDay: DateTime.now().add(const Duration(days: 365)),
          focusedDay: _focusedDay,
          calendarFormat: CalendarFormat.week,
          startingDayOfWeek: StartingDayOfWeek.monday,
          headerVisible: false,
          eventLoader: _eventsForDay,
          selectedDayPredicate: (day) => isSameDay(day, _selectedDay),
          daysOfWeekStyle: const DaysOfWeekStyle(
            weekdayStyle: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white70,
              fontWeight: FontWeight.w700,
            ),
            weekendStyle: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white70,
              fontWeight: FontWeight.w700,
            ),
          ),
          calendarStyle: const CalendarStyle(
            outsideDaysVisible: false,
            defaultTextStyle: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white70,
              fontWeight: FontWeight.w700,
            ),
            weekendTextStyle: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white70,
              fontWeight: FontWeight.w700,
            ),
            disabledTextStyle: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white38,
              fontWeight: FontWeight.w700,
            ),
            selectedTextStyle: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
            todayTextStyle: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
            markerDecoration: BoxDecoration(
              color: Color.fromARGB(255, 169, 66, 81),
              shape: BoxShape.circle,
            ),
            todayDecoration: BoxDecoration(
              color: Color.fromARGB(255, 250, 89, 89),
              shape: BoxShape.circle,
            ),
            selectedDecoration: BoxDecoration(
              color: Color(0xFFDD0426),
              shape: BoxShape.circle,
            ),
          ),
          onDaySelected: (selectedDay, focusedDay) {
            setState(() {
              _selectedDay = selectedDay;
              _focusedDay = focusedDay;
            });
          },
          onPageChanged: (focusedDay) => _focusedDay = focusedDay,
        ),
      ],
    );
  }

  Widget _buildDayEventsList() {
    final planEvents = _planEventsForDay(_selectedDay);
    final created = _createdForDay(_selectedDay);
    if (planEvents.isEmpty && created.isEmpty) {
      return const Text(
        'No workouts for this day.',
        style: TextStyle(
          fontFamily: 'Barlow',
          color: Color.fromARGB(136, 236, 232, 232),
          fontWeight: FontWeight.w800
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (planEvents.isNotEmpty) ...[
          const Text(
            'Today\'s sessions',
            style: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...planEvents.map(_buildSessionTile),
          if (created.isNotEmpty) const SizedBox(height: 12),
        ],
        if (created.isNotEmpty) ...[
          const Text(
            'Created workouts',
            style: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...created.map(_buildCreatedWorkoutCard),
        ],
      ],
    );
  }

  Widget _buildSessionTile(String title) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1D1F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          const Icon(Icons.fitness_center, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreatedWorkoutCard(CreatedWorkout workout) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1D1F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.playlist_add_check, color: Color(0xFF1FCC6C)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  workout.title,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${workout.exercises.length} moves',
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  color: Colors.white54,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (workout.exercises.isEmpty)
            const Text(
              'Exercises not available.',
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white54,
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: workout.exercises
                  .map((exercise) =>
                      ExerciseChip(label: exercise.summaryLabel))
                  .toList(),
            ),
        ],
      ),
    );
  }

  List<String> _planEventsForDay(DateTime day) {
    final key = DateTime(day.year, day.month, day.day);
    return _planEvents[key] ?? const [];
  }

  List<CreatedWorkout> _createdForDay(DateTime day) {
    return _createdWorkouts.where((workout) {
      return isSameDay(workout.createdAt, day);
    }).toList();
  }

  List<String> _eventsForDay(DateTime day) {
    final key = DateTime(day.year, day.month, day.day);
    final events = <String>{};
    events.addAll(_planEvents[key] ?? const []);
    events.addAll(_createdForDay(day).map((workout) => workout.title));
    return events.toList();
  }

  void _recomputeEvents() {
    if (!mounted) return;
    _planEvents.clear();
    final plan = AiPersonalizationService.cachedPlan;
    if (plan != null && plan.weeklyPlan.isNotEmpty) {
      final today = DateTime.now();
      final monday = today.subtract(Duration(days: today.weekday - 1));
      for (var i = 0; i < plan.weeklyPlan.length; i++) {
        final session = plan.weeklyPlan[i];
        final date = DateTime(monday.year, monday.month, monday.day)
            .add(Duration(days: i));
        _planEvents.putIfAbsent(date, () => []).add(session.title);
      }
    }
    setState(() {});
  }

  Future<void> _simulateLoading() async {
    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _preloadExercises() async {
    try {
      final list = await ApiService.fetchExercises(page: 1, limit: 20);
      if (mounted) {
        setState(() => _exercisePool = list);
      }
    } catch (_) {
      // ignore preload errors
    }
  }

  int _clampInt(int value, int min, int max) {
    if (value < min) return min;
    if (value > max) return max;
    return value;
  }

  Future<WorkoutDraft?> _promptManualWorkoutDraft() async {
    final titleController = TextEditingController(text: 'Custom workout');
    final selected = <WorkoutExerciseInput>[];
    final draft = await showModalBottomSheet<WorkoutDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1D1F),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            void addExercise(ExerciseSummary exercise) {
              final exists =
                  selected.any((item) => item.exercise.id == exercise.id);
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

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.9,
                minChildSize: 0.6,
                maxChildSize: 0.95,
                builder: (context, controller) {
                  return ListView(
                    controller: controller,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      const Text(
                        'Build workout',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: titleController,
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          color: Colors.white,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Workout name',
                          hintStyle: const TextStyle(
                            fontFamily: 'Barlow',
                            color: Colors.white54,
                          ),
                          filled: true,
                          fillColor: const Color(0xFF131416),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Colors.white24),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Colors.white24),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Colors.white70),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Selected exercises',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (selected.isEmpty)
                        const Text(
                          'No exercises selected yet.',
                          style: TextStyle(
                            fontFamily: 'Barlow',
                            color: Colors.white54,
                          ),
                        ),
                      ...selected.map(
                        (item) => SelectedExerciseCard(
                          name: item.exercise.name,
                          sets: item.sets,
                          reps: item.reps,
                          onRemove: () => removeExerciseById(item.exercise.id),
                          onSetsDown: () => setModalState(() {
                            item.sets = _clampInt(item.sets - 1, 1, 12);
                          }),
                          onSetsUp: () => setModalState(() {
                            item.sets = _clampInt(item.sets + 1, 1, 12);
                          }),
                          onRepsDown: () => setModalState(() {
                            item.reps = _clampInt(item.reps - 1, 1, 50);
                          }),
                          onRepsUp: () => setModalState(() {
                            item.reps = _clampInt(item.reps + 1, 1, 50);
                          }),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Add exercises',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ..._exercisePool.map((exercise) {
                        final isSelected = selected.any(
                          (item) => item.exercise.id == exercise.id,
                        );
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            exercise.name,
                            style: const TextStyle(
                              fontFamily: 'Barlow',
                              color: Colors.white,
                            ),
                          ),
                          subtitle: Text(
                            exercise.category ?? '',
                            style: const TextStyle(
                              fontFamily: 'Barlow',
                              color: Colors.white54,
                            ),
                          ),
                          trailing: Icon(
                            isSelected
                                ? Icons.check_circle
                                : Icons.add_circle_outline,
                            color: isSelected
                                ? const Color(0xFF1FCC6C)
                                : Colors.white70,
                          ),
                          onTap: () {
                            if (isSelected) {
                              removeExerciseById(exercise.id);
                            } else {
                              addExercise(exercise);
                            }
                          },
                        );
                      }),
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
                          onPressed: selected.isEmpty
                              ? null
                              : () {
                                  final title =
                                      titleController.text.trim().isEmpty
                                          ? 'Custom workout'
                                          : titleController.text.trim();
                                  Navigator.pop(
                                    context,
                                    WorkoutDraft(
                                      title: title,
                                      exercises:
                                          List<WorkoutExerciseInput>.from(
                                        selected,
                                      ),
                                    ),
                                  );
                                },
                          child: const Text(
                            'Create workout',
                            style: TextStyle(
                              fontFamily: 'Barlow',
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
    titleController.dispose();
    return draft;
  }

  Future<void> _manualCreate() async {
    if (_exercisePool.isEmpty) {
      await _preloadExercises();
    }
    if (_exercisePool.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No exercises available. Check connection.')),
        );
      }
      return;
    }

    final draft = await _promptManualWorkoutDraft();
    if (!mounted || draft == null || draft.exercises.isEmpty) return;

    setState(() => _creating = true);
    final plan = AiPersonalizationService.cachedPlan;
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
        caloriesBurned: ((plan?.targets.calories ?? 3600) ~/ 12),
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
      setState(() {
        _createdWorkouts.add(created);
        _selectedDay = DateTime.now();
        _focusedDay = _selectedDay;
      });
      _recomputeEvents();
      await _showCreatedWorkoutSummary(created);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Workout created!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Create failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _creating = false);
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
                                    .map((exercise) => ExerciseChip(
                                          label: exercise.summaryLabel,
                                        ))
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

  Future<void> _quickCreateWorkout() async {
    final plan = AiPersonalizationService.cachedPlan;
    if (plan == null || plan.weeklyPlan.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Generate an AI plan first.')),
      );
      return;
    }
    setState(() => _creating = true);
    final session = plan.weeklyPlan.first;
    // Fetch a real exercise id to avoid FK errors.
    String? exerciseId;
    ExerciseSummary? pickedExercise;
    try {
      final results = await ApiService.searchExercises(
        category: '',
        query: session.focus.split(' ').first,
        page: 1,
        limit: 1,
      );
      if (results.isNotEmpty) {
        pickedExercise = results.first;
        exerciseId = pickedExercise.id;
      } else {
        final list = await ApiService.fetchExercises(page: 1, limit: 1);
        if (list.isNotEmpty) {
          pickedExercise = list.first;
          exerciseId = pickedExercise.id;
        }
      }
    } catch (_) {}

    if (exerciseId == null) {
      if (mounted) {
        setState(() => _creating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No exercises available to attach. Check backend data.')),
        );
      }
      return;
    }

    final exercises = [
      {
        'exercise_id': exerciseId,
        'order_no': 1,
        'sets': 3,
        'reps': 12,
        'min_reps': 10,
        'max_reps': 15,
        'rest_seconds': 60,
        'tempo': '2-1-1',
        'unilateral': false,
      },
    ];
    try {
      await ApiService.createWorkout(
        title: session.title,
        description: session.focus,
        difficulty: 'BEGINNER',
        category: 'STRENGTH',
        durationMin: int.tryParse(session.duration.replaceAll(RegExp(r'[^0-9]'), '')) ?? 45,
        caloriesBurned: plan.targets.calories ~/ 10,
        exercises: exercises,
        published: false,
        imageUrl: 'assets/images/workout_list.png',
      );
      if (!mounted) return;
      final created = CreatedWorkout(
        title: session.title,
        createdAt: DateTime.now(),
        exercises: pickedExercise == null
            ? const []
            : [
                CreatedExercise(
                  name: pickedExercise.name,
                  sets: 3,
                  reps: 12,
                ),
              ],
      );
      setState(() {
        _createdWorkouts.add(created);
        _selectedDay = DateTime.now();
        _focusedDay = _selectedDay;
      });
      _recomputeEvents();
      await _showCreatedWorkoutSummary(created);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Workout created!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Create failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _creating = false);
      }
    }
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
                    decoration: const BoxDecoration(
                      color: Color.fromRGBO(14, 15, 17, 0.8),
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
