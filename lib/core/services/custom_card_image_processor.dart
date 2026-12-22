import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Validation error thrown when an image file is unsupported, oversized, or corrupted.
class CustomCardImageException implements Exception {
  const CustomCardImageException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Optimized, cropped portrait output ready for local storage or consented sharing.
class ProcessedPortraitResult {
  const ProcessedPortraitResult({
    required this.bytes,
    required this.mimeType,
    required this.width,
    required this.height,
    required this.fingerprint,
  });

  final Uint8List bytes;
  final String mimeType;
  final int width;
  final int height;
  final String fingerprint;
}

/// Validates, decodes, crops, and size-optimizes user photos to fit the royal card portrait frame.
class CustomCardImageProcessor {
  const CustomCardImageProcessor._();

  /// Aspect ratio matching the inner Mughal arch portrait window on `571x1024` cards.
  static const double portraitAspectRatio = 0.78;

  static const int maxRawInputBytes = 15 * 1024 * 1024;
  static const int maxSavedBytes = 350 * 1024;
  static const int maxOnlineSharedBytes = 250 * 1024;
  static const int minImageDimension = 40;
  static const int maxSourceDimension = 8192;

  /// Detects JPEG, PNG, or WebP from magic bytes (never trusts file extensions alone).
  static String? detectSupportedMimeType(Uint8List bytes) {
    if (bytes.length < 12) return null;

    // JPEG: FF D8 FF
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    // PNG: 89 50 4E 47 0D 0A 1A 0A
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'image/png';
    }
    // WebP: "RIFF" + 4 bytes + "WEBP"
    if (bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return null;
  }

  /// Deterministic dual-32-bit FNV-1a hex fingerprint (JS- & VM-safe) to prevent duplicate storage.
  static String computeFingerprint(Uint8List bytes) {
    var h1 = 0x811c9dc5;
    var h2 = 0x811c9dc5 ^ bytes.length;
    const prime = 0x01000193;
    for (var i = 0; i < bytes.length; i++) {
      final b = bytes[i];
      h1 = _imul32(h1 ^ b, prime);
      h2 = _imul32(h2 ^ ((b + i) & 0xff), prime);
    }
    final part1 = (h1 & 0xffffffff).toRadixString(16).padLeft(8, '0');
    final part2 = (h2 & 0xffffffff).toRadixString(16).padLeft(8, '0');
    return '$part1$part2';
  }

  /// Exact 32-bit unsigned multiply keeping intermediate values below 2^53 for dart2js.
  static int _imul32(int a, int b) {
    final lo = (a & 0xffff) * b;
    final hi = (((a >> 16) & 0xffff) * b) & 0xffff;
    return (lo + (hi << 16)) & 0xffffffff;
  }

  /// Checks whether [bytes] represent a valid, supported image within size limits.
  static Future<({int width, int height, String mimeType})> validateImageBytes(
    Uint8List bytes,
  ) async {
    if (bytes.isEmpty) {
      throw const CustomCardImageException('Selected image file is empty.');
    }
    if (bytes.length > maxRawInputBytes) {
      throw const CustomCardImageException(
        'Selected image is larger than 15 MB. Please choose a smaller photo.',
      );
    }

    final mime = detectSupportedMimeType(bytes);
    if (mime == null) {
      throw const CustomCardImageException(
        'Unsupported image format. Please choose a JPG, PNG, or WebP photo.',
      );
    }

    ui.Codec? codec;
    ui.Image? image;
    try {
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 1600,
      );
      final frame = await codec.getNextFrame();
      image = frame.image;
      if (image.width < minImageDimension || image.height < minImageDimension) {
        throw const CustomCardImageException(
          'Photo resolution is too small. Please choose a clearer photo.',
        );
      }
      if (image.width > maxSourceDimension || image.height > maxSourceDimension) {
        throw const CustomCardImageException(
          'Photo dimensions exceed safe limits.',
        );
      }
      return (width: image.width, height: image.height, mimeType: mime);
    } on CustomCardImageException {
      rethrow;
    } catch (_) {
      throw const CustomCardImageException(
        'Could not open this photo. The file may be corrupted or unsupported.',
      );
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }

  /// Computes normalized source crop rectangle inside an image of [srcW] x [srcH].
  ///
  /// - [zoom] scales from `1.0` (exact cover fit) up to `4.0`.
  /// - [panX] and [panY] move the crop window smoothly within `-1.0..1.0`.
  static ui.Rect computeSourceCropRect({
    required double srcW,
    required double srcH,
    required double targetAspectRatio,
    required double zoom,
    required double panX,
    required double panY,
  }) {
    final safeZoom = zoom.clamp(1.0, 4.0);
    final srcRatio = srcW / srcH;

    double baseW;
    double baseH;
    if (srcRatio > targetAspectRatio) {
      baseH = srcH;
      baseW = baseH * targetAspectRatio;
    } else {
      baseW = srcW;
      baseH = baseW / targetAspectRatio;
    }

    final cropW = (baseW / safeZoom).clamp(1.0, srcW);
    final cropH = (baseH / safeZoom).clamp(1.0, srcH);

    final maxOffsetX = math.max(0.0, (srcW - cropW) / 2.0);
    final maxOffsetY = math.max(0.0, (srcH - cropH) / 2.0);

    final centerX = srcW / 2.0 + (-panX.clamp(-1.0, 1.0) * maxOffsetX);
    final centerY = srcH / 2.0 + (-panY.clamp(-1.0, 1.0) * maxOffsetY);

    final left = (centerX - cropW / 2.0).clamp(0.0, srcW - cropW);
    final top = (centerY - cropH / 2.0).clamp(0.0, srcH - cropH);

    return ui.Rect.fromLTWH(left, top, cropW, cropH);
  }

  /// Validates, crops, and exports an optimized portrait PNG fitting within [maxBytes].
  static Future<ProcessedPortraitResult> cropAndOptimize({
    required Uint8List sourceBytes,
    double zoom = 1.0,
    double panX = 0.0,
    double panY = 0.0,
    int maxBytes = maxSavedBytes,
  }) async {
    await validateImageBytes(sourceBytes);

    ui.Codec? codec;
    ui.Image? sourceImage;
    try {
      codec = await ui.instantiateImageCodec(
        sourceBytes,
        targetWidth: 1200,
      );
      final frame = await codec.getNextFrame();
      sourceImage = frame.image;

      final sizes = <(int, int)>[
        (390, 500),
        (312, 400),
        (250, 320),
        (195, 250),
        (156, 200),
        (125, 160),
        (98, 125),
      ];

      for (final (outW, outH) in sizes) {
        final rendered = await _renderCroppedPng(
          source: sourceImage,
          outW: outW,
          outH: outH,
          zoom: zoom,
          panX: panX,
          panY: panY,
        );
        if (rendered.length <= maxBytes || outW == sizes.last.$1) {
          if (rendered.length > maxBytes) {
            throw const CustomCardImageException(
              'Processed image exceeds safe storage size limit.',
            );
          }
          return ProcessedPortraitResult(
            bytes: rendered,
            mimeType: 'image/png',
            width: outW,
            height: outH,
            fingerprint: computeFingerprint(rendered),
          );
        }
      }

      throw const CustomCardImageException('Failed to optimize selected photo.');
    } finally {
      sourceImage?.dispose();
      codec?.dispose();
    }
  }

  static Future<Uint8List> _renderCroppedPng({
    required ui.Image source,
    required int outW,
    required int outH,
    required double zoom,
    required double panX,
    required double panY,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final srcRect = computeSourceCropRect(
      srcW: source.width.toDouble(),
      srcH: source.height.toDouble(),
      targetAspectRatio: outW / outH,
      zoom: zoom,
      panX: panX,
      panY: panY,
    );
    final dstRect = ui.Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble());
    final paint = ui.Paint()..filterQuality = ui.FilterQuality.high;
    canvas.drawImageRect(source, srcRect, dstRect, paint);

    final picture = recorder.endRecording();
    ui.Image? outImage;
    try {
      outImage = await picture.toImage(outW, outH);
      final byteData = await outImage.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (byteData == null) {
        throw const CustomCardImageException('Could not encode cropped photo.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      outImage?.dispose();
      picture.dispose();
    }
  }
}
