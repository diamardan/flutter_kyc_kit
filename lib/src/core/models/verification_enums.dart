enum IdentityDocumentType { mexicanIne }

enum VerificationStep {
  onboarding,
  frontCapture,
  backCapture,
  selfieInstructions,
  selfieCapture,
  completed,
}

enum CaptureKind { front, back, selfie }

enum VerificationStatus {
  captured,
  pendingBiometricVerification,
  verified,
  rejected,
  requiresReview,
}

enum CaptureIssue {
  imageTooDark,
  imageTooBright,
  imageTooSmall,
  imageUnreadable,
  documentNotDetected,
  multipleFaces,
  faceNotDetected,
  faceOutOfFrame,
  faceNotFrontal,
  faceOccluded,
  unstable,
}
