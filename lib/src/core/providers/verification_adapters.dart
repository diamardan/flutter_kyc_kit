import '../models/capture_assessment.dart';
import '../models/identity_verification_result.dart';

/// Implement this with document edge detection, glare, blur and lighting analysis.
/// Do not return accepted based on a timer or camera preview alone.
abstract interface class DocumentCaptureAnalyzer {
  Future<CaptureAssessment> analyzeFile(String imagePath);
}

/// Implement with a real face detector (for example, ML Kit).
abstract interface class FaceCaptureAnalyzer {
  Future<CaptureAssessment> analyzeFile(String imagePath);
}

/// Biometrics must be performed by a trusted implementation, commonly server-side.
abstract interface class FaceMatchingProvider {
  Future<FaceMatchAssessment> compare({
    required String documentImagePath,
    required String selfieImagePath,
  });
}

/// Liveness is distinct from face detection and face matching.
abstract interface class LivenessProvider {
  Future<LivenessAssessment> verify(String selfieImagePath);
}

class FaceMatchAssessment {
  const FaceMatchAssessment({
    required this.completed,
    required this.matched,
    this.score,
    this.message,
  });

  final bool completed;
  final bool matched;
  final double? score;
  final String? message;
}

class LivenessAssessment {
  const LivenessAssessment({
    required this.completed,
    required this.isLive,
    this.message,
  });

  final bool completed;
  final bool isLive;
  final String? message;
}

class PendingFaceMatchingProvider implements FaceMatchingProvider {
  @override
  Future<FaceMatchAssessment> compare({
    required String documentImagePath,
    required String selfieImagePath,
  }) async => const FaceMatchAssessment(
        completed: false,
        matched: false,
        message: 'No hay un proveedor biométrico configurado.',
      );
}

class PendingLivenessProvider implements LivenessProvider {
  @override
  Future<LivenessAssessment> verify(String selfieImagePath) async =>
      const LivenessAssessment(
        completed: false,
        isLive: false,
        message: 'No hay un proveedor de liveness configurado.',
      );
}
