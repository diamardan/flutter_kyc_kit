import 'verification_enums.dart';

class CaptureAssessment {
  const CaptureAssessment({
    required this.isAcceptable,
    this.issues = const [],
    this.hint,
  });

  final bool isAcceptable;
  final List<CaptureIssue> issues;
  final String? hint;

  const CaptureAssessment.accepted()
      : isAcceptable = true,
        issues = const [],
        hint = null;
}
