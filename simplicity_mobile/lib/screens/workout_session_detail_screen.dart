import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/workout_tracking.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/models/workout.dart';
import 'package:simplicity_mobile/models/workout_session.dart';
import 'package:simplicity_mobile/screens/ai_camera_screen.dart';
import 'package:simplicity_mobile/screens/workout_summary_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/challenge_sync_service.dart';
import 'package:simplicity_mobile/utils/ai_exercise_mapper.dart';
import 'package:simplicity_mobile/utils/premium_access.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';

class WorkoutSessionDetailScreen extends StatefulWidget {
  final int sessionId;
  final int? workoutId;

  const WorkoutSessionDetailScreen({
    super.key,
    required this.sessionId,
    this.workoutId,
  });

  @override
  State<WorkoutSessionDetailScreen> createState() =>
      _WorkoutSessionDetailScreenState();
}

class _WorkoutSessionDetailScreenState
    extends State<WorkoutSessionDetailScreen> {
  WorkoutActiveSession? _activeSession;
  WorkoutDetail? _workoutDetail;
  ExerciseSummary? _currentExercise;
  ExerciseDetail? _exerciseDetail;
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _errorMessage;
  int _repsCompleted = 10;
  double _weightKg = 0;
  DateTime? _stepStartedAt;
  String? _stepIdentity;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadSession({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final activeSession = await ApiService.getActiveWorkoutSession();
      if (!activeSession.hasActiveSession || activeSession.session == null) {
        if (!mounted) return;
        setState(() {
          _activeSession = null;
          _errorMessage = 'No active workout session found.';
          _isLoading = false;
        });
        return;
      }

      final session = activeSession.session!;
      if (session.sessionId != widget.sessionId) {
        if (!mounted) return;
        setState(() {
          _activeSession = activeSession;
          _errorMessage = 'This workout session is no longer active.';
          _isLoading = false;
        });
        return;
      }
      if (activeSession.isFinished) {
        if (!mounted) return;
        _openSummary(session.sessionId);
        return;
      }

      WorkoutDetail? workoutDetail = _workoutDetail;
      final workoutId = session.workoutId ?? widget.workoutId;
      if (workoutId != null) {
        workoutDetail = await ApiService.getWorkoutDetail(workoutId);
      }

      final currentExercise = _resolveCurrentExercise(
        activeSession,
        workoutDetail,
      );
      ExerciseDetail? exerciseDetail;
      if (currentExercise != null && currentExercise.id.isNotEmpty) {
        exerciseDetail = await ApiService.getExerciseDetail(currentExercise.id);
      }

      final nextStep = activeSession.nextStep;
      if (nextStep != null) {
        final nextIdentity =
            '${nextStep.blueprintId}:${nextStep.completedSets}';
        if (_stepIdentity != nextIdentity) {
          _stepIdentity = nextIdentity;
          _stepStartedAt = DateTime.now();
          final suggestedReps = nextStep.maxReps > 0
              ? nextStep.maxReps
              : math.max(1, nextStep.minReps);
          _repsCompleted = suggestedReps;
        }
      }

      _startTimer(session.startTime);

      if (!mounted) return;
      setState(() {
        _activeSession = activeSession;
        _workoutDetail = workoutDetail;
        _currentExercise = currentExercise;
        _exerciseDetail = exerciseDetail;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyErrorMessage(
          error,
          fallback: 'Unable to load workout session. Please try again.',
        );
        _isLoading = false;
      });
    }
  }

  ExerciseSummary? _resolveCurrentExercise(
    WorkoutActiveSession activeSession,
    WorkoutDetail? workoutDetail,
  ) {
    final nextStep = activeSession.nextStep;
    if (nextStep == null) return null;

    final matchedExercise = workoutDetail?.exercises.firstWhere(
      (exercise) => exercise.orderNo == nextStep.orderNo,
      orElse: () => WorkoutDetailExercise(
        workoutExerciseId: 0,
        exerciseId: '',
        name: nextStep.exerciseName,
        equipment: null,
        orderNo: nextStep.orderNo,
        sets: nextStep.targetSets,
        reps: nextStep.maxReps,
        minReps: nextStep.minReps,
        maxReps: nextStep.maxReps,
        restSeconds: nextStep.restSeconds,
        tempo: nextStep.tempo,
        unilateral: false,
        firstImageUrl: null,
      ),
    );

    if (matchedExercise == null) return null;
    return matchedExercise.toExerciseSummary(
      workoutDifficulty: workoutDetail?.difficulty,
      workoutCategory: workoutDetail?.category,
    );
  }

  void _startTimer(DateTime? startedAt) {
    _timer?.cancel();
    if (startedAt == null) {
      _elapsed = Duration.zero;
      return;
    }

    void refresh() {
      if (!mounted) return;
      setState(() => _elapsed = DateTime.now().difference(startedAt));
    }

    refresh();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => refresh());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Column(
        children: [
          _buildHeader(),
          const Expanded(
            child: Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          ),
        ],
      );
    }

    if (_errorMessage != null) {
      return Column(
        children: [
          _buildHeader(),
          Expanded(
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
          ),
        ],
      );
    }

    final detail = _exerciseDetail;
    final currentExercise = _currentExercise;
    final nextStep = _activeSession?.nextStep;
    if (currentExercise == null || nextStep == null) {
      return Column(
        children: [
          _buildHeader(),
          const Expanded(
            child: Center(
              child: Text(
                'No current exercise step.',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  color: Colors.white70,
                ),
              ),
            ),
          ),
        ],
      );
    }

    final contentWidth = MediaQuery.sizeOf(context).width - 24;
    final imageHeight = contentWidth * (11 / 16);
    final exerciseCount = _workoutDetail?.exercises.length ?? 0;
    final exerciseIndex =
        _workoutDetail?.exercises.indexWhere(
          (exercise) => exercise.orderNo == nextStep.orderNo,
        ) ??
        -1;
    final exercisePosition = exerciseIndex >= 0
        ? exerciseIndex + 1
        : nextStep.orderNo;
    final isLastSetForExercise = nextStep.nextSetNumber >= nextStep.targetSets;
    final actionLabel = isLastSetForExercise
        ? 'Log set and continue'
        : 'Log set';
    final imageUrl = _pickImage(detail, currentExercise);
    final instructions = detail?.instructions.isNotEmpty == true
        ? detail!.instructions
        : const [
            'Move with control and maintain a stable starting position.',
            'Stay inside the prescribed rep range for each completed set.',
            'Use the recommended rest time before moving to the next set.',
          ];

    return Column(
      children: [
        _buildHeader(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.xl),
                  child: AspectRatio(
                    aspectRatio: 16 / 11,
                    child: AppNetworkImage(
                      imageUrl: imageUrl,
                      cacheWidth: contentWidth,
                      cacheHeight: imageHeight,
                      fallback: Assets.images.workout.workout.svg(
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s18),
                Text(
                  currentExercise.name.toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.s10),
                _InfoBanner(
                  label: exerciseCount > 0
                      ? 'Exercise $exercisePosition of $exerciseCount'
                      : 'Exercise $exercisePosition',
                  value: isLastSetForExercise
                      ? 'This is the final set for this exercise. After logging it, the next exercise opens automatically.'
                      : 'Finish all sets here before moving to the next exercise.',
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  _buildLead(detail, nextStep),
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    height: 1.45,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _InfoCard(
                        label: 'Set',
                        value:
                            '${nextStep.nextSetNumber}/${nextStep.targetSets}',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s10),
                    Expanded(
                      child: _InfoCard(
                        label: 'Rep range',
                        value: '${nextStep.minReps}-${nextStep.maxReps}',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s10),
                    Expanded(
                      child: _InfoCard(
                        label: 'Rest',
                        value: '${nextStep.restSeconds}s',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if ((nextStep.tempo ?? '').trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _InfoBanner(label: 'Tempo', value: nextStep.tempo!),
                  ),
                _AdjustCard(
                  title: 'Log this set',
                  children: [
                    _StepperRow(
                      label: 'Reps completed',
                      value: _repsCompleted.toString(),
                      onDecrement: _isSubmitting
                          ? null
                          : () => setState(
                              () => _repsCompleted = math.max(
                                0,
                                _repsCompleted - 1,
                              ),
                            ),
                      onIncrement: _isSubmitting
                          ? null
                          : () => setState(() => _repsCompleted += 1),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _TargetStatusBanner(
                      status: _targetStatusFor(nextStep),
                      minReps: nextStep.minReps,
                      maxReps: nextStep.maxReps,
                      repsCompleted: _repsCompleted,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _StepperRow(
                      label: 'Weight (kg)',
                      value: _formatWeight(_weightKg),
                      onDecrement: _isSubmitting
                          ? null
                          : () => setState(
                              () => _weightKg = math.max(0, _weightKg - 2.5),
                            ),
                      onIncrement: _isSubmitting
                          ? null
                          : () => setState(() => _weightKg += 2.5),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Builder(
                  builder: (_) {
                    final supported = AiExerciseMapper.isSupported(
                      currentExercise.name,
                    );
                    return _AiCameraCheckCard(
                      exerciseName: currentExercise.name,
                      isSupported: supported,
                      onTap: (!supported || _isSubmitting)
                          ? null
                          : _openAiCameraCheck,
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.s18),
                ...instructions.map(
                  (step) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '\u2022',
                          style: TextStyle(
                            fontFamily: 'Barlow',
                            fontSize: 16,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            step,
                            style: const TextStyle(
                              fontFamily: 'Barlow',
                              fontSize: 14,
                              height: 1.45,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s26),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _isSubmitting ? null : _logCurrentSet,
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
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            actionLabel,
                            style: const TextStyle(
                              fontFamily: 'Barlow',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _isSubmitting ? null : _finishSession,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                      ),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.xl),
                      ),
                    ),
                    child: const Text(
                      'Finish workout',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    final sessionTitle = _activeSession?.session?.workoutTitle;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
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
                size: 20,
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  _formatDuration(_elapsed),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                if (sessionTitle != null && sessionTitle.trim().isNotEmpty)
                  Text(
                    sessionTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: Colors.white60,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
        ],
      ),
    );
  }

  String _buildLead(ExerciseDetail? detail, WorkoutSessionNextStep nextStep) {
    final pieces = [
      detail?.force,
      detail?.mechanic,
      detail?.category,
      detail?.primaryMuscles.isNotEmpty == true
          ? detail!.primaryMuscles.join(', ')
          : null,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).toList();

    if (pieces.isEmpty) {
      return 'Complete set ${nextStep.nextSetNumber} inside the target rep range and keep the prescribed tempo.';
    }
    return pieces.join(', ');
  }

  String? _pickImage(ExerciseDetail? detail, ExerciseSummary currentExercise) {
    if (detail != null && detail.images.isNotEmpty) {
      return ApiService.resolveImageUrl(detail.images.first);
    }
    return ApiService.resolveImageUrl(
      detail?.imageUrl ?? currentExercise.imageUrl,
    );
  }

  Future<void> _logCurrentSet() async {
    final activeSession = _activeSession;
    final nextStep = activeSession?.nextStep;
    final session = activeSession?.session;
    if (nextStep == null || session == null) return;

    final startedAt = _stepStartedAt ?? DateTime.now();
    final elapsedSeconds = math.max(
      1,
      DateTime.now().difference(startedAt).inSeconds,
    );

    setState(() => _isSubmitting = true);
    try {
      final result = await ApiService.logWorkoutSet(
        sessionId: session.sessionId,
        weightKg: _weightKg,
        repsCompleted: _repsCompleted,
        timeTakenSeconds: elapsedSeconds,
      );

      if (!mounted) return;
      if (result.isFinished) {
        _openSummary(session.sessionId);
        return;
      }

      final movedToNextExercise =
          result.nextStep != null &&
          result.nextStep!.orderNo != nextStep.orderNo;
      await _loadSession(showLoading: false);
      if (movedToNextExercise && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Next exercise: ${result.nextStep!.exerciseName}'),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Unable to log set. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _finishSession() async {
    final sessionId = _activeSession?.session?.sessionId;
    if (sessionId == null) return;

    final nextStep = _activeSession?.nextStep;
    if (nextStep != null) {
      final decision = await _showFinishWorkoutDialog(nextStep);
      if (!mounted || decision == null) return;
      if (decision == _FinishWorkoutDecision.logCurrentSet) {
        await _logCurrentSet();
        final refreshedSessionId = _activeSession?.session?.sessionId;
        if (!mounted || refreshedSessionId == null) return;
        if (_activeSession?.isFinished == true ||
            _activeSession?.nextStep == null) {
          return;
        }
        await _finishSessionNow(refreshedSessionId);
        return;
      }
    }

    await _finishSessionNow(sessionId);
  }

  Future<_FinishWorkoutDecision?> _showFinishWorkoutDialog(
    WorkoutSessionNextStep nextStep,
  ) {
    final status = _targetStatusFor(nextStep);
    return showDialog<_FinishWorkoutDecision>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Log current set?',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        content: Text(
          'You have $_repsCompleted reps selected for set ${nextStep.nextSetNumber}/${nextStep.targetSets} '
          '(${status.label.toLowerCase()}). Log it before finishing so these reps count in your workout summary?',
          style: const TextStyle(
            fontFamily: 'Barlow',
            height: 1.35,
            color: Colors.white70,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(
              context,
            ).pop(_FinishWorkoutDecision.finishWithoutLogging),
            child: const Text('Finish without logging'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(_FinishWorkoutDecision.logCurrentSet),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Log set and finish'),
          ),
        ],
      ),
    );
  }

  Future<void> _finishSessionNow(int sessionId) async {
    setState(() => _isSubmitting = true);
    try {
      await ApiService.finishWorkoutSession(sessionId);
      ChallengeSyncService.syncWorkoutCompletion(
        note: 'Completed workout session $sessionId',
      ).ignore();
      if (!mounted) return;
      _openSummary(sessionId);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Unable to finish workout session. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _openSummary(int sessionId) {
    _timer?.cancel();
    Navigator.of(context).pushReplacement(
      softFadeSlideRoute(WorkoutSummaryScreen(sessionId: sessionId)),
    );
  }

  Future<void> _openAiCameraCheck() async {
    final exerciseName = _currentExercise?.name ?? '';
    final aiKey = AiExerciseMapper.mapToAiKey(exerciseName);
    if (aiKey == null) return;

    final hasAccess = await ensurePremiumFeatureAccess(
      context,
      featureKey: premiumFeatureAiFormCheck,
      sourceLabel: 'AI form check',
    );
    if (!hasAccess || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      final workoutToken = await ApiService.ensureWorkoutToken();
      final wsUrl = await ApiService.getWorkoutLiveWSUrl(
        workoutToken: workoutToken,
        exercise: aiKey,
      );
      if (!mounted) return;
      final result = await Navigator.of(context).push<AiCameraSessionResult>(
        MaterialPageRoute(
          builder: (_) => AiCameraScreen(
            wsUrl: wsUrl,
            workoutToken: workoutToken,
            exerciseKey: aiKey,
            exerciseName: exerciseName,
          ),
        ),
      );
      if (!mounted) return;
      if (result != null) {
        setState(() => _repsCompleted = result.reps);
        await _saveAiSession(
          aiKey: aiKey,
          workoutToken: workoutToken,
          result: result,
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback:
                  'Unable to start AI form check right now. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _saveAiSession({
    required String aiKey,
    required String workoutToken,
    required AiCameraSessionResult result,
  }) async {
    final durationMs = result.endedAt
        .difference(result.startedAt)
        .inMilliseconds;
    final session = WorkoutTrackingSession(
      clientSessionId: _generateClientSessionId(),
      exercise: aiKey,
      startedAt: result.startedAt.toUtc().toIso8601String(),
      endedAt: result.endedAt.toUtc().toIso8601String(),
      configVersion: '',
      summary: WorkoutTrackingSessionSummary(
        totalReps: result.reps,
        durationMs: durationMs,
        avgFps: result.avgFps,
      ),
      timeline: result.timeline,
      kpis: result.violationsAggregate.isEmpty
          ? null
          : {'violations': result.violationsAggregate},
    );
    try {
      await ApiService.upsertWorkoutTrackingSession(
        workoutToken: workoutToken,
        session: session,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'AI detected ${result.reps} reps. Review and tap Log set to count them.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              e,
              fallback:
                  'Unable to save AI form check data right now. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  String _generateClientSessionId() {
    final rand = math.Random.secure();
    String hex(int bytes) {
      final buf = StringBuffer();
      for (var i = 0; i < bytes; i++) {
        buf.write(rand.nextInt(256).toRadixString(16).padLeft(2, '0'));
      }
      return buf.toString();
    }

    return '${hex(4)}-${hex(2)}-${hex(2)}-${hex(2)}-${hex(6)}';
  }

  static String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String _formatWeight(double value) {
    if (value == value.roundToDouble()) {
      return value.round().toString();
    }
    return value.toStringAsFixed(1);
  }

  _SetTargetStatus _targetStatusFor(WorkoutSessionNextStep nextStep) {
    if (_repsCompleted < nextStep.minReps) return _SetTargetStatus.below;
    if (nextStep.maxReps > 0 && _repsCompleted > nextStep.maxReps) {
      return _SetTargetStatus.exceeded;
    }
    return _SetTargetStatus.onTarget;
  }
}

enum _FinishWorkoutDecision { finishWithoutLogging, logCurrentSet }

enum _SetTargetStatus {
  below(
    label: 'Below target',
    icon: Icons.trending_down_rounded,
    color: Color(0xFFFFA62B),
  ),
  onTarget(
    label: 'On target',
    icon: Icons.check_circle_outline_rounded,
    color: AppColors.primary,
  ),
  exceeded(
    label: 'Exceeded target',
    icon: Icons.trending_up_rounded,
    color: Color(0xFF48D597),
  );

  final String label;
  final IconData icon;
  final Color color;

  const _SetTargetStatus({
    required this.label,
    required this.icon,
    required this.color,
  });
}

class _TargetStatusBanner extends StatelessWidget {
  final _SetTargetStatus status;
  final int minReps;
  final int maxReps;
  final int repsCompleted;

  const _TargetStatusBanner({
    required this.status,
    required this.minReps,
    required this.maxReps,
    required this.repsCompleted,
  });

  @override
  Widget build(BuildContext context) {
    final targetText = maxReps > 0
        ? '$minReps-$maxReps reps'
        : '$minReps+ reps';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.s10,
      ),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: status.color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(status.icon, size: 18, color: status.color),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              '${status.label} · $repsCompleted/$targetText',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: status.color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String label;
  final String value;

  const _InfoCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.s14,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 12,
              color: Colors.white60,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  final String label;
  final String value;

  const _InfoBanner({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdjustCard extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _AdjustCard({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadii.r18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.buttonLabel),
          const SizedBox(height: AppSpacing.sm),
          ...children,
        ],
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  const _StepperRow({
    required this.label,
    required this.value,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              color: Colors.white70,
            ),
          ),
        ),
        _StepButton(icon: Icons.remove, onPressed: onDecrement),
        const SizedBox(width: AppSpacing.s10),
        SizedBox(
          width: 52,
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.s10),
        _StepButton(icon: Icons.add, onPressed: onIncrement),
      ],
    );
  }
}

class _AiCameraCheckCard extends StatelessWidget {
  final String exerciseName;
  final bool isSupported;
  final VoidCallback? onTap;

  const _AiCameraCheckCard({
    required this.exerciseName,
    required this.isSupported,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    final title = isSupported ? 'Check form with AI' : 'AI form check';
    final subtitle = isSupported
        ? 'Point your camera at yourself to track reps and form for $exerciseName.'
        : 'Not available for this exercise. Supported: squat, push-up, pull-up, and bicep curl.';

    final gradient = isSupported
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.primary.withValues(alpha: disabled ? 0.25 : 0.85),
              AppColors.primary.withValues(alpha: disabled ? 0.15 : 0.55),
            ],
          )
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.08),
              Colors.white.withValues(alpha: 0.04),
            ],
          );

    final iconBgAlpha = isSupported ? 0.18 : 0.10;
    final iconColor = isSupported ? Colors.white : Colors.white60;
    final titleColor = isSupported ? Colors.white : Colors.white70;
    final subtitleColor = isSupported ? Colors.white70 : Colors.white54;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.r18),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.r18),
            gradient: gradient,
            border: Border.all(
              color: Colors.white.withValues(alpha: isSupported ? 0.12 : 0.06),
            ),
          ),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: iconBgAlpha),
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                ),
                child: Icon(
                  isSupported
                      ? Icons.videocam_outlined
                      : Icons.videocam_off_outlined,
                  color: iconColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 12,
                        height: 1.35,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSupported) ...[
                const SizedBox(width: AppSpacing.xs),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: Colors.white70,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;

  const _StepButton({required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(AppRadii.lg),
      child: Ink(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        child: Icon(icon, color: Colors.white),
      ),
    );
  }
}
