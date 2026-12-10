import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'package:identity_verification_kit/src/core/services/ine_detector.dart';

void main() {
  group('IneDetector.tamanoImagenCorregida — espacio de coordenadas ML Kit',
      () {
    test('rotación 0° y 180° mantienen las dimensiones del frame', () {
      const frame = Size(720, 1280);

      expect(
        IneDetector.tamanoImagenCorregida(
          frameSize: frame,
          mlKitRotation: InputImageRotation.rotation0deg,
        ),
        frame,
      );
      expect(
        IneDetector.tamanoImagenCorregida(
          frameSize: frame,
          mlKitRotation: InputImageRotation.rotation180deg,
        ),
        frame,
      );
    });

    test('rotación 90° y 270° intercambian ancho y alto', () {
      // Frame crudo landscape (lo habitual en Android).
      const frame = Size(1280, 720);
      const corregido = Size(720, 1280);

      expect(
        IneDetector.tamanoImagenCorregida(
          frameSize: frame,
          mlKitRotation: InputImageRotation.rotation90deg,
        ),
        corregido,
      );
      expect(
        IneDetector.tamanoImagenCorregida(
          frameSize: frame,
          mlKitRotation: InputImageRotation.rotation270deg,
        ),
        corregido,
      );
    });
  });

  group('IneDetector.limitarRectAlEspacioCorregido — clamp por rotación', () {
    test('no recorta verticalmente en frame landscape corregido a retrato',
        () {
      // Regresión del bug: el clamp usaba el alto crudo (720) y cortaba
      // cualquier rect con bottom > 720 aunque la imagen corregida mide 1280.
      const frame = Size(1280, 720);
      const rect = Rect.fromLTRB(20, 30, 700, 1200);

      final limitado = IneDetector.limitarRectAlEspacioCorregido(
        rect: rect,
        frameSize: frame,
        mlKitRotation: InputImageRotation.rotation270deg,
      );

      expect(limitado, rect);
      expect(limitado.bottom, 1200);
      expect(limitado.right, 700);
    });

    test('el comportamiento anterior habría recortado ese mismo rect', () {
      // Documenta por qué el cambio importa: 1200 > alto crudo (720).
      const frame = Size(1280, 720);
      const rect = Rect.fromLTRB(20, 30, 700, 1200);

      expect(rect.bottom > frame.height, isTrue);
      expect(
        rect.bottom <= IneDetector.tamanoImagenCorregida(
          frameSize: frame,
          mlKitRotation: InputImageRotation.rotation270deg,
        ).height,
        isTrue,
      );
    });

    test('recorta lo que sí se sale del espacio corregido', () {
      const frame = Size(1280, 720); // corregido: 720 x 1280

      final limitado = IneDetector.limitarRectAlEspacioCorregido(
        rect: const Rect.fromLTRB(-10, -5, 900, 2000),
        frameSize: frame,
        mlKitRotation: InputImageRotation.rotation270deg,
      );

      expect(limitado, const Rect.fromLTRB(0, 0, 720, 1280));
    });

    test('sin rotación usa el frame tal cual', () {
      const frame = Size(720, 1280);

      final limitado = IneDetector.limitarRectAlEspacioCorregido(
        rect: const Rect.fromLTRB(10, 20, 710, 1270),
        frameSize: frame,
        mlKitRotation: InputImageRotation.rotation0deg,
      );

      expect(limitado, const Rect.fromLTRB(10, 20, 710, 1270));
    });
  });
}
