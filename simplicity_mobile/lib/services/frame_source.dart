import 'dart:async';
import 'dart:developer' as developer;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'ai_frame_encoder.dart';

/// Provides an encoded-JPEG stream and an optional preview widget.
/// Inject [ReplayFrameSource] in tests; the default [LiveCameraFrameSource]
/// wraps the real camera.
abstract class FrameSource {
  /// Initialise the underlying resource (camera, timer, …). Throws on failure.
  Future<void> initialize();

  /// Stream of JPEG-encoded frames ready to send to the pose WS server.
  Stream<Uint8List> get encodedFrames;

  /// Optional camera-preview widget; null for sources that have no viewfinder
  /// (e.g. [ReplayFrameSource]).
  Widget? get previewWidget;

  Future<void> dispose();
}

// ---------------------------------------------------------------------------
// Live implementation
// ---------------------------------------------------------------------------

/// Wraps CameraController + encoding pipeline. Moved here from AiCameraScreen
/// so the screen becomes testable by injecting a [ReplayFrameSource].
class LiveCameraFrameSource implements FrameSource {
  static const _targetFrameInterval = Duration(milliseconds: 100); // 10 fps
  static const _logTag = 'AiCam';

  CameraController? _controller;
  final StreamController<Uint8List> _frameController =
      StreamController<Uint8List>.broadcast();
  DateTime? _lastFrameSentAt;
  bool _isEncoding = false;
  bool _disposed = false;
  bool _firstFrameLogged = false;

  @override
  Future<void> initialize() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) throw Exception('No camera available on this device');

    // Prefer back camera — side-propped phone for pushup/squat recording.
    final chosen = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );

    developer.log(
      'LiveCameraFrameSource: lens=${chosen.lensDirection.name} '
      'sensorOrientation=${chosen.sensorOrientation}',
      name: _logTag,
    );

    final controller = CameraController(
      chosen,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: defaultTargetPlatform == TargetPlatform.iOS
          ? ImageFormatGroup.bgra8888
          : ImageFormatGroup.yuv420,
    );

    await controller.initialize();
    if (_disposed) {
      await controller.dispose();
      return;
    }
    _controller = controller;
    await controller.startImageStream(_onCameraImage);
  }

  Future<void> _onCameraImage(CameraImage image) async {
    if (_disposed || _isEncoding || _frameController.isClosed) return;
    final now = DateTime.now();
    final last = _lastFrameSentAt;
    if (last != null && now.difference(last) < _targetFrameInterval) return;

    _isEncoding = true;
    _lastFrameSentAt = now;
    try {
      final controller = _controller;
      if (controller == null) return;
      final sensorOrientation = controller.description.sensorOrientation;
      final isFront =
          controller.description.lensDirection == CameraLensDirection.front;
      final rotationDegrees = _rotationForPortraitFrame(controller.description);
      final previewSize = controller.value.previewSize;

      if (!_firstFrameLogged) {
        _firstFrameLogged = true;
        developer.log(
          'first frame src=${image.width}x${image.height} '
          'preview=${previewSize?.width ?? 0}x${previewSize?.height ?? 0} '
          'format=${image.format.group.name} planes=${image.planes.length} '
          'sensor=$sensorOrientation rotation=$rotationDegrees '
          'lens=${controller.description.lensDirection.name} mirror=$isFront',
          name: _logTag,
        );
      }

      final request = FrameEncodeRequest.fromCameraImage(
        image,
        rotationDegrees: rotationDegrees,
        mirror: isFront,
        targetWidth: 0,
        targetHeight: 0,
      );
      final jpeg = await compute(encodeCameraFrame, request);
      if (!_disposed && !_frameController.isClosed && jpeg != null) {
        _frameController.add(jpeg);
      }
    } catch (e, s) {
      developer.log(
        'LiveCameraFrameSource encode error: $e',
        name: _logTag,
        error: e,
        stackTrace: s,
      );
    } finally {
      _isEncoding = false;
    }
  }

  @override
  Stream<Uint8List> get encodedFrames => _frameController.stream;

  @override
  Widget? get previewWidget {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return null;
    final previewSize = ctrl.value.previewSize;
    if (previewSize == null) return CameraPreview(ctrl);

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: previewSize.width,
          height: previewSize.height,
          child: CameraPreview(ctrl),
        ),
      ),
    );
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _frameController.close();
    final ctrl = _controller;
    _controller = null;
    if (ctrl != null) {
      if (ctrl.value.isStreamingImages) {
        await ctrl.stopImageStream().catchError((_) {});
      }
      await ctrl.dispose();
    }
  }

  int _rotationForPortraitFrame(CameraDescription description) {
    final sensor = description.sensorOrientation % 360;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return 0;
    }
    if (description.lensDirection == CameraLensDirection.front) {
      return (360 - sensor) % 360;
    }
    return sensor;
  }
}

// ---------------------------------------------------------------------------
// Test double
// ---------------------------------------------------------------------------

/// Replays a fixed list of pre-encoded JPEG frames on a repeating timer.
/// Pass synthetic frames generated with the `image` package in tests so no
/// real camera or asset bundle is needed.
class ReplayFrameSource implements FrameSource {
  final List<Uint8List> frames;
  final Duration interval;

  final StreamController<Uint8List> _controller =
      StreamController<Uint8List>.broadcast();
  Timer? _timer;
  int _idx = 0;

  ReplayFrameSource({
    required this.frames,
    this.interval = const Duration(milliseconds: 100),
  });

  @override
  Future<void> initialize() async {
    if (frames.isEmpty) return;
    _timer = Timer.periodic(interval, (_) {
      if (!_controller.isClosed) {
        _controller.add(frames[_idx % frames.length]);
        _idx++;
      }
    });
  }

  @override
  Stream<Uint8List> get encodedFrames => _controller.stream;

  @override
  Widget? get previewWidget => null;

  @override
  Future<void> dispose() async {
    _timer?.cancel();
    if (!_controller.isClosed) await _controller.close();
  }
}
