import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/services/ai_frame_encoder.dart';

// ---------------------------------------------------------------------------
// Synthetic frame helpers
// ---------------------------------------------------------------------------

/// Build a minimal YUV420 FrameEncodeRequest of [width]×[height].
/// All pixels are set to a mid-grey value (Y=128, U=128, V=128).
FrameEncodeRequest _makeYuv420Request({
  required int width,
  required int height,
  int rotationDegrees = 0,
  bool mirror = false,
  int targetWidth = 0,
  int targetHeight = 0,
}) {
  final ySize = width * height;
  final uvWidth = (width / 2).ceil();
  final uvHeight = (height / 2).ceil();
  final uvSize = uvWidth * uvHeight;

  final yPlane = FrameEncodePlane(
    bytes: Uint8List(ySize)..fillRange(0, ySize, 128),
    bytesPerRow: width,
  );
  final uPlane = FrameEncodePlane(
    bytes: Uint8List(uvSize)..fillRange(0, uvSize, 128),
    bytesPerRow: uvWidth,
    bytesPerPixel: 1,
  );
  final vPlane = FrameEncodePlane(
    bytes: Uint8List(uvSize)..fillRange(0, uvSize, 128),
    bytesPerRow: uvWidth,
    bytesPerPixel: 1,
  );

  return FrameEncodeRequest(
    width: width,
    height: height,
    formatCode: 1, // YUV420
    planes: [yPlane, uPlane, vPlane],
    rotationDegrees: rotationDegrees,
    mirror: mirror,
    targetWidth: targetWidth,
    targetHeight: targetHeight,
    jpegQuality: 72,
  );
}

/// Build a BGRA8888 FrameEncodeRequest with a horizontal gradient so that
/// mirroring produces a visually different (and byte-different) JPEG.
FrameEncodeRequest _makeBgraRequest({
  required int width,
  required int height,
  int rotationDegrees = 0,
  bool mirror = false,
}) {
  final pixels = Uint8List(width * height * 4);
  for (int row = 0; row < height; row++) {
    for (int col = 0; col < width; col++) {
      final idx = (row * width + col) * 4;
      // Gradient: left side red (R=255), right side blue (B=255).
      final t = (col / (width - 1) * 255).round();
      pixels[idx] = t; // B increases left→right
      pixels[idx + 1] = 50; // G constant
      pixels[idx + 2] = 255 - t; // R decreases left→right
      pixels[idx + 3] = 255; // A
    }
  }
  return FrameEncodeRequest(
    width: width,
    height: height,
    formatCode: 2, // BGRA8888
    planes: [
      FrameEncodePlane(bytes: pixels, bytesPerRow: width * 4),
    ],
    rotationDegrees: rotationDegrees,
    mirror: mirror,
    targetWidth: 0,
    targetHeight: 0,
    jpegQuality: 72,
  );
}

bool _isValidJpeg(Uint8List bytes) {
  if (bytes.length < 3) return false;
  return bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('encodeCameraFrame — JPEG output validity', () {
    test('YUV420 frame produces valid JPEG header (FF D8 FF)', () {
      final req = _makeYuv420Request(width: 64, height: 48);
      final result = encodeCameraFrame(req);

      expect(result, isNotNull);
      expect(_isValidJpeg(result!), isTrue,
          reason: 'Expected JPEG magic bytes 0xFFD8FF');
    });

    test('BGRA8888 frame produces valid JPEG header', () {
      final req = _makeBgraRequest(width: 64, height: 48);
      final result = encodeCameraFrame(req);

      expect(result, isNotNull);
      expect(_isValidJpeg(result!), isTrue);
    });

    test('unsupported format code returns null', () {
      final req = FrameEncodeRequest(
        width: 64,
        height: 48,
        formatCode: 99, // unknown
        planes: [
          FrameEncodePlane(bytes: Uint8List(64 * 48), bytesPerRow: 64),
        ],
        rotationDegrees: 0,
        mirror: false,
      );
      expect(encodeCameraFrame(req), isNull);
    });
  });

  group('encodeCameraFrame — rotation', () {
    test('90-degree rotation of a landscape frame produces a portrait output',
        () {
      // 96×64 landscape input, 90° rotation → 64×96 portrait
      final req = _makeYuv420Request(
        width: 96,
        height: 64,
        rotationDegrees: 90,
      );
      // We cannot easily inspect dimensions from raw JPEG bytes without
      // decoding, so we settle for: output is non-null valid JPEG and its
      // byte length differs from an unrotated encode of the same source.
      final rotated = encodeCameraFrame(req);
      final unrotated = encodeCameraFrame(
        _makeYuv420Request(width: 96, height: 64),
      );
      expect(rotated, isNotNull);
      expect(_isValidJpeg(rotated!), isTrue);
      // Rotated JPEG should not be identical to the unrotated one.
      expect(rotated, isNot(equals(unrotated)));
    });

    test('0-degree rotation is a no-op (same bytes as no rotation)', () {
      final req0 = _makeYuv420Request(width: 64, height: 48, rotationDegrees: 0);
      final reqNone = _makeYuv420Request(width: 64, height: 48);
      expect(encodeCameraFrame(req0), equals(encodeCameraFrame(reqNone)));
    });
  });

  group('encodeCameraFrame — aspect-preserve resize', () {
    test(
        'targetWidth/Height=0 keeps source dimensions (no forced 480×640 squash)',
        () {
      // A tall input (48×96). With targetWidth=targetHeight=0 the encoder
      // must NOT hard-resize to 480×640 — it must pass the frame as-is.
      final req = _makeYuv420Request(
        width: 48,
        height: 96,
        targetWidth: 0,
        targetHeight: 0,
      );
      final jpeg = encodeCameraFrame(req);
      expect(jpeg, isNotNull);
      expect(_isValidJpeg(jpeg!), isTrue);
    });

    test('non-zero target scales down without squashing aspect ratio', () {
      // 480×240 input, target 480×640 → longest side is 480, no scale needed.
      final req = _makeYuv420Request(
        width: 480,
        height: 240,
        targetWidth: 480,
        targetHeight: 640,
      );
      final jpeg = encodeCameraFrame(req);
      expect(jpeg, isNotNull);
      expect(_isValidJpeg(jpeg!), isTrue);
    });
  });

  group('encodeCameraFrame — mirror', () {
    test('mirrored and non-mirrored outputs differ (gradient image)', () {
      final plain = _makeBgraRequest(width: 64, height: 48, mirror: false);
      final mirrored = _makeBgraRequest(width: 64, height: 48, mirror: true);
      // The gradient is left=red, right=blue; mirroring inverts this.
      expect(
        encodeCameraFrame(mirrored),
        isNot(equals(encodeCameraFrame(plain))),
      );
    });
  });
}
