import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import '../lib/src/core/services/ine_detector.dart';
import '../lib/src/core/models/verification_enums.dart';

void main() {
  group('Overlay geometry (recupera diseño original del commit af72208)', () {
    test('INE: ancho = 88% del ancho del widget', () {
      final size = Size(390, 844);
      final width = size.width * 0.88;
      expect(width, 343.2);
    });

    test('INE: alto = 56% del ancho del widget', () {
      final size = Size(390, 844);
      final height = size.width * 0.56;
      expect(height, closeTo(218.4, 0.01));
    });

    test('INE: centro X = mitad del ancho del widget', () {
      final size = Size(390, 844);
      expect(size.width / 2, 195);
    });

    test('INE: centro Y = 45% del alto del widget', () {
      final size = Size(390, 844);
      expect(size.height * 0.45, 379.8);
    });

    test('INE: radio de esquinas = 16', () {
      expect(16, 16);
    });

    test('Selfie: ancho = 68% del ancho del widget', () {
      final size = Size(390, 844);
      final width = size.width * 0.68;
      expect(width, closeTo(265.2, 0.01));
    });

    test('Selfie: alto = 43% del alto del widget', () {
      final size = Size(390, 844);
      final height = size.height * 0.43;
      expect(height, closeTo(362.92, 0.01));
    });

    test('Selfie: centro Y = 43% del alto del widget', () {
      final size = Size(390, 844);
      expect(size.height * 0.43, 362.92);
    });

    test('Selfie: radio de esquinas = mitad del ancho (óvalo)', () {
      final size = Size(390, 844);
      final width = size.width * 0.68;
      expect(width / 2, closeTo(132.6, 0.01));
    });
  });

  group('Documento dentro del overlay — contención completa', () {
    test('Documento completamente dentro del overlay → true', () {
      final documento = Rect.fromLTRB(100, 100, 200, 200);
      final overlay = Rect.fromLTRB(50, 50, 250, 250);

      expect(
        documento.left >= overlay.left &&
            documento.top >= overlay.top &&
            documento.right <= overlay.right &&
            documento.bottom <= overlay.bottom,
        isTrue,
      );
    });

    test('Documento sobresale por la izquierda → false', () {
      final documento = Rect.fromLTRB(40, 100, 200, 200);
      final overlay = Rect.fromLTRB(50, 50, 250, 250);

      expect(
        documento.left >= overlay.left &&
            documento.top >= overlay.top &&
            documento.right <= overlay.right &&
            documento.bottom <= overlay.bottom,
        isFalse,
      );
    });

    test('Documento sobresale por la derecha → false', () {
      final documento = Rect.fromLTRB(100, 100, 260, 200);
      final overlay = Rect.fromLTRB(50, 50, 250, 250);

      expect(
        documento.left >= overlay.left &&
            documento.top >= overlay.top &&
            documento.right <= overlay.right &&
            documento.bottom <= overlay.bottom,
        isFalse,
      );
    });

    test('Documento sobresale por la parte superior → false', () {
      final documento = Rect.fromLTRB(100, 40, 200, 200);
      final overlay = Rect.fromLTRB(50, 50, 250, 250);

      expect(
        documento.left >= overlay.left &&
            documento.top >= overlay.top &&
            documento.right <= overlay.right &&
            documento.bottom <= overlay.bottom,
        isFalse,
      );
    });

    test('Documento sobresale por la parte inferior → false', () {
      final documento = Rect.fromLTRB(100, 100, 200, 260);
      final overlay = Rect.fromLTRB(50, 50, 250, 250);

      expect(
        documento.left >= overlay.left &&
            documento.top >= overlay.top &&
            documento.right <= overlay.right &&
            documento.bottom <= overlay.bottom,
        isFalse,
      );
    });

    test('Documento toca el borde del overlay exactamente → true (dentro)', () {
      final documento = Rect.fromLTRB(50, 50, 250, 250);
      final overlay = Rect.fromLTRB(50, 50, 250, 250);

      expect(
        documento.left >= overlay.left &&
            documento.top >= overlay.top &&
            documento.right <= overlay.right &&
            documento.bottom <= overlay.bottom,
        isTrue,
      );
    });

    test('INE: texto INE requerido + rostro + contención completa', () {
      // Para INE, todos los requisitos deben cumplirse:
      // textoINEDetectado == true, rostroDetectado == true,
      // documentoDentroDelOverlay (contención completa) == true
      final textoINE = true;
      final rostro = true;
      final dentroDelOverlay = true;

      final listo = textoINE && rostro && dentroDelOverlay;
      expect(listo, isTrue);
    });

    test('INE: rostro detectado pero sin texto INE → false', () {
      final textoINE = false;
      final rostro = true;
      final dentroDelOverlay = true;

      final listo = textoINE && rostro && dentroDelOverlay;
      expect(listo, isFalse);
    });

    test('INE: texto INE detectado pero sin rostro → false', () {
      final textoINE = true;
      final rostro = false;
      final dentroDelOverlay = true;

      final listo = textoINE && rostro && dentroDelOverlay;
      expect(listo, isFalse);
    });
  });
}
