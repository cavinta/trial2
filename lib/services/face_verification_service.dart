import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../models/face_verification_models.dart';

abstract class FaceVerificationService {
  Future<IdFaceCaptureResult> extractIdFace(File capturedIdImage);

  Future<FaceVerificationResult> verifyLiveFace({
    required IdFaceCaptureResult idFace,
    required File liveSelfieImage,
  });

  Future<void> clearTemporaryFiles(List<File?> files);

  Future<void> dispose();
}

/// On-device face detection, cropping, alignment, and comparison using
/// Google ML Kit Face Detection and multi-feature facial patch comparison.
class MlKitFaceVerificationService implements FaceVerificationService {
  FaceDetector? _faceDetector;

  MlKitFaceVerificationService({FaceDetector? faceDetector})
      : _faceDetector = faceDetector;

  FaceDetector get _detector => _faceDetector ??= FaceDetector(
        options: FaceDetectorOptions(
          performanceMode: FaceDetectorMode.accurate,
          enableLandmarks: true,
          enableContours: false,
          enableClassification: true,
          minFaceSize: 0.12,
        ),
      );

  @override
  Future<IdFaceCaptureResult> extractIdFace(File capturedIdImage) async {
    File? uprightTempFile;
    try {
      final prepared = await _prepareUprightImage(
        capturedIdImage,
        tempPrefix: 'ridewise_id_upright',
      );
      if (prepared == null) {
        return IdFaceCaptureResult.failure(
          'Could not read the captured ID image. Please try again.',
        );
      }

      uprightTempFile = prepared.file;
      final inputImage = InputImage.fromFile(uprightTempFile);
      final faces = await _detector.processImage(inputImage);

      if (faces.isEmpty) {
        return IdFaceCaptureResult.failure(
          'No face was detected on the ID photo. Please retake with the person\'s face clearly visible and well-lit.',
        );
      }

      if (faces.length > 1) {
        return IdFaceCaptureResult.failure(
          'Multiple faces were detected. Position only the face photo on your ID inside the frame.',
        );
      }

      final face = faces.first;
      if (face.boundingBox.width < 36 || face.boundingBox.height < 36) {
        return IdFaceCaptureResult.failure(
          'The ID face photo is too small or blurry. Move the camera closer to the face on your ID.',
        );
      }

      final croppedFile = await _saveCroppedFace(
        prepared.image,
        face.boundingBox,
      );
      final signature = FaceComparisonEngine.extractSignatureFromImage(
        image: prepared.image,
        boundingBox: face.boundingBox,
        leftEye: _toOffset(face.landmarks[FaceLandmarkType.leftEye]),
        rightEye: _toOffset(face.landmarks[FaceLandmarkType.rightEye]),
        noseBase: _toOffset(face.landmarks[FaceLandmarkType.noseBase]),
        leftMouth: _toOffset(face.landmarks[FaceLandmarkType.leftMouth]),
        rightMouth: _toOffset(face.landmarks[FaceLandmarkType.rightMouth]),
        headEulerAngleY: face.headEulerAngleY,
        headEulerAngleZ: face.headEulerAngleZ,
      );

      if (signature == null) {
        await _safeDelete(croppedFile);
        return IdFaceCaptureResult.failure(
          'Could not extract facial features from the ID photo. Please retake in clearer lighting.',
        );
      }

      return IdFaceCaptureResult.success(
        croppedFaceFile: croppedFile,
        signature: signature,
      );
    } catch (_) {
      return IdFaceCaptureResult.failure(
        'Unable to process the ID photo on-device. Please try again.',
      );
    } finally {
      await _safeDelete(uprightTempFile);
      await _safeDelete(capturedIdImage);
    }
  }

  @override
  Future<FaceVerificationResult> verifyLiveFace({
    required IdFaceCaptureResult idFace,
    required File liveSelfieImage,
  }) async {
    if (!idFace.success || idFace.signature == null) {
      return FaceVerificationResult.error(
        'Please capture your ID photo first before starting face verification.',
      );
    }

    File? uprightTempFile;
    try {
      final prepared = await _prepareUprightImage(
        liveSelfieImage,
        tempPrefix: 'ridewise_selfie_upright',
      );
      if (prepared == null) {
        return FaceVerificationResult.error(
          'Could not read the captured selfie. Please try again.',
        );
      }

      uprightTempFile = prepared.file;
      final inputImage = InputImage.fromFile(uprightTempFile);
      final faces = await _detector.processImage(inputImage);

      if (faces.isEmpty) {
        return FaceVerificationResult.error(
          'No face was detected in your selfie. Look straight at the camera in good lighting and try again.',
        );
      }

      if (faces.length > 1) {
        return FaceVerificationResult.error(
          'Multiple faces were detected. Make sure only your face is in the frame.',
        );
      }

      final face = faces.first;
      final yaw = face.headEulerAngleY;
      final roll = face.headEulerAngleZ;
      if ((yaw != null && yaw.abs() > 22) ||
          (roll != null && roll.abs() > 22)) {
        return FaceVerificationResult.error(
          'Please look straight toward the camera with your head level and try again.',
        );
      }

      final leftEye = _toOffset(face.landmarks[FaceLandmarkType.leftEye]);
      final rightEye = _toOffset(face.landmarks[FaceLandmarkType.rightEye]);
      final noseBase = _toOffset(face.landmarks[FaceLandmarkType.noseBase]);
      if (leftEye == null || rightEye == null || noseBase == null) {
        return FaceVerificationResult.error(
          'Facial features were partially obscured. Remove obstructions and ensure even lighting.',
        );
      }

      final liveSignature = FaceComparisonEngine.extractSignatureFromImage(
        image: prepared.image,
        boundingBox: face.boundingBox,
        leftEye: leftEye,
        rightEye: rightEye,
        noseBase: noseBase,
        leftMouth: _toOffset(face.landmarks[FaceLandmarkType.leftMouth]),
        rightMouth: _toOffset(face.landmarks[FaceLandmarkType.rightMouth]),
        headEulerAngleY: yaw,
        headEulerAngleZ: roll,
      );

      if (liveSignature == null) {
        return FaceVerificationResult.error(
          'Could not align your facial features. Please try again.',
        );
      }

      return FaceComparisonEngine.compare(
        idSignature: idFace.signature!,
        liveSignature: liveSignature,
      );
    } catch (_) {
      return FaceVerificationResult.error(
        'Face verification failed due to a local processing error. Please try again.',
      );
    } finally {
      await _safeDelete(uprightTempFile);
      await _safeDelete(liveSelfieImage);
    }
  }

  @override
  Future<void> clearTemporaryFiles(List<File?> files) async {
    for (final file in files) {
      await _safeDelete(file);
    }
  }

  @override
  Future<void> dispose() async {
    final detector = _faceDetector;
    if (detector == null) return;
    _faceDetector = null;
    try {
      await detector.close();
    } catch (_) {
      // Ignore plugin channel errors in non-device environments.
    }
  }

  Future<_PreparedImage?> _prepareUprightImage(
    File sourceFile, {
    required String tempPrefix,
  }) async {
    if (!await sourceFile.exists()) return null;
    final rawBytes = await sourceFile.readAsBytes();
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return null;

    var upright = img.bakeOrientation(decoded);
    const maxDim = 1400;
    if (upright.width > maxDim || upright.height > maxDim) {
      upright = upright.width >= upright.height
          ? img.copyResize(upright, width: maxDim)
          : img.copyResize(upright, height: maxDim);
    }

    final tempDir = await getTemporaryDirectory();
    final uprightFile = File(
      '${tempDir.path}/${tempPrefix}_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    await uprightFile.writeAsBytes(img.encodeJpg(upright, quality: 92));
    return _PreparedImage(image: upright, file: uprightFile);
  }

  Future<File> _saveCroppedFace(img.Image upright, Rect boundingBox) async {
    final padX = boundingBox.width * 0.22;
    final padY = boundingBox.height * 0.25;

    final left = math.max(0, (boundingBox.left - padX).floor());
    final top = math.max(0, (boundingBox.top - padY).floor());
    final right = math.min(upright.width, (boundingBox.right + padX).ceil());
    final bottom = math.min(upright.height, (boundingBox.bottom + padY).ceil());

    final width = math.max(1, right - left);
    final height = math.max(1, bottom - top);

    final cropped = img.copyCrop(
      upright,
      x: left,
      y: top,
      width: width,
      height: height,
    );

    final tempDir = await getTemporaryDirectory();
    final outFile = File(
      '${tempDir.path}/ridewise_id_face_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    await outFile.writeAsBytes(img.encodeJpg(cropped, quality: 92));
    return outFile;
  }

  static Offset? _toOffset(FaceLandmark? landmark) {
    if (landmark == null) return null;
    return Offset(
      landmark.position.x.toDouble(),
      landmark.position.y.toDouble(),
    );
  }

  Future<void> _safeDelete(File? file) async {
    if (file == null) return;
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Best-effort temporary file cleanup.
    }
  }
}

class _PreparedImage {
  final img.Image image;
  final File file;

  const _PreparedImage({
    required this.image,
    required this.file,
  });
}

/// Pure-Dart facial alignment and multi-signal comparison engine.
class FaceComparisonEngine {
  FaceComparisonEngine._();

  static const int canonicalSize = 64;
  static const double matchThreshold = 0.58;

  static FaceSignature? extractSignatureFromImage({
    required img.Image image,
    required Rect boundingBox,
    Offset? leftEye,
    Offset? rightEye,
    Offset? noseBase,
    Offset? leftMouth,
    Offset? rightMouth,
    double? headEulerAngleY,
    double? headEulerAngleZ,
  }) {
    final patch = _extractAlignedNormalizedPatch(
      image: image,
      boundingBox: boundingBox,
      leftEye: leftEye,
      rightEye: rightEye,
    );
    if (patch == null) return null;

    final ratios = _computeLandmarkRatios(
      leftEye: leftEye,
      rightEye: rightEye,
      noseBase: noseBase,
      leftMouth: leftMouth,
      rightMouth: rightMouth,
    );

    return FaceSignature(
      alignedPatch: patch,
      patchSize: canonicalSize,
      landmarkRatios: ratios,
      headEulerAngleY: headEulerAngleY,
      headEulerAngleZ: headEulerAngleZ,
    );
  }

  static FaceVerificationResult compare({
    required FaceSignature idSignature,
    required FaceSignature liveSignature,
  }) {
    if (idSignature.patchSize != liveSignature.patchSize ||
        idSignature.alignedPatch.length != liveSignature.alignedPatch.length) {
      return FaceVerificationResult.error(
        'Incompatible facial signature dimensions.',
      );
    }

    final size = idSignature.patchSize;
    final gradientScore = _sobelGradientSimilarity(
      idSignature.alignedPatch,
      liveSignature.alignedPatch,
      size,
    );
    final textureScore = _spatialLbpSimilarity(
      idSignature.alignedPatch,
      liveSignature.alignedPatch,
      size,
    );
    final nccScore = _maskedNccSimilarity(
      idSignature.alignedPatch,
      liveSignature.alignedPatch,
      size,
    );
    final geometryScore = _landmarkGeometrySimilarity(
      idSignature.landmarkRatios,
      liveSignature.landmarkRatios,
    );

    final hasGeometry = idSignature.landmarkRatios.isNotEmpty &&
        liveSignature.landmarkRatios.isNotEmpty;

    final double combined = hasGeometry
        ? (0.35 * gradientScore +
            0.30 * textureScore +
            0.20 * geometryScore +
            0.15 * nccScore)
        : (0.45 * gradientScore + 0.35 * textureScore + 0.20 * nccScore);

    final clampedScore = combined.clamp(0.0, 1.0);
    final geometryOk = !hasGeometry || geometryScore >= 0.60;
    final isMatch =
        clampedScore >= matchThreshold && gradientScore >= 0.38 && geometryOk;

    final percent = (clampedScore * 100).round();
    if (isMatch) {
      return FaceVerificationResult(
        isMatch: true,
        similarityScore: clampedScore,
        gradientScore: gradientScore,
        textureScore: textureScore,
        geometryScore: geometryScore,
        statusLabel: 'Identity Verified',
        message:
            'Your live facial capture matched the captured ID photo ($percent% similarity score).',
      );
    }

    return FaceVerificationResult(
      isMatch: false,
      similarityScore: clampedScore,
      gradientScore: gradientScore,
      textureScore: textureScore,
      geometryScore: geometryScore,
      statusLabel: 'Verification Failed',
      message:
          'The live selfie did not sufficiently match the captured ID photo ($percent% similarity score). Retry in brighter, even lighting or retake your ID photo.',
    );
  }

  static Float64List? _extractAlignedNormalizedPatch({
    required img.Image image,
    required Rect boundingBox,
    Offset? leftEye,
    Offset? rightEye,
  }) {
    final raw = Float64List(canonicalSize * canonicalSize);

    if (leftEye != null && rightEye != null) {
      final shouldFlipHorizontal = leftEye.dx < rightEye.dx;
      final viewerLeft = shouldFlipHorizontal ? leftEye : rightEye;
      final viewerRight = shouldFlipHorizontal ? rightEye : leftEye;

      final dx = viewerRight.dx - viewerLeft.dx;
      final dy = viewerRight.dy - viewerLeft.dy;
      final eyeDist = math.sqrt(dx * dx + dy * dy);

      if (eyeDist >= 8.0) {
        final angle = math.atan2(dy, dx);
        final cosA = math.cos(angle);
        final sinA = math.sin(angle);
        final scale = eyeDist / 24.0;
        final midX = (viewerLeft.dx + viewerRight.dx) * 0.5;
        final midY = (viewerLeft.dy + viewerRight.dy) * 0.5;

        for (var cy = 0; cy < canonicalSize; cy++) {
          final uy = (cy - 23.0) * scale;
          for (var cx = 0; cx < canonicalSize; cx++) {
            final ux = (shouldFlipHorizontal ? (32.0 - cx) : (cx - 32.0)) *
                scale;
            final srcX = midX + ux * cosA - uy * sinA;
            final srcY = midY + ux * sinA + uy * cosA;
            raw[cy * canonicalSize + cx] = _sampleLuminance(image, srcX, srcY);
          }
        }
        return _normalizeWithinMask(raw, canonicalSize);
      }
    }

    // Fallback: crop and resize bounding box if eye landmarks were missing.
    final left = boundingBox.left.clamp(0.0, image.width - 1.0).floor();
    final top = boundingBox.top.clamp(0.0, image.height - 1.0).floor();
    final w = math.max(
      1,
      math.min(image.width - left, boundingBox.width.round()),
    );
    final h = math.max(
      1,
      math.min(image.height - top, boundingBox.height.round()),
    );

    final cropped = img.copyCrop(image, x: left, y: top, width: w, height: h);
    final resized = img.copyResize(
      cropped,
      width: canonicalSize,
      height: canonicalSize,
      interpolation: img.Interpolation.linear,
    );
    for (var y = 0; y < canonicalSize; y++) {
      for (var x = 0; x < canonicalSize; x++) {
        raw[y * canonicalSize + x] = resized.getPixel(x, y).luminance.toDouble();
      }
    }
    return _normalizeWithinMask(raw, canonicalSize);
  }

  static double _sampleLuminance(img.Image image, double x, double y) {
    final cx = x.clamp(0.0, image.width - 1.0);
    final cy = y.clamp(0.0, image.height - 1.0);
    final x0 = cx.floor();
    final y0 = cy.floor();
    final x1 = math.min(image.width - 1, x0 + 1);
    final y1 = math.min(image.height - 1, y0 + 1);
    final fx = cx - x0;
    final fy = cy - y0;

    final l00 = image.getPixel(x0, y0).luminance.toDouble();
    final l10 = image.getPixel(x1, y0).luminance.toDouble();
    final l01 = image.getPixel(x0, y1).luminance.toDouble();
    final l11 = image.getPixel(x1, y1).luminance.toDouble();

    final top = l00 + (l10 - l00) * fx;
    final bottom = l01 + (l11 - l01) * fx;
    return top + (bottom - top) * fy;
  }

  static bool _inFaceMask(int x, int y, int size) {
    final nx = (x - size * 0.5) / (size * 0.34);
    final ny = (y - size * 0.52) / (size * 0.41);
    return (nx * nx + ny * ny) <= 1.0;
  }

  static Float64List _normalizeWithinMask(Float64List raw, int size) {
    var sum = 0.0;
    var count = 0;
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (_inFaceMask(x, y, size)) {
          sum += raw[y * size + x];
          count++;
        }
      }
    }
    final mean = count > 0 ? sum / count : 0.0;

    var sqSum = 0.0;
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (_inFaceMask(x, y, size)) {
          final diff = raw[y * size + x] - mean;
          sqSum += diff * diff;
        }
      }
    }
    final std = count > 0 ? math.sqrt(sqSum / count) : 1.0;
    final safeStd = std < 1e-6 ? 1.0 : std;

    final normalized = Float64List(raw.length);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final idx = y * size + x;
        if (_inFaceMask(x, y, size)) {
          normalized[idx] = ((raw[idx] - mean) / safeStd).clamp(-3.0, 3.0);
        } else {
          normalized[idx] = 0.0;
        }
      }
    }
    return normalized;
  }

  static double _sobelGradientSimilarity(
    Float64List a,
    Float64List b,
    int size,
  ) {
    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;

    for (var y = 1; y < size - 1; y++) {
      for (var x = 1; x < size - 1; x++) {
        if (!_inFaceMask(x, y, size)) continue;

        final gxA = _sobelX(a, x, y, size);
        final gyA = _sobelY(a, x, y, size);
        final gxB = _sobelX(b, x, y, size);
        final gyB = _sobelY(b, x, y, size);

        dot += gxA * gxB + gyA * gyB;
        normA += gxA * gxA + gyA * gyA;
        normB += gxB * gxB + gyB * gyB;
      }
    }

    if (normA < 1e-9 || normB < 1e-9) return 0.0;
    return (dot / (math.sqrt(normA) * math.sqrt(normB))).clamp(0.0, 1.0);
  }

  static double _sobelX(Float64List p, int x, int y, int w) {
    return -p[(y - 1) * w + (x - 1)] +
        p[(y - 1) * w + (x + 1)] -
        2.0 * p[y * w + (x - 1)] +
        2.0 * p[y * w + (x + 1)] -
        p[(y + 1) * w + (x - 1)] +
        p[(y + 1) * w + (x + 1)];
  }

  static double _sobelY(Float64List p, int x, int y, int w) {
    return -p[(y - 1) * w + (x - 1)] -
        2.0 * p[(y - 1) * w + x] -
        p[(y - 1) * w + (x + 1)] +
        p[(y + 1) * w + (x - 1)] +
        2.0 * p[(y + 1) * w + x] +
        p[(y + 1) * w + (x + 1)];
  }

  static double _spatialLbpSimilarity(
    Float64List a,
    Float64List b,
    int size,
  ) {
    const gridCount = 4;
    final cellSize = size ~/ gridCount;
    var simSum = 0.0;
    var cellUsed = 0;

    for (var gy = 0; gy < gridCount; gy++) {
      for (var gx = 0; gx < gridCount; gx++) {
        final histA = Float64List(16);
        final histB = Float64List(16);
        var pixels = 0;

        final startY = math.max(1, gy * cellSize);
        final endY = math.min(size - 1, (gy + 1) * cellSize);
        final startX = math.max(1, gx * cellSize);
        final endX = math.min(size - 1, (gx + 1) * cellSize);

        for (var y = startY; y < endY; y++) {
          for (var x = startX; x < endX; x++) {
            if (!_inFaceMask(x, y, size)) continue;
            histA[_lbpCode(a, x, y, size) >> 4] += 1.0;
            histB[_lbpCode(b, x, y, size) >> 4] += 1.0;
            pixels++;
          }
        }

        if (pixels >= 8) {
          simSum += _cosineSimilarity(histA, histB);
          cellUsed++;
        }
      }
    }

    return cellUsed > 0 ? (simSum / cellUsed).clamp(0.0, 1.0) : 0.0;
  }

  static int _lbpCode(Float64List p, int x, int y, int w) {
    final c = p[y * w + x];
    var code = 0;
    if (p[(y - 1) * w + (x - 1)] >= c) code |= 1;
    if (p[(y - 1) * w + x] >= c) code |= 2;
    if (p[(y - 1) * w + (x + 1)] >= c) code |= 4;
    if (p[y * w + (x + 1)] >= c) code |= 8;
    if (p[(y + 1) * w + (x + 1)] >= c) code |= 16;
    if (p[(y + 1) * w + x] >= c) code |= 32;
    if (p[(y + 1) * w + (x - 1)] >= c) code |= 64;
    if (p[y * w + (x - 1)] >= c) code |= 128;
    return code;
  }

  static double _maskedNccSimilarity(
    Float64List a,
    Float64List b,
    int size,
  ) {
    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;

    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (!_inFaceMask(x, y, size)) continue;
        final va = a[y * size + x];
        final vb = b[y * size + x];
        dot += va * vb;
        normA += va * va;
        normB += vb * vb;
      }
    }
    if (normA < 1e-9 || normB < 1e-9) return 0.0;
    return (dot / (math.sqrt(normA) * math.sqrt(normB))).clamp(0.0, 1.0);
  }

  static List<double> _computeLandmarkRatios({
    Offset? leftEye,
    Offset? rightEye,
    Offset? noseBase,
    Offset? leftMouth,
    Offset? rightMouth,
  }) {
    if (leftEye == null || rightEye == null || noseBase == null) {
      return const [];
    }
    final eyeDist = (leftEye - rightEye).distance;
    if (eyeDist < 4.0) return const [];

    final eyeMid = Offset(
      (leftEye.dx + rightEye.dx) * 0.5,
      (leftEye.dy + rightEye.dy) * 0.5,
    );
    final eyeToNose = (noseBase - eyeMid).distance / eyeDist;
    final leftEyeToNose = (noseBase - leftEye).distance / eyeDist;
    final rightEyeToNose = (noseBase - rightEye).distance / eyeDist;
    final noseSymmetry = (leftEyeToNose - rightEyeToNose).abs();

    if (leftMouth != null && rightMouth != null) {
      final mouthMid = Offset(
        (leftMouth.dx + rightMouth.dx) * 0.5,
        (leftMouth.dy + rightMouth.dy) * 0.5,
      );
      final eyeToMouth = (mouthMid - eyeMid).distance / eyeDist;
      final noseToMouth = (mouthMid - noseBase).distance / eyeDist;
      final mouthWidth = (leftMouth - rightMouth).distance / eyeDist;
      return [
        eyeToNose,
        noseSymmetry,
        eyeToMouth,
        noseToMouth,
        mouthWidth,
      ];
    }

    return [eyeToNose, noseSymmetry];
  }

  static double _landmarkGeometrySimilarity(List<double> a, List<double> b) {
    final len = math.min(a.length, b.length);
    if (len == 0) return 0.5;
    var diffSum = 0.0;
    for (var i = 0; i < len; i++) {
      diffSum += (a[i] - b[i]).abs();
    }
    final meanDiff = diffSum / len;
    return (1.0 - meanDiff * 1.4).clamp(0.0, 1.0);
  }

  static double _cosineSimilarity(Float64List a, Float64List b) {
    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    if (normA < 1e-9 || normB < 1e-9) return 0.0;
    return (dot / (math.sqrt(normA) * math.sqrt(normB))).clamp(0.0, 1.0);
  }
}
