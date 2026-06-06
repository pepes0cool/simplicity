import 'dart:async';
import 'dart:convert';

import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:simplicity_mobile/services/ai_camera_settings.dart';
import 'package:simplicity_mobile/services/ai_feedback_controller.dart';
import 'package:simplicity_mobile/services/frame_source.dart';
import 'package:simplicity_mobile/services/haptic_engine.dart';
import 'package:simplicity_mobile/services/pose_ws_client.dart';
import 'package:simplicity_mobile/services/voice_engine.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';

class AiCameraSessionResult {
  final int reps;
  final double avgFps;
  final DateTime startedAt;
  final DateTime endedAt;
  final List<Map<String, dynamic>> timeline;
  final List<String> violationsAggregate;

  const AiCameraSessionResult({
    required this.reps,
    required this.avgFps,
    required this.startedAt,
    required this.endedAt,
    required this.timeline,
    required this.violationsAggregate,
  });
}

class AiCameraScreen extends StatefulWidget {
  final String wsUrl;
  final String workoutToken;
  final String exerciseKey;
  final String exerciseName;

  // Injectable dependencies — null → live implementations created internally.
  final FrameSource? frameSource;
  final PoseWsClient? poseWsClient;
  final VoiceEngine? voiceEngine;
  final HapticEngine? hapticEngine;

  const AiCameraScreen({
    super.key,
    required this.wsUrl,
    required this.workoutToken,
    required this.exerciseKey,
    required this.exerciseName,
    this.frameSource,
    this.poseWsClient,
    this.voiceEngine,
    this.hapticEngine,
  });

  @override
  State<AiCameraScreen> createState() => _AiCameraScreenState();
}

enum _ErrorKind { generic, permissionDenied, wsFailed }

class _AiCameraScreenState extends State<AiCameraScreen> {
  static const _calibrationDelay = Duration(seconds: 2);
  static const _noPoseHintDelay = Duration(seconds: 5);
  static const _maxReconnectAttempts = 3;

  // Injected (or created) collaborators.
  FrameSource? _frameSource;
  PoseWsClient? _poseWsClient;
  AiFeedbackController? _feedback;

  StreamSubscription<Uint8List>? _frameSubscription;
  StreamSubscription<Map<String, dynamic>>? _wsSubscription;

  AiCameraSettings _settings = const AiCameraSettings.defaults();

  bool _isCalibrating = true;
  bool _isDisposed = false;
  bool _showNoPoseHint = false;
  bool _showVoiceUnavailable = false;
  String? _errorMessage;
  _ErrorKind _errorKind = _ErrorKind.generic;

  bool _isReconnecting = false;
  int _reconnectAttempt = 0;
  Timer? _reconnectTimer;
  Timer? _noPoseTimer;

  DateTime? _lastPoseAt;
  DateTime? _streamStartedAt;
  Timer? _calibrationTimer;

  Uint8List? _overlayBytes;
  int _reps = 0;
  String _formStatus = 'observing';
  List<String> _violations = const [];
  String? _lastSpokenViolation;
  String _lastSpokenStatus = 'observing';

  DateTime? _sessionStartedAt;
  int _poseFramesReceived = 0;
  final List<Map<String, dynamic>> _timeline = [];
  final Set<String> _aggregateViolations = <String>{};

  @override
  void initState() {
    super.initState();
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );
    _bootstrap();
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(SystemChrome.setPreferredOrientations(DeviceOrientation.values));
    _calibrationTimer?.cancel();
    _reconnectTimer?.cancel();
    _noPoseTimer?.cancel();
    _wsSubscription?.cancel();
    _frameSubscription?.cancel();
    _poseWsClient?.close();
    _feedback?.dispose();
    _frameSource?.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    try {
      _settings = await AiCameraSettings.load();
      _feedback = AiFeedbackController(
        voiceEnabled: _settings.voiceEnabled,
        hapticEnabled: _settings.hapticEnabled,
        voiceEngine: widget.voiceEngine,
        hapticEngine: widget.hapticEngine,
      );
      // Pre-warm TTS engine in parallel with camera init. The memoised init()
      // in AiFeedbackController means concurrent calls from onRep() won't race.
      unawaited(
        _feedback!.init().then((_) {
          if (!_isDisposed && !_feedback!.voiceEnabled) return;
          // Show a one-time badge if TTS engine is missing on Android.
          final voiceEngine = widget.voiceEngine;
          if (voiceEngine != null && !voiceEngine.isAvailable) {
            if (mounted) setState(() => _showVoiceUnavailable = true);
          }
        }),
      );

      _frameSource = widget.frameSource ?? LiveCameraFrameSource();
      await _frameSource!.initialize();
      if (_isDisposed) return;

      _poseWsClient = widget.poseWsClient ?? LivePoseWsClient();
      await _connectWebSocket();
      if (_isDisposed) return;

      _frameSubscription = _frameSource!.encodedFrames.listen(_onEncodedFrame);
      _streamStartedAt = DateTime.now();
      _calibrationTimer = Timer(_calibrationDelay, () {
        if (!mounted) return;
        setState(() => _isCalibrating = false);
      });
      _startNoPoseWatcher();

      if (!mounted) return;
      setState(() {});
    } catch (error) {
      _mapAndFailBootstrap(error);
    }
  }

  String _effectiveWsUrl() {
    if (_settings.overlayEnabled) return widget.wsUrl;
    final uri = Uri.parse(widget.wsUrl);
    final params = Map<String, String>.from(uri.queryParameters);
    params['overlay'] = 'false';
    return uri.replace(queryParameters: params).toString();
  }

  Future<void> _connectWebSocket() async {
    await _wsSubscription?.cancel();
    _wsSubscription = null;

    await _poseWsClient!.connect(_effectiveWsUrl(), widget.workoutToken);

    _wsSubscription = _poseWsClient!.messages.listen(
      _onWsMessage,
      onError: (Object error, StackTrace stack) {
        if (!_isDisposed) _handleWsDrop();
      },
      onDone: _handleOnDone,
      cancelOnError: true,
    );
  }

  void _handleOnDone() {
    if (_isDisposed) return;
    _wsSubscription = null;
    final code = _poseWsClient?.closeCode;
    if (code == 4401) {
      _fail(
        'AI service rejected the auth token. Please try again.',
        kind: _ErrorKind.wsFailed,
      );
      return;
    }
    _handleWsDrop();
  }

  void _handleWsDrop() {
    if (_isDisposed) return;
    if (_reconnectAttempt >= _maxReconnectAttempts - 1) {
      _fail(
        'Could not reconnect to the AI service. Your reps were preserved.',
        kind: _ErrorKind.wsFailed,
      );
      return;
    }
    _reconnectAttempt += 1;
    final backoffSeconds = 1 << (_reconnectAttempt - 1); // 1s, 2s
    setState(() => _isReconnecting = true);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: backoffSeconds), _reconnectNow);
  }

  Future<void> _reconnectNow() async {
    if (_isDisposed) return;
    try {
      await _connectWebSocket();
      if (_isDisposed) return;
      setState(() => _isReconnecting = false);
    } catch (error) {
      _handleWsDrop();
    }
  }

  Future<void> _manualRetry() async {
    if (_isDisposed) return;
    _reconnectAttempt = 0;
    setState(() {
      _errorMessage = null;
      _errorKind = _ErrorKind.generic;
      _isReconnecting = true;
    });
    await _reconnectNow();
  }

  void _stopWithPartial() {
    if (_reps > 0) {
      _finish();
    } else {
      Navigator.of(context).pop();
    }
  }

  void _startNoPoseWatcher() {
    _noPoseTimer?.cancel();
    _noPoseTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isDisposed || !mounted) return;
      if (_isCalibrating) return;
      final last = _lastPoseAt;
      final start = _streamStartedAt ?? DateTime.now();
      final reference = last ?? start;
      final stale = DateTime.now().difference(reference) > _noPoseHintDelay;
      if (stale != _showNoPoseHint) {
        setState(() => _showNoPoseHint = stale);
      }
      if (stale && _formStatus != 'no_pose' && last != null) {
        setState(() => _formStatus = 'no_pose');
      }
    });
  }

  void _onEncodedFrame(Uint8List jpeg) {
    if (_isDisposed || _isCalibrating || _isReconnecting) return;
    _poseWsClient?.send(jpeg);
  }

  void _onWsMessage(Map<String, dynamic> decoded) {
    if (!mounted) return;
    try {
      final serverErr = decoded['error'];
      if (serverErr != null) return;

      final overlay = decoded['overlay_jpeg'];
      Uint8List? overlayBytes;
      if (overlay is String && overlay.startsWith('data:image/')) {
        final commaIndex = overlay.indexOf(',');
        if (commaIndex > 0) {
          overlayBytes = base64Decode(overlay.substring(commaIndex + 1));
        }
      }

      final formStatus = decoded['form_status']?.toString() ?? 'observing';
      final reps = (decoded['reps'] as num?)?.toInt() ?? _reps;
      final violations = (decoded['violations'] as List?)
          ?.map((e) => e.toString())
          .toList(growable: false);

      final now = DateTime.now();
      _lastPoseAt = now;
      _sessionStartedAt ??= now;
      _poseFramesReceived++;
      final prevReps = _reps;
      final vList = violations ?? const <String>[];
      _aggregateViolations.addAll(vList);

      if (reps > prevReps) {
        final startedAt = _sessionStartedAt ?? now;
        for (var rep = prevReps + 1; rep <= reps; rep++) {
          _timeline.add({
            'timestamp_ms': now.difference(startedAt).inMilliseconds,
            'form_status': formStatus,
            'rep': rep,
            if (vList.isNotEmpty) 'violations': List<String>.from(vList),
          });
        }
        unawaited(_announceRepRange(prevReps + 1, reps));
      }

      _maybySpeakFormCue(formStatus, vList);

      setState(() {
        if (_settings.overlayEnabled && overlayBytes != null) {
          _overlayBytes = overlayBytes;
        }
        _reps = reps;
        _formStatus = formStatus;
        _violations = vList;
        if (_showNoPoseHint) _showNoPoseHint = false;
      });
    } catch (_) {}
  }

  Future<void> _announceRepRange(int firstRep, int lastRep) async {
    final feedback = _feedback;
    if (feedback == null) return;
    for (var rep = firstRep; rep <= lastRep; rep++) {
      if (_isDisposed) return;
      await feedback.onRep(rep);
    }
  }

  void _maybySpeakFormCue(String formStatus, List<String> violations) {
    if (_feedback == null || !_settings.voiceEnabled) return;
    final isBad =
        formStatus == 'bad' || formStatus == 'warn' || formStatus == 'warning';
    if (!isBad) {
      _lastSpokenStatus = formStatus;
      return;
    }
    final leadingViolation = violations.isNotEmpty ? violations.first : null;
    if (leadingViolation != null && leadingViolation != _lastSpokenViolation) {
      _lastSpokenViolation = leadingViolation;
      _lastSpokenStatus = formStatus;
      unawaited(_feedback!.onCue(_prettyLabel(leadingViolation)));
      return;
    }
    if (_lastSpokenStatus != formStatus) {
      _lastSpokenStatus = formStatus;
      final cue = formStatus == 'bad' ? 'fix your form' : 'watch your form';
      unawaited(_feedback!.onCue(cue));
    }
  }

  void _fail(String message, {_ErrorKind kind = _ErrorKind.generic}) {
    if (_isDisposed) return;
    setState(() {
      _errorMessage = message;
      _errorKind = kind;
      _isReconnecting = false;
    });
  }

  void _mapAndFailBootstrap(Object error) {
    final text = error.toString();
    if (text.contains('CameraAccessDenied') ||
        text.contains('CameraAccessDeniedWithoutPrompt')) {
      _fail(
        'Camera permission is required for AI form check. '
        'Enable camera access in Settings to continue.',
        kind: _ErrorKind.permissionDenied,
      );
      return;
    }
    if (text.contains('CameraAccessRestricted')) {
      _fail('Camera access is restricted on this device.');
      return;
    }
    _fail('Could not start the camera. Please try again.');
  }

  void _cancel() => Navigator.of(context).pop();

  void _finish() {
    final endedAt = DateTime.now();
    final startedAt = _sessionStartedAt ?? endedAt;
    final durationSeconds =
        endedAt.difference(startedAt).inMilliseconds / 1000.0;
    final avgFps = durationSeconds > 0
        ? _poseFramesReceived / durationSeconds
        : 0.0;
    Navigator.of(context).pop(
      AiCameraSessionResult(
        reps: _reps,
        avgFps: avgFps,
        startedAt: startedAt,
        endedAt: endedAt,
        timeline: List<Map<String, dynamic>>.from(_timeline),
        violationsAggregate: _aggregateViolations.toList(),
      ),
    );
  }

  Future<void> _openSettingsSheet() async {
    final updated = await showModalBottomSheet<AiCameraSettings>(
      context: context,
      backgroundColor: const Color(0xFF16181C),
      isScrollControlled: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SettingsSheet(current: _settings),
    );
    if (updated == null || _isDisposed) return;
    final overlayChanged = updated.overlayEnabled != _settings.overlayEnabled;
    setState(() {
      _settings = updated;
      if (!updated.overlayEnabled) _overlayBytes = null;
    });
    _feedback?.updateToggles(
      voice: updated.voiceEnabled,
      haptic: updated.hapticEnabled,
    );
    unawaited(updated.save());
    if (overlayChanged) {
      _reconnectAttempt = 0;
      setState(() => _isReconnecting = true);
      await _reconnectNow();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildCameraLayer(),
            _buildTopBar(),
            if (_errorMessage == null) _buildHud(),
            if (_errorMessage == null && _isReconnecting)
              _buildReconnectBanner(),
            if (_errorMessage == null &&
                _showNoPoseHint &&
                !_isCalibrating &&
                !_isReconnecting)
              _buildNoPoseHint(),
            if (_isCalibrating && _errorMessage == null) _buildCalibration(),
            if (_showVoiceUnavailable && _errorMessage == null)
              _buildVoiceUnavailableBadge(),
            if (_errorMessage != null) _buildError(),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraLayer() {
    final overlay = _overlayBytes;
    if (_settings.overlayEnabled && overlay != null) {
      return Image.memory(overlay, gaplessPlayback: true, fit: BoxFit.cover);
    }
    return _frameSource?.previewWidget ??
        const Center(child: CircularProgressIndicator(color: Colors.white));
  }

  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.s10,
          AppSpacing.md,
          AppSpacing.s14,
        ),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xCC000000), Colors.transparent],
          ),
        ),
        child: Row(
          children: [
            _CircleIconButton(icon: Icons.close, onTap: _cancel),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'AI form check',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                  Text(
                    widget.exerciseName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            Tooltip(
              message: 'AI camera settings',
              child: _CircleIconButton(
                icon: Icons.settings,
                onTap: _openSettingsSheet,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHud() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0xE6000000), Colors.transparent],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _RepsBlock(reps: _reps),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: _FormStatusChip(status: _formStatus)),
              ],
            ),
            if (_violations.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _violations
                    .take(3)
                    .map((v) => _ViolationChip(label: _prettyLabel(v)))
                    .toList(),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _cancel,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.xl),
                      ),
                    ),
                    child: const Text(
                      'Stop',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: FilledButton(
                    onPressed: _reps > 0 ? _finish : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      backgroundColor: AppColors.primary,
                      disabledBackgroundColor: Colors.white24,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.xl),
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
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReconnectBanner() {
    return Positioned(
      top: 80,
      left: AppSpacing.md,
      right: AppSpacing.md,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Reconnecting… (attempt $_reconnectAttempt of '
                '$_maxReconnectAttempts)',
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoPoseHint() {
    return Positioned(
      top: 80,
      left: AppSpacing.md,
      right: AppSpacing.md,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: const Row(
          children: [
            Icon(Icons.person_search_rounded, color: Colors.white, size: 20),
            SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Step back so your full body is visible.',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVoiceUnavailableBadge() {
    return Positioned(
      top: 80,
      left: AppSpacing.md,
      right: AppSpacing.md,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.volume_off_rounded,
              color: Colors.white70,
              size: 18,
            ),
            const SizedBox(width: AppSpacing.sm),
            const Expanded(
              child: Text(
                'Voice unavailable — install a TTS engine in Settings.',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 12,
                  color: Colors.white70,
                ),
              ),
            ),
            GestureDetector(
              onTap: () => setState(() => _showVoiceUnavailable = false),
              child: const Icon(Icons.close, color: Colors.white54, size: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalibration() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          color: Colors.black.withValues(alpha: 0.35),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 3,
                ),
              ),
              const SizedBox(height: AppSpacing.s14),
              const Text(
                'Hold still, calibrating…',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Step back so your full body fits in frame.',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError() {
    final preservedReps = _reps;
    final showPartial = _errorKind == _ErrorKind.wsFailed && preservedReps > 0;
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.85),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _errorKind == _ErrorKind.permissionDenied
                  ? Icons.lock_outline
                  : Icons.error_outline,
              color: Colors.white70,
              size: 40,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              _errorMessage ?? 'Something went wrong.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 15,
                color: Colors.white,
              ),
            ),
            if (showPartial) ...[
              const SizedBox(height: 6),
              Text(
                '$preservedReps reps recorded.',
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 13,
                  color: Colors.white70,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            ..._buildErrorActions(showPartial),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildErrorActions(bool showPartial) {
    if (_errorKind == _ErrorKind.permissionDenied) {
      return [
        FilledButton(
          onPressed: () => AppSettings.openAppSettings(),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.xl),
            ),
          ),
          child: const Text(
            'Open settings',
            style: TextStyle(fontFamily: 'Barlow', fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Close',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
        ),
      ];
    }

    if (_errorKind == _ErrorKind.wsFailed) {
      return [
        FilledButton(
          onPressed: _manualRetry,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.xl),
            ),
          ),
          child: const Text(
            'Retry',
            style: TextStyle(fontFamily: 'Barlow', fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(
          onPressed: _stopWithPartial,
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.xl),
            ),
          ),
          child: Text(
            showPartial ? 'Stop and save' : 'Stop',
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ];
    }

    return [
      FilledButton(
        onPressed: () => Navigator.of(context).pop(),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.xl),
          ),
        ),
        child: const Text(
          'Close',
          style: TextStyle(fontFamily: 'Barlow', fontWeight: FontWeight.w700),
        ),
      ),
    ];
  }

  String _prettyLabel(String raw) {
    return raw
        .replaceAll('_', ' ')
        .split(' ')
        .where((s) => s.isNotEmpty)
        .map((s) => '${s[0].toUpperCase()}${s.substring(1)}')
        .join(' ');
  }
}

// ---------------------------------------------------------------------------
// Settings sheet
// ---------------------------------------------------------------------------

class _SettingsSheet extends StatefulWidget {
  final AiCameraSettings current;

  const _SettingsSheet({required this.current});

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late AiCameraSettings _draft = widget.current;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const Text(
              'AI camera settings',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _SettingRow(
              title: 'Voice feedback',
              subtitle: 'Speak the rep count and form cues',
              value: _draft.voiceEnabled,
              onChanged: (v) =>
                  setState(() => _draft = _draft.copyWith(voiceEnabled: v)),
            ),
            _SettingRow(
              title: 'Haptic feedback',
              subtitle: 'Light tap on every rep',
              value: _draft.hapticEnabled,
              onChanged: (v) =>
                  setState(() => _draft = _draft.copyWith(hapticEnabled: v)),
            ),
            _SettingRow(
              title: 'Pose overlay',
              subtitle:
                  'Show body-tracking overlay. Turn it off to reduce data use.',
              value: _draft.overlayEnabled,
              onChanged: (v) =>
                  setState(() => _draft = _draft.copyWith(overlayEnabled: v)),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.xl),
                      ),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_draft),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.xl),
                      ),
                    ),
                    child: const Text(
                      'Save',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 12,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppColors.primary,
          ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.18),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _RepsBlock extends StatelessWidget {
  final int reps;

  const _RepsBlock({required this.reps});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Reps',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 12,
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '$reps',
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 40,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            height: 1,
          ),
        ),
      ],
    );
  }
}

class _FormStatusChip extends StatelessWidget {
  final String status;

  const _FormStatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final info = _statusInfo(status);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: info.$1.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: info.$1.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(info.$2, color: info.$1, size: 16),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              info.$3,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: info.$1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  (Color, IconData, String) _statusInfo(String status) {
    switch (status) {
      case 'good':
        return (AppColors.success, Icons.check_circle_outline, 'Good form');
      case 'warn':
      case 'warning':
        return (
          const Color(0xFFE8B730),
          Icons.warning_amber_rounded,
          'Watch your form',
        );
      case 'bad':
        return (AppColors.primaryAccent, Icons.error_outline, 'Fix your form');
      case 'no_pose':
        return (
          Colors.white70,
          Icons.person_off_outlined,
          'No person detected',
        );
      default:
        return (Colors.white70, Icons.remove_red_eye_outlined, 'Observing');
    }
  }
}

class _ViolationChip extends StatelessWidget {
  final String label;

  const _ViolationChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primaryAccent.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }
}
