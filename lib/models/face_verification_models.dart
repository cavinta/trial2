import 'dart:io';
import 'dart:typed_data';

/// Eye-aligned facial representation extracted on-device for comparison.
class FaceSignature {
  /// Canonical 64x64 zero-mean unit-variance grayscale face patch.
  final Float64List alignedPatch;

  /// Canonical patch width and height.
  final int patchSize;

  /// Scale-invariant facial landmark ratios normalized by inter-ocular distance.
  /// Empty if key landmarks were unavailable.
  final List<double> landmarkRatios;

  final double? headEulerAngleY;
  final double? headEulerAngleZ;

  const FaceSignature({
    required this.alignedPatch,
    required this.patchSize,
    required this.landmarkRatios,
    this.headEulerAngleY,
    this.headEulerAngleZ,
  });
}

/// Result of capturing and extracting the face photo printed on an ID card.
class IdFaceCaptureResult {
  final bool success;
  final File? croppedFaceFile;
  final FaceSignature? signature;
  final String? errorMessage;

  const IdFaceCaptureResult._({
    required this.success,
    this.croppedFaceFile,
    this.signature,
    this.errorMessage,
  });

  factory IdFaceCaptureResult.success({
    required File croppedFaceFile,
    required FaceSignature signature,
  }) {
    return IdFaceCaptureResult._(
      success: true,
      croppedFaceFile: croppedFaceFile,
      signature: signature,
    );
  }

  factory IdFaceCaptureResult.failure(String message) {
    return IdFaceCaptureResult._(
      success: false,
      errorMessage: message,
    );
  }
}

/// Result of comparing a live front-camera face against the captured ID face.
class FaceVerificationResult {
  final bool isMatch;
  final double similarityScore;
  final double gradientScore;
  final double textureScore;
  final double geometryScore;
  final String statusLabel;
  final String message;
  final String? errorMessage;

  const FaceVerificationResult({
    required this.isMatch,
    required this.similarityScore,
    this.gradientScore = 0.0,
    this.textureScore = 0.0,
    this.geometryScore = 0.0,
    required this.statusLabel,
    required this.message,
    this.errorMessage,
  });

  int get similarityPercent => (similarityScore * 100).round().clamp(0, 100);

  factory FaceVerificationResult.error(String message) {
    return FaceVerificationResult(
      isMatch: false,
      similarityScore: 0.0,
      statusLabel: 'Verification Incomplete',
      message: message,
      errorMessage: message,
    );
  }
}
