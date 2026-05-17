import 'dart:async';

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
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  List<ExerciseSummary> _allExercises = const [];
  bool _isLoading = true;
  String? _errorMessage;
  String? _indexStatus;
  String? _searchSource;
  WorkoutExerciseFilters _filters = const WorkoutExerciseFilters();

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.initialQuery;
    _fetchExercises();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchExercises() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final query = _searchController.text.trim();
      final exercises = await ApiService.searchExercises(
        category: _filters.categories.isNotEmpty
            ? _filters.categories.first
            : widget.categoryQuery.trim(),
        query: query.isEmpty ? widget.initialQuery.trim() : query,
        equipment: _filters.equipment.isEmpty ? null : _filters.equipment.first,
        difficulty: _filters.difficulty,
        muscle: _filters.muscles.isEmpty ? null : _filters.muscles.first,
        limit: 50,
      );
      if (!mounted) return;
      setState(() {
        _allExercises = exercises;
        _indexStatus = ApiService.lastExerciseSearchIndexStatus;
        _searchSource = ApiService.lastExerciseSearchSource;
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

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _fetchExercises();
    });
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
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                        border: Border.all(color: const Color(0xFF31353A)),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.search, color: Colors.white70, size: 20),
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
                                hintText: 'Search exercises...',
                                hintStyle: const TextStyle(
                                  fontFamily: 'Barlow',
                                  fontSize: 14,
                                  color: Color(0xFF8C9198),
                                ),
                                border: InputBorder.none,
                                isCollapsed: true,
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? GestureDetector(
                                        onTap: () {
                                          _searchController.clear();
                                          _onSearchChanged('');
                                        },
                                        child: const Icon(
                                          Icons.close,
                                          color: Colors.white54,
                                          size: 18,
                                        ),
                                      )
                                    : null,
                                suffixIconConstraints: const BoxConstraints(
                                  maxHeight: 20,
                                  maxWidth: 20,
                                ),
                              ),
                            ),
                          ),
                        ],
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
      itemCount: exercises.length + (_showIndexBanner ? 1 : 0),
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppSpacing.s10),
      itemBuilder: (context, index) {
        if (_showIndexBanner && index == 0) {
          return _IndexStatusBanner(
            source: _searchSource,
            status: _indexStatus,
          );
        }
        final exerciseIndex = _showIndexBanner ? index - 1 : index;
        final exercise = exercises[exerciseIndex];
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
    _fetchExercises();
  }

  bool get _showIndexBanner =>
      _indexStatus == 'fallback' || _indexStatus == 'unavailable';
}

class _IndexStatusBanner extends StatelessWidget {
  final String? source;
  final String? status;

  const _IndexStatusBanner({required this.source, required this.status});

  @override
  Widget build(BuildContext context) {
    final isFallback = status == 'fallback';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Icon(
            isFallback ? Icons.storage_rounded : Icons.error_outline_rounded,
            color: Colors.white70,
            size: 18,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              isFallback
                  ? 'Search index is unavailable. Showing database results.'
                  : 'Exercise search index is not ready yet.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (source != null && source!.isNotEmpty) ...[
            const SizedBox(width: AppSpacing.xs),
            Text(
              source!,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white38,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
