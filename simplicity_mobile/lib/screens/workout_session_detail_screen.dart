import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/screens/workout_summary_screen.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';

class WorkoutSessionDetailScreen extends StatefulWidget {
  final ExerciseSummary exercise;
  final List<ExerciseSummary> sessionExercises;

  const WorkoutSessionDetailScreen({
    super.key,
    required this.exercise,
    this.sessionExercises = const [],
  });

  @override
  State<WorkoutSessionDetailScreen> createState() =>
      _WorkoutSessionDetailScreenState();
}

class _WorkoutSessionDetailScreenState
    extends State<WorkoutSessionDetailScreen> {
  late Future<ExerciseDetail> _detailFuture;
  late Duration _elapsed;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _elapsed = const Duration(seconds: 10);
    _detailFuture = ApiService.getExerciseDetail(widget.exercise.id);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsed += const Duration(seconds: 1));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111315),
      body: SafeArea(
        child: FutureBuilder<ExerciseDetail>(
          future: _detailFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return _buildLoading();
            }
            if (snapshot.hasError) {
              return _buildError(snapshot.error.toString());
            }
            return _buildContent(snapshot.data!);
          },
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return Column(
      children: [
        _buildHeader(),
        const Expanded(
          child: Center(
            child: CircularProgressIndicator(color: Color(0xFFDD0426)),
          ),
        ),
      ],
    );
  }

  Widget _buildError(String message) {
    return Column(
      children: [
        _buildHeader(),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                message,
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

  Widget _buildContent(ExerciseDetail detail) {
    final imageUrl = _pickImage(detail);
    final contentWidth = MediaQuery.sizeOf(context).width - 24;
    final imageHeight = contentWidth * (11 / 16);
    final instructions = detail.instructions.isEmpty
        ? const [
            'Stand tall with feet together and arms at sides.',
            'Slightly bend knees and jump feet out wide.',
            'Raise arms overhead until hands nearly touch.',
            'Land softly and return to the starting position.',
          ]
        : detail.instructions;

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
                  borderRadius: BorderRadius.circular(14),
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
                const SizedBox(height: 18),
                Text(
                  detail.name.toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _buildLead(detail),
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    height: 1.45,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 10),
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
                        const SizedBox(width: 8),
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
                const SizedBox(height: 26),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => _finishSession(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDD0426),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Finish',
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: const Icon(
              Icons.arrow_back_ios_new,
              color: Colors.white,
              size: 20,
            ),
          ),
          Expanded(
            child: Text(
              _formatDuration(_elapsed),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 20),
        ],
      ),
    );
  }

  String _buildLead(ExerciseDetail detail) {
    final pieces = [
      detail.force,
      detail.mechanic,
      detail.category,
      detail.primaryMuscles.isNotEmpty
          ? detail.primaryMuscles.join(', ')
          : null,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).toList();
    if (pieces.isEmpty) {
      return 'Keep your form controlled, brace your core, and move with steady rhythm throughout the exercise.';
    }
    return pieces.join(', ');
  }

  String? _pickImage(ExerciseDetail detail) {
    if (detail.images.isNotEmpty) {
      return ApiService.resolveImageUrl(detail.images.first);
    }
    return ApiService.resolveImageUrl(detail.imageUrl);
  }

  void _finishSession(BuildContext context) {
    _timer?.cancel();
    final exercises = widget.sessionExercises.isEmpty
        ? [widget.exercise]
        : widget.sessionExercises.take(3).toList();
    final items = exercises.asMap().entries.map((entry) {
      return WorkoutSummaryItem(
        exercise: entry.value,
        sets: entry.key + 2,
        reps: 1,
      );
    }).toList();

    Navigator.of(context).pushReplacement(
      softFadeSlideRoute(
        WorkoutSummaryScreen(
          workoutTime: _elapsed,
          completedAt: DateTime.now(),
          items: items,
        ),
      ),
    );
  }

  static String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
