import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:identity_verification_kit/identity_verification_kit.dart';

void main() {
  group('esErrorConocidoCameraDisposed', () {
    test('filtra el crash exacto de camera 0.11.4 con su stack', () {
      final details = FlutterErrorDetails(
        exception: Exception(
          'A CameraController was used after being disposed.\n'
          'Once you have called dispose() on a CameraController, it can no longer be used.',
        ),
        stack: StackTrace.fromString(
          '#4      CameraController._initializeWithDescription.<anonymous closure> '
          '(package:camera/src/camera_controller.dart:359:11)',
        ),
      );

      expect(esErrorConocidoCameraDisposed(details), isTrue);
    });

    test('no filtra otros errores aunque mencionen la cámara', () {
      final details = FlutterErrorDetails(
        exception: Exception('CameraException(cameraError, algo falló)'),
        stack: StackTrace.fromString(
          '#0  algo (package:camera/src/x.dart:1:1)',
        ),
      );

      expect(esErrorConocidoCameraDisposed(details), isFalse);
    });

    test('no filtra el mismo mensaje sin el stack del plugin', () {
      final details = FlutterErrorDetails(
        exception: Exception(
          'A CameraController was used after being disposed.',
        ),
        stack: StackTrace.fromString(
          '#0  mi_codigo (package:app/main.dart:1:1)',
        ),
      );

      expect(esErrorConocidoCameraDisposed(details), isFalse);
    });
  });
}
