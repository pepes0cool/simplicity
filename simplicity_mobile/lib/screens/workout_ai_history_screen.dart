import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/workout_tracking.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';

class _AiHistoryCache {
  static int nextCursor = 0;
  static final List<WorkoutTrackingSyncItem> items = [];
}

class WorkoutAiHistoryScreen extends StatefulWidget {
  const WorkoutAiHistoryScreen({super.key});

  @override
  State<WorkoutAiHistoryScreen> createState() => _WorkoutAiHistoryScreenState();
}

class _WorkoutAiHistoryScreenState extends State<WorkoutAiHistoryScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<WorkoutTrackingSyncItem> _items = [];

  @override
  void initState() {
    super.initState();
    _items = List<WorkoutTrackingSyncItem>.from(_AiHistoryCache.items);
    _load();
  }

  Future<void> _load({bool forceFull = false}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final token = await ApiService.ensureWorkoutToken();
      final since = forceFull ? 0 : _AiHistoryCache.nextCursor;
      final result = await ApiService.syncWorkoutTrackingSessions(
        workoutToken: token,
        since: since,
      );
      if (!mounted) return;

      if (forceFull) {
        _AiHistoryCache.items
          ..clear()
          ..addAll(result.items);
      } else {
        final existingIds = _AiHistoryCache.items
            .map((e) => e.payload.clientSessionId)
            .toSet();
        for (final item in result.items) {
          if (!existingIds.contains(item.payload.clientSessionId)) {
            _AiHistoryCache.items.add(item);
          }
        }
      }
      if (result.nextCursor > _AiHistoryCache.nextCursor) {
        _AiHistoryCache.nextCursor = result.nextCursor;
      }
      _AiHistoryCache.items.sort(
        (a, b) => b.payload.endedAt.compareTo(a.payload.endedAt),
      );

      setState(() {
        _items = List<WorkoutTrackingSyncItem>.from(_AiHistoryCache.items);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyErrorMessage(
          error,
          fallback: 'Unable to load AI session history. Please try again.',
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
                      'AI SESSION HISTORY',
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
                    onPressed: () => _load(forceFull: true),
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
    if (_isLoading && _items.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_errorMessage != null && _items.isEmpty) {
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
    if (_items.isEmpty) {
      return const Center(
        child: Text(
          'No AI sessions yet',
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
      itemCount: _items.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final session = _items[index].payload;
        return InkWell(
          onTap: () => _openDetail(session),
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
                    _prettyExercise(session.exercise),
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _formatDate(session.endedAt),
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 13,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      _HistoryPill(
                        label: '${session.summary.totalReps} reps',
                        icon: Icons.repeat_rounded,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      _HistoryPill(
                        label: _formatDuration(session.summary.durationMs),
                        icon: Icons.timer_outlined,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      _HistoryPill(
                        label:
                            '${session.summary.avgFps.toStringAsFixed(1)} fps',
                        icon: Icons.speed_rounded,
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

  void _openDetail(WorkoutTrackingSession session) {
    Navigator.of(
      context,
    ).push(softFadeSlideRoute(WorkoutAiSessionDetailScreen(session: session)));
  }

  String _prettyExercise(String key) {
    if (key.isEmpty) return 'Session';
    return key
        .split('_')
        .where((p) => p.isNotEmpty)
        .map((p) => '${p[0].toUpperCase()}${p.substring(1)}')
        .join(' ');
  }

  String _formatDate(String iso) {
    final date = DateTime.tryParse(iso)?.toLocal();
    if (date == null) return iso;
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$month/$day/${date.year} $hour:$minute';
  }

  String _formatDuration(int ms) {
    final total = Duration(milliseconds: ms);
    final minutes = total.inMinutes;
    final seconds = total.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}

class WorkoutAiSessionDetailScreen extends StatelessWidget {
  final WorkoutTrackingSession session;

  const WorkoutAiSessionDetailScreen({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final timeline = session.timeline ?? const [];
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
                      'AI SESSION',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                children: [
                  _SummaryCard(session: session),
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'TIMELINE',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white70,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (timeline.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.md),
                      child: Text(
                        'No rep events recorded.',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 13,
                          color: Colors.white54,
                        ),
                      ),
                    )
                  else
                    ...timeline.map((e) => _TimelineTile(event: e)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final WorkoutTrackingSession session;

  const _SummaryCard({required this.session});

  @override
  Widget build(BuildContext context) {
    final durationMs = session.summary.durationMs;
    final total = Duration(milliseconds: durationMs);
    final minutes = total.inMinutes.toString().padLeft(2, '0');
    final seconds = (total.inSeconds % 60).toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C20),
        borderRadius: BorderRadius.circular(AppRadii.r16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _pretty(session.exercise),
            style: const TextStyle(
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
                child: _SummaryStat(
                  label: 'Reps',
                  value: '${session.summary.totalReps}',
                ),
              ),
              Expanded(
                child: _SummaryStat(
                  label: 'Duration',
                  value: '$minutes:$seconds',
                ),
              ),
              Expanded(
                child: _SummaryStat(
                  label: 'Avg FPS',
                  value: session.summary.avgFps.toStringAsFixed(1),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _pretty(String key) {
    if (key.isEmpty) return 'Session';
    return key
        .split('_')
        .where((p) => p.isNotEmpty)
        .map((p) => '${p[0].toUpperCase()}${p.substring(1)}')
        .join(' ');
  }
}

class _SummaryStat extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 11,
            color: Colors.white54,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _TimelineTile extends StatelessWidget {
  final Map<String, dynamic> event;

  const _TimelineTile({required this.event});

  @override
  Widget build(BuildContext context) {
    final rep = event['rep']?.toString() ?? '';
    final ms = (event['timestamp_ms'] as num?)?.toInt() ?? 0;
    final status = event['form_status']?.toString() ?? 'observing';
    final violations =
        (event['violations'] as List?)?.map((e) => e.toString()).toList() ??
        const <String>[];
    final seconds = (ms / 1000).toStringAsFixed(1);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C20),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Text(
              '#$rep',
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${seconds}s · $status',
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                if (violations.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    violations.join(', '),
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: Colors.white60,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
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
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 12,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }
}
