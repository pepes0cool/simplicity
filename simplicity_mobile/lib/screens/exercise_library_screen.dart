import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/screens/workout_exercise_detail_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/workout/exercise_list_tile.dart';
import 'package:simplicity_mobile/widgets/workout/sort_by_sheet.dart';

class ExerciseLibraryScreen extends StatefulWidget {
  final String title;
  final String categoryQuery;
  final String initialQuery;

  const ExerciseLibraryScreen({
    super.key,
    this.title = 'EXERCISE LIST',
    this.categoryQuery = '',
    this.initialQuery = '',
  });

  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  List<ExerciseSummary> _allExercises = const [];
  bool _isLoading = true;
  String? _errorMessage;
  WorkoutExerciseFilters _filters = const WorkoutExerciseFilters();

  @override
  void initState() {
    super.initState();
    _fetchExercises();
  }

  Future<void> _fetchExercises() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final exercises = await ApiService.searchExercises(
        category: widget.categoryQuery.trim(),
        query: widget.initialQuery.trim(),
      );
      if (!mounted) return;
      setState(() {
        _allExercises = exercises;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final exercises = _filters.apply(_allExercises);

    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Row(
                children: [
                  SizedBox(
                    width: 32,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: const Icon(
                          Icons.arrow_back_ios_new,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      widget.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _openFilterSheet,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadii.md),
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                      child: const Icon(
                        Icons.tune_rounded,
                        color: Colors.white70,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildBody(exercises)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(List<ExerciseSummary> exercises) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_errorMessage != null) {
      return Center(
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
      );
    }
    if (exercises.isEmpty) {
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
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      itemCount: exercises.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppSpacing.s10),
      itemBuilder: (context, index) {
        final exercise = exercises[index];
        return ExerciseListTile(
          exercise: exercise,
          subtitle: exercise.category ?? 'Core',
          durationLabel: '6 min',
          trailing: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.10),
            ),
            child: const Icon(Icons.add, size: 18, color: Colors.white),
          ),
          onTap: () => _openExerciseDetail(exercise),
        );
      },
    );
  }

  void _openExerciseDetail(ExerciseSummary exercise) {
    Navigator.of(
      context,
    ).push(softFadeSlideRoute(WorkoutExerciseDetailScreen(exercise: exercise)));
  }

  Future<void> _openFilterSheet() async {
    final next = await showWorkoutSortBySheet(
      context,
      initialFilters: _filters,
    );
    if (next == null || !mounted) return;
    setState(() => _filters = next);
  }
}
