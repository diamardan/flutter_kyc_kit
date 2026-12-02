import 'package:flutter_test/flutter_test.dart';
import 'package:identity_verification_kit/identity_verification_kit.dart';

void main() {
  test('default config keeps auto capture disabled', () {
    const config = IdentityVerificationConfig();
    expect(config.autoCapture, isFalse);
    expect(config.selfieCountdown, const Duration(seconds: 3));
  });
}
