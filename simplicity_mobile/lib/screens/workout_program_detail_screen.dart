import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/screens/dashboard_screen.dart';
import 'package:simplicity_mobile/screens/workout_session_detail_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';
import 'package:simplicity_mobile/widgets/app_bottom_nav.dart';
import 'package:simplicity_mobile/widgets/workout/exercise_list_tile.dart';
import 'package:simplicity_mobile/widgets/workout/sort_by_sheet.dart';

class WorkoutProgramViewData {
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

  const WorkoutProgramViewData({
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
  Timer? _searchDebounce;
  List<ExerciseSummary> _allExercises = const [];
  bool _isLoading = true;
  String? _errorMessage;
  WorkoutExerciseFilters _filters = const WorkoutExerciseFilters();
  int _requestEpoch = 0;

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.program.initialQuery;
    _fetchExercises(query: widget.program.initialQuery);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchExercises({String query = ''}) async {
    final requestEpoch = ++_requestEpoch;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final exercises = await ApiService.searchExercises(
        category: widget.program.categoryQuery.trim(),
        query: query.trim(),
      );
      if (!mounted || requestEpoch != _requestEpoch) return;
      setState(() {
        _allExercises = exercises;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || requestEpoch != _requestEpoch) return;
      setState(() {
        _errorMessage = error.toString();
        _isLoading = false;
      });
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      _fetchExercises(query: value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final heroImageUrl = ApiService.resolveImageUrl(
      widget.program.heroImageUrl,
    );
    final heroWidth = MediaQuery.sizeOf(context).width - 32;
    final heroHeight = heroWidth * (10 / 16);
    final visibleExercises = _filters.apply(_allExercises);

    return Scaffold(
      backgroundColor: const Color(0xFF111315),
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
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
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
                  children: widget.program.tags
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
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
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
                onPressed: visibleExercises.isEmpty
                    ? null
                    : () => _openExerciseDetail(
                        visibleExercises.first,
                        visibleExercises,
                      ),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFDD0426),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Start workout session',
                  style: TextStyle(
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
              Navigator.of(context).pushAndRemoveUntil(
                softFadeSlideRoute(DashboardScreen(initialIndex: index)),
                (route) => false,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: const Icon(
            Icons.arrow_back_ios_new,
            color: Colors.white,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            widget.program.title.toUpperCase(),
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
        const SizedBox(width: 32),
      ],
    );
  }

  Widget _buildProgramIntro() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.program.title.toUpperCase(),
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          widget.program.description,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 13,
            height: 1.5,
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: 16),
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
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.program.authorName,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: Colors.white,
                ),
              ),
            ),
            _SocialStat(icon: Icons.thumb_up_alt_outlined, value: '36'),
            const SizedBox(width: 10),
            _SocialStat(icon: Icons.comment_outlined, value: '18'),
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
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _ProgramStatCard(
                icon: Icons.local_fire_department_outlined,
                value: widget.program.caloriesLabel,
                label: 'Calories Burn',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ProgramStatCard(
                icon: Icons.watch_later_outlined,
                value: widget.program.durationLabel,
                label: 'Workout Time',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ProgramStatCard(
                icon: Icons.workspace_premium_outlined,
                value: widget.program.levelLabel,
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
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF31353A)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Icon(Icons.search, color: Colors.white70),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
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
                      isCollapsed: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: _openFilterSheet,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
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

  Widget _buildExerciseSliver(List<ExerciseSummary> visibleExercises) {
    if (_isLoading) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFFDD0426)),
        ),
      );
    }
    if (_errorMessage != null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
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
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.separated(
        itemCount: visibleExercises.length,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final exercise = visibleExercises[index];
          return ExerciseListTile(
            exercise: exercise,
            subtitle: exercise.category ?? widget.program.levelLabel,
            durationLabel: '6 min',
            trailing: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.10),
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
            onTap: () => _openExerciseDetail(exercise, visibleExercises),
          );
        },
      ),
    );
  }

  void _openExerciseDetail(
    ExerciseSummary exercise,
    List<ExerciseSummary> sessionExercises,
  ) {
    Navigator.of(context).push(
      softFadeSlideRoute(
        WorkoutSessionDetailScreen(
          exercise: exercise,
          sessionExercises: sessionExercises,
        ),
      ),
    );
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

class _SocialStat extends StatelessWidget {
  final IconData icon;
  final String value;

  const _SocialStat({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.white.withValues(alpha: 0.06),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.white70),
          const SizedBox(width: 4),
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C20),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.white70),
          const SizedBox(height: 14),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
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
