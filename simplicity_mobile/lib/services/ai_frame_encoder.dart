import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;

class FrameEncodeRequest {
  final int width;
  final int height;
  final int formatCode;
  final List<FrameEncodePlane> planes;
  final int rotationDegrees;
  final bool mirror;
  final int targetWidth;
  final int targetHeight;
  final int jpegQuality;

  const FrameEncodeRequest({
    required this.width,
    required this.height,
    required this.formatCode,
    required this.planes,
    required this.rotationDegrees,
    required this.mirror,
    this.targetWidth = 480,
    this.targetHeight = 640,
    this.jpegQuality = 72,
  });

  static FrameEncodeRequest fromCameraImage(
    CameraImage image, {
    required int rotationDegrees,
    required bool mirror,
    int targetWidth = 480,
    int targetHeight = 640,
    int jpegQuality = 72,
  }) {
    return FrameEncodeRequest(
      width: image.width,
      height: image.height,
      formatCode: _formatCode(image.format.group),
      planes: image.planes
          .map(
            (p) => FrameEncodePlane(
              bytes: Uint8List.fromList(p.bytes),
              bytesPerRow: p.bytesPerRow,
              bytesPerPixel: p.bytesPerPixel,
            ),
          )
          .toList(growable: false),
      rotationDegrees: rotationDegrees,
      mirror: mirror,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
      jpegQuality: jpegQuality,
    );
  }

  static int _formatCode(ImageFormatGroup group) {
    switch (group) {
      case ImageFormatGroup.yuv420:
        return 1;
      case ImageFormatGroup.bgra8888:
        return 2;
      case ImageFormatGroup.nv21:
        return 4;
      case ImageFormatGroup.jpeg:
        return 3;
      default:
        return 0;
    }
  }
}

class FrameEncodePlane {
  final Uint8List bytes;
  final int bytesPerRow;
  final int? bytesPerPixel;

  const FrameEncodePlane({
    required this.bytes,
    required this.bytesPerRow,
    this.bytesPerPixel,
  });
}

/// Top-level entry for `Isolate.run` / `compute`. Converts a raw camera
/// frame into a JPEG scaled to [FrameEncodeRequest.targetWidth] ×
/// [FrameEncodeRequest.targetHeight]. Returns `null` when the format is
/// not supported so callers can skip the frame.
Uint8List? encodeCameraFrame(FrameEncodeRequest req) {
  img.Image frame;
  switch (req.formatCode) {
    case 2:
      frame = _decodeBgra8888(req);
      break;
    case 1:
      frame = _decodeYuv420(req);
      break;
    case 4:
      frame = _decodeNv21(req);
      break;
    default:
      return null;
  }

  if (req.rotationDegrees % 360 != 0) {
    frame = img.copyRotate(frame, angle: req.rotationDegrees);
  }
  if (req.mirror) {
    frame = img.flipHorizontal(frame);
  }

  // When both targetWidth/targetHeight are 0, preserve source aspect ratio
  // (server handles any dimension via cv2.imdecode). Otherwise scale so the
  // largest side fits the longer of the two targets — letterbox-free,
  // aspect-preserving. Hard stretch used to squash side-view pushups and
  // break MediaPipe pose detection.
  final tw = req.targetWidth;
  final th = req.targetHeight;
  img.Image out = frame;
  if (tw > 0 && th > 0) {
    final maxSide = tw > th ? tw : th;
    final sw = frame.width;
    final sh = frame.height;
    final longest = sw > sh ? sw : sh;
    if (longest > maxSide) {
      final scale = maxSide / longest;
      out = img.copyResize(
        frame,
        width: (sw * scale).round(),
        height: (sh * scale).round(),
        interpolation: img.Interpolation.linear,
      );
    }
  }
  return Uint8List.fromList(img.encodeJpg(out, quality: req.jpegQuality));
}

img.Image _decodeBgra8888(FrameEncodeRequest req) {
  final bytes = req.planes.first.bytes;
  return img.Image.fromBytes(
    width: req.width,
    height: req.height,
    bytes: bytes.buffer,
    bytesOffset: bytes.offsetInBytes,
    order: img.ChannelOrder.bgra,
  );
}

img.Image _decodeYuv420(FrameEncodeRequest req) {
  final y = req.planes[0];
  final u = req.planes[1];
  final v = req.planes[2];
  final uPix = u.bytesPerPixel ?? 1;
  final image = img.Image(width: req.width, height: req.height);
  for (int row = 0; row < req.height; row++) {
    final yRowOffset = row * y.bytesPerRow;
    final uvRowOffset = (row >> 1) * u.bytesPerRow;
    for (int col = 0; col < req.width; col++) {
      final yi = y.bytes[yRowOffset + col];
      final uvCol = (col >> 1) * uPix;
      final ui = u.bytes[uvRowOffset + uvCol];
      final vi = v.bytes[uvRowOffset + uvCol];
      _writePixel(image, col, row, yi, ui, vi);
    }
  }
  return image;
}

img.Image _decodeNv21(FrameEncodeRequest req) {
  final y = req.planes[0];
  final vu = req.planes[1];
  final image = img.Image(width: req.width, height: req.height);
  for (int row = 0; row < req.height; row++) {
    final yRowOffset = row * y.bytesPerRow;
    final uvRowOffset = (row >> 1) * vu.bytesPerRow;
    for (int col = 0; col < req.width; col++) {
      final yi = y.bytes[yRowOffset + col];
      final uvCol = (col >> 1) * 2;
      final vi = vu.bytes[uvRowOffset + uvCol];
      final ui = vu.bytes[uvRowOffset + uvCol + 1];
      _writePixel(image, col, row, yi, ui, vi);
    }
  }
  return image;
}

void _writePixel(img.Image image, int x, int y, int yi, int ui, int vi) {
  final c = yi - 16;
  final d = ui - 128;
  final e = vi - 128;
  int r = ((298 * c + 409 * e + 128) >> 8);
  int g = ((298 * c - 100 * d - 208 * e + 128) >> 8);
  int b = ((298 * c + 516 * d + 128) >> 8);
  if (r < 0) {
    r = 0;
  } else if (r > 255) {
    r = 255;
  }
  if (g < 0) {
    g = 0;
  } else if (g > 255) {
    g = 255;
  }
  if (b < 0) {
    b = 0;
  } else if (b > 255) {
    b = 255;
  }
  image.setPixelRgb(x, y, r, g, b);
}
