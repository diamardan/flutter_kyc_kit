import 'package:flutter_test/flutter_test.dart';

import 'package:identity_verification_kit/src/core/models/capture_progress.dart';

void main() {
  group('CaptureProgress — estado inicial', () {
    test('inicial tiene las 4 etapas pendientes', () {
      const p = CaptureProgress.inicial;
      expect(p.texto, CaptureStepState.pending);
      expect(p.rostro, CaptureStepState.pending);
      expect(p.encuadre, CaptureStepState.pending);
      expect(p.captura, CaptureStepState.pending);
      expect(p.todasCompletadas, isFalse);
      expect(p.nombreEtapaActual, 'Revisar texto');
    });

    test('las 4 etapas exponen nombre y estado en orden', () {
      const p = CaptureProgress.inicial;
      expect(p.pasos.map((s) => s.nombre), [
        'Revisar texto',
        'Revisar rostro',
        'Revisar encuadre',
        'Capturar foto',
      ]);
      expect(p.pasos.every((s) => s.estado == CaptureStepState.pending),
          isTrue);
    });
  });

  group('CaptureProgress.derivar — validación por etapa', () {
    CaptureProgress derivar({
      required CaptureProgress anterior,
      bool texto = false,
      bool rostro = false,
      bool encuadre = false,
      bool enCurso = false,
      bool completada = false,
      bool error = false,
    }) =>
        CaptureProgress.derivar(
          anterior: anterior,
          textoAcumulado: texto,
          rostroAcumulado: rostro,
          encuadreEstable: encuadre,
          capturaEnCurso: enCurso,
          capturaCompletada: completada,
          capturaError: error,
        );

    test('sin detección, solo la primera etapa queda activa', () {
      final p = derivar(anterior: CaptureProgress.inicial);
      expect(p.texto, CaptureStepState.active);
      expect(p.rostro, CaptureStepState.pending);
      expect(p.encuadre, CaptureStepState.pending);
      expect(p.captura, CaptureStepState.pending);
    });

    test('el encuadre NO se activa sin estabilidad real', () {
      final p = derivar(
        anterior: CaptureProgress.inicial,
        texto: true,
        rostro: true,
      );
      expect(p.texto, CaptureStepState.completed);
      expect(p.rostro, CaptureStepState.completed);
      expect(p.encuadre, CaptureStepState.active);
      expect(p.captura, CaptureStepState.pending);
    });

    test('con estabilidad, la etapa de captura queda activa (no completada)',
        () {
      final p = derivar(
        anterior: CaptureProgress.inicial,
        texto: true,
        rostro: true,
        encuadre: true,
      );
      expect(p.encuadre, CaptureStepState.completed);
      expect(p.captura, CaptureStepState.active);
      expect(p.todasCompletadas, isFalse);
    });

    test('la captura solo se completa cuando la fotografía ya existe', () {
      final enCurso = derivar(
        anterior: CaptureProgress.inicial,
        texto: true,
        rostro: true,
        encuadre: true,
        enCurso: true,
      );
      expect(enCurso.captura, CaptureStepState.active);

      final completada = derivar(
        anterior: enCurso,
        texto: true,
        rostro: true,
        encuadre: true,
        completada: true,
      );
      expect(completada.captura, CaptureStepState.completed);
      expect(completada.todasCompletadas, isTrue);
      expect(completada.nombreEtapaActual, isNull);
    });
  });

  group('CaptureProgress.derivar — latch y no regresión', () {
    test('una etapa completada no retrocede por frames negativos', () {
      var p = CaptureProgress.derivar(
        anterior: CaptureProgress.inicial,
        textoAcumulado: true,
        rostroAcumulado: true,
        encuadreEstable: true,
        capturaEnCurso: false,
        capturaCompletada: false,
        capturaError: false,
      );
      expect(p.texto, CaptureStepState.completed);
      expect(p.rostro, CaptureStepState.completed);
      expect(p.encuadre, CaptureStepState.completed);

      // Frames posteriores negativos (sin texto, sin rostro, sin estabilidad).
      p = CaptureProgress.derivar(
        anterior: p,
        textoAcumulado: false,
        rostroAcumulado: false,
        encuadreEstable: false,
        capturaEnCurso: false,
        capturaCompletada: false,
        capturaError: false,
      );
      expect(p.texto, CaptureStepState.completed);
      expect(p.rostro, CaptureStepState.completed);
      expect(p.encuadre, CaptureStepState.completed);
    });

    test('una detección aislada no completa etapas que no están acumuladas',
        () {
      // El acumulado llega en false: un frame aislado no debe completar.
      final p = CaptureProgress.derivar(
        anterior: CaptureProgress.inicial,
        textoAcumulado: false,
        rostroAcumulado: false,
        encuadreEstable: false,
        capturaEnCurso: false,
        capturaCompletada: false,
        capturaError: false,
      );
      expect(p.texto, CaptureStepState.active);
      expect(p.rostro, CaptureStepState.pending);
      expect(p.encuadre, CaptureStepState.pending);
      expect(p.captura, CaptureStepState.pending);
    });

    test('error de captura se mantiene hasta un nuevo intento', () {
      final base = CaptureProgress.derivar(
        anterior: CaptureProgress.inicial,
        textoAcumulado: true,
        rostroAcumulado: true,
        encuadreEstable: true,
        capturaEnCurso: false,
        capturaCompletada: false,
        capturaError: false,
      );

      final conError = CaptureProgress.derivar(
        anterior: base,
        textoAcumulado: true,
        rostroAcumulado: true,
        encuadreEstable: true,
        capturaEnCurso: false,
        capturaCompletada: false,
        capturaError: true,
      );
      expect(conError.captura, CaptureStepState.error);

      // Sigue llegando con estabilidad, pero sin nuevo intento: el error
      // persiste (recuperación controlada, no parpadeo).
      final sigueError = CaptureProgress.derivar(
        anterior: conError,
        textoAcumulado: true,
        rostroAcumulado: true,
        encuadreEstable: true,
        capturaEnCurso: false,
        capturaCompletada: false,
        capturaError: true,
      );
      expect(sigueError.captura, CaptureStepState.error);

      // Nuevo intento manual: vuelve a «en curso».
      final reintento = CaptureProgress.derivar(
        anterior: conError,
        textoAcumulado: true,
        rostroAcumulado: true,
        encuadreEstable: true,
        capturaEnCurso: true,
        capturaCompletada: false,
        capturaError: false,
      );
      expect(reintento.captura, CaptureStepState.active);
    });
  });

  group('CaptureProgress — igualdad (para evitar setState por frame)', () {
    test('estados idénticos son iguales', () {
      const a = CaptureProgress(
        texto: CaptureStepState.completed,
        rostro: CaptureStepState.completed,
        encuadre: CaptureStepState.active,
        captura: CaptureStepState.pending,
      );
      const b = CaptureProgress(
        texto: CaptureStepState.completed,
        rostro: CaptureStepState.completed,
        encuadre: CaptureStepState.active,
        captura: CaptureStepState.pending,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('estados distintos no son iguales', () {
      const a = CaptureProgress(
        texto: CaptureStepState.completed,
        rostro: CaptureStepState.completed,
        encuadre: CaptureStepState.active,
        captura: CaptureStepState.pending,
      );
      const b = CaptureProgress(
        texto: CaptureStepState.completed,
        rostro: CaptureStepState.completed,
        encuadre: CaptureStepState.completed,
        captura: CaptureStepState.pending,
      );
      expect(a == b, isFalse);
    });
  });
}
