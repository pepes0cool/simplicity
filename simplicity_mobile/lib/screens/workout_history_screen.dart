import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/models/workout_session.dart';
import 'package:simplicity_mobile/screens/workout_summary_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class WorkoutHistoryScreen extends StatefulWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  List<WorkoutHistoryItem> _history = const [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final history = await ApiService.getWorkoutHistory();
      if (!mounted) return;
      setState(() {
        _history = history;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyErrorMessage(
          error,
          fallback: 'Unable to load workout history. Please try again.',
        );
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    behavior: HitTestBehavior.opaque,
                    child: const Padding(
                      padding: EdgeInsets.all(AppSpacing.xs),
                      child: Icon(
                        Icons.arrow_back_ios_new,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                  const Expanded(
                    child: Text(
                      'WORKOUT HISTORY',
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
                    onPressed: _loadHistory,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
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
    if (_history.isEmpty) {
      return const Center(
        child: Text(
          'No completed sessions yet',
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
      itemCount: _history.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final item = _history[index];
        return InkWell(
          onTap: () => _openSummary(item.id),
          borderRadius: BorderRadius.circular(AppRadii.r16),
          child: Ink(
            decoration: BoxDecoration(
              color: const Color(0xFF1A1C20),
              borderRadius: BorderRadius.circular(AppRadii.r16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _formatMeta(item),
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 13,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      _HistoryPill(
                        label: item.category ?? 'Workout',
                        icon: Icons.fitness_center_rounded,
                      ),
                      _HistoryPill(
                        label: '${item.exerciseCount} exercises',
                        icon: Icons.format_list_numbered_rounded,
                      ),
                      _HistoryPill(
                        label: '${item.totalCaloriesBurned.round()} kcal',
                        icon: Icons.local_fire_department_outlined,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatMeta(WorkoutHistoryItem item) {
    final date = item.endTime ?? item.startTime;
    if (date == null) return 'Completed workout';
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final year = date.year.toString();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$month/$day/$year $hour:$minute';
  }

  void _openSummary(int sessionId) {
    Navigator.of(
      context,
    ).push(softFadeSlideRoute(WorkoutSummaryScreen(sessionId: sessionId)));
  }
}

class _HistoryPill extends StatelessWidget {
  final String label;
  final IconData icon;

  const _HistoryPill({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white70),
          const SizedBox(width: AppSpacing.s6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 12,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
