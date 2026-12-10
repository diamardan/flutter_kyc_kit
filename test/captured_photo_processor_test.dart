import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:identity_verification_kit/identity_verification_kit.dart';

void main() {
  group('CapturedPhotoProcessor.rectEnPixeles', () {
    test('fracciones centrales se convierten a píxeles proporcionales', () {
      final rect = CapturedPhotoProcessor.rectEnPixeles(
        const Size(1080, 1920),
        const Rect.fromLTRB(0.1, 0.25, 0.9, 0.75),
      );

      expect(rect.left, closeTo(108, 0.001));
      expect(rect.top, closeTo(480, 0.001));
      expect(rect.right, closeTo(972, 0.001));
      expect(rect.bottom, closeTo(1440, 0.001));
    });

    test('fracciones fuera de rango se recortan a los bordes', () {
      final rect = CapturedPhotoProcessor.rectEnPixeles(
        const Size(1000, 2000),
        const Rect.fromLTRB(-0.2, 0.1, 1.3, 0.9),
      );

      expect(rect.left, 0);
      expect(rect.right, 1000);
      expect(rect.top, closeTo(200, 0.001));
      expect(rect.bottom, closeTo(1800, 0.001));
    });

    test('rect degenerado devuelve Rect.zero', () {
      final rect = CapturedPhotoProcessor.rectEnPixeles(
        const Size(1000, 2000),
        const Rect.fromLTRB(0.5, 0.5, 0.5, 0.9),
      );

      expect(rect, Rect.zero);
    });

    test('imagen vacía devuelve Rect.zero', () {
      final rect = CapturedPhotoProcessor.rectEnPixeles(
        Size.zero,
        const Rect.fromLTRB(0.1, 0.1, 0.9, 0.9),
      );

      expect(rect, Rect.zero);
    });
  });

  group('CapturedPhotoProcessor.expandir', () {
    test('expande proporcional al rect y respeta márgenes distintos', () {
      // rect 0.4x0.4 en centro; horizontal 10% → ±0.04 en x;
      // inferior 30% → +0.12 en y abajo.
      final r = CapturedPhotoProcessor.expandir(
        const Rect.fromLTRB(0.3, 0.3, 0.7, 0.7),
        margenHorizontal: 0.10,
        margenInferior: 0.30,
      );

      expect(r.left, closeTo(0.26, 0.001));
      expect(r.right, closeTo(0.74, 0.001));
      expect(r.top, closeTo(0.26, 0.001));
      expect(r.bottom, closeTo(0.82, 0.001));
    });

    test('recorta a 0..1 en los bordes', () {
      final r = CapturedPhotoProcessor.expandir(
        const Rect.fromLTRB(0.0, 0.5, 0.5, 1.0),
        margenHorizontal: 0.5,
      );

      expect(r.left, 0);
      expect(r.bottom, 1);
    });
  });
}
