import 'package:camera/camera.dart';

import 'verification_enums.dart';

class IdentityVerificationResult {
  const IdentityVerificationResult({
    required this.front,
    required this.back,
    required this.selfie,
    required this.status,
    required this.completedAt,
    this.verificationId,
  });

  final XFile front;
  final XFile back;
  final XFile selfie;
  final VerificationStatus status;
  final DateTime completedAt;
  final String? verificationId;
}
