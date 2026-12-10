import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:identity_verification_kit/identity_verification_kit.dart';

void main() {
  test('default config keeps auto capture disabled', () {
    const config = IdentityVerificationConfig();
    expect(config.autoCapture, isFalse);
    expect(config.showCaptureProgressBar, isFalse);
    expect(config.autoCropToOverlay, isFalse);
    expect(config.autoCropMarginFraction, 0.10);
    expect(config.preCaptureFocusDelay, const Duration(milliseconds: 900));
    expect(config.overlayOutsideColor, const Color(0xFFFFFFFF));
    expect(config.selfieCountdown, const Duration(seconds: 3));
  });
}
