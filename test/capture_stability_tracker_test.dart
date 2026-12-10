import 'package:flutter_test/flutter_test.dart';

import '../lib/src/core/services/capture_stability_tracker.dart';

void main() {
  group('CaptureStabilityTracker - estabilidad temporal determinística', () {
    // -----------------------------------------------------------------------
    // 1. Detección positiva durante un segundo alcanza estabilidad
    // -----------------------------------------------------------------------
    test('1. Detección positiva durante un segundo alcanza estabilidad', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);
      DateTime tiempo = inicio;
      final tracker = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => tiempo,
      );

      // t=0
      expect(tracker.update(isReady: true, timestamp: tiempo), isFalse);
      tiempo = tiempo.add(const Duration(milliseconds: 472));

      // t=472
      expect(tracker.update(isReady: true, timestamp: tiempo), isFalse);
      tiempo = tiempo.add(const Duration(milliseconds: 472));

      // t=944
      expect(tracker.update(isReady: true, timestamp: tiempo), isFalse);
      tiempo = tiempo.add(const Duration(milliseconds: 472));

      // t=1416 -> estabilidad alcanzada
      expect(tracker.update(isReady: true, timestamp: tiempo), isTrue);
      expect(tracker.isStable, isTrue);
    });

    // -----------------------------------------------------------------------
    // 2. Escenario B: 2488 ms NO alcanza estabilidad (944 ms desde 1544 ms)
    // -----------------------------------------------------------------------
    test('2. Escenario B: 2488 ms no alcanza estabilidad (944 ms desde 1544 ms)', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);
      DateTime tiempo = inicio;
      final tracker = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => tiempo,
      );

      // t=0
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));

      // t=472
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 600));

      // t=1072: obsoleto (600 ms desde 472 > 500 ms), reinicia sin iniciar ventana
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));

      // t=1544: positiva, inicia nueva ventana
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));

      // t=2016: positiva, 472 ms desde 1544
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));

      // t=2488: positiva, 944 ms desde 1544 < 1000 ms -> NO estable
      final resultado = tracker.update(isReady: true, timestamp: tiempo);
      expect(resultado, isFalse);
      expect(tracker.isStable, isFalse);
      expect(tracker.tiempoAcumuladoEstabilidadMs, 944);
    });

    // -----------------------------------------------------------------------
    // 3. Escenario E: 2416 ms obsoleto; 2501 ms inicia nueva ventana
    // -----------------------------------------------------------------------
    test('3. Escenario E: 2416 ms obsoleto, 2501 ms inicia nueva ventana', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);
      DateTime tiempo = inicio;
      final tracker = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => tiempo,
      );

      // t=0
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));

      // t=472
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));

      // t=944: no listo
      tracker.update(isReady: false, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));

      // t=1416: inicia ventana
      tracker.update(isReady: true, timestamp: tiempo);
      expect(tracker.isStable, isFalse);
      tiempo = tiempo.add(const Duration(milliseconds: 1000));

      // t=2416: 1000 ms desde 1416 > 500 ms -> obsoleto
      tracker.update(isReady: true, timestamp: tiempo);
      expect(tracker.isStable, isFalse);
      expect(tracker.tieneResultadoReciente, isFalse);
      expect(tracker.ultimoResultadoRecienteObsoleto, isTrue);
      expect(tracker.motivoUltimoReinicio, 'resultado_obsoleto');
      tiempo = tiempo.add(const Duration(milliseconds: 85));

      // t=2501: inicia nueva ventana
      final resultado = tracker.update(isReady: true, timestamp: tiempo);
      expect(resultado, isFalse);
      expect(tracker.isStable, isFalse);
      expect(tracker.tiempoAcumuladoEstabilidadMs, 0);
      expect(tracker.tieneResultadoReciente, isTrue);
    });

    // -----------------------------------------------------------------------
    // 4. Timestamp repetido (<=) se rechaza, ningún estado cambia
    // -----------------------------------------------------------------------
    test('4. Timestamp repetido se rechaza, ningún estado cambia', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);
      DateTime tiempo = inicio;
      final tracker = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => tiempo,
      );

      tracker.update(isReady: true, timestamp: tiempo);
      expect(tracker.tiempoAcumuladoEstabilidadMs, 0);

      // Mismo timestamp: se rechaza
      expect(tracker.update(isReady: true, timestamp: tiempo), isFalse);
      expect(tracker.isStable, isFalse);
      expect(tracker.tiempoAcumuladoEstabilidadMs, 0);
      expect(tracker.motivoUltimoReinicio, isNull);
    });

    // -----------------------------------------------------------------------
    // 5. Timestamp regresivo: ningún estado cambia
    // -----------------------------------------------------------------------
    test('5. Timestamp regresivo: ningún estado cambia', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);
      DateTime tiempo = inicio;
      final tracker = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => tiempo,
      );

      // Llega a estabilidad en t=1000
      tracker.update(isReady: true, timestamp: tiempo); // t=0
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      tracker.update(isReady: true, timestamp: tiempo); // t=472
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      tracker.update(isReady: true, timestamp: tiempo); // t=944
      tiempo = tiempo.add(const Duration(milliseconds: 56));
      tracker.update(isReady: true, timestamp: tiempo); // t=1000
      expect(tracker.isStable, isTrue);
      expect(tracker.tiempoAcumuladoEstabilidadMs, 1000);

      // Timestamp regresivo (t=500 <= t=1000): se rechaza, sin cambios
      final tiempoRegresivo = inicio.add(const Duration(milliseconds: 500));
      expect(tracker.update(isReady: true, timestamp: tiempoRegresivo), isFalse);
      expect(tracker.isStable, isTrue);
      expect(tracker.tiempoAcumuladoEstabilidadMs, 1000);
      expect(tracker.tieneResultadoReciente, isTrue);
      expect(tracker.ultimoTimestampProcesado, equals(tiempo));
    });

    // -----------------------------------------------------------------------
    // 6. Resultado negativo: tieneResultadoReciente es false
    // -----------------------------------------------------------------------
    test('6. Resultado negativo: tieneResultadoReciente es false', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);
      DateTime tiempo = inicio;
      final tracker = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => tiempo,
      );

      tracker.update(isReady: true, timestamp: tiempo);
      expect(tracker.tieneResultadoReciente, isTrue);

      tiempo = tiempo.add(const Duration(milliseconds: 100));
      tracker.update(isReady: false, timestamp: tiempo);
      expect(tracker.tieneResultadoReciente, isFalse);
      expect(tracker.isStable, isFalse);
      expect(tracker.ultimoIsReady, isFalse);
      expect(tracker.motivoUltimoReinicio, 'resultado_no_listo');
      expect(tracker.tiempoAcumuladoEstabilidadMs, 0);
    });

    // -----------------------------------------------------------------------
    // 7. Reloj sin frames: avanzar el reloj inyectado y comprobar que vence la vigencia
    //    Sin llamar a setTiempoActual() manualmente entre frames.
    // -----------------------------------------------------------------------
    test('7. Reloj sin frames: vencer vigencia al avanzar el reloj', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);
      DateTime tiempo = inicio;
      final tracker = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => tiempo,
      );

      tracker.update(isReady: true, timestamp: tiempo);
      expect(tracker.tieneResultadoReciente, isTrue);
      expect(tracker.ultimoResultadoRecienteObsoleto, isFalse);

      // Avanzar el reloj sin nuevos frames: 600 ms > 500 ms, obsoleto
      tiempo = tiempo.add(const Duration(milliseconds: 600));
      expect(tracker.tieneResultadoReciente, isFalse);
      expect(tracker.ultimoResultadoRecienteObsoleto, isTrue);
      expect(tracker.isStable, isFalse);
    });

    // -----------------------------------------------------------------------
    // 8. isStable deja de autorizar cuando vence la vigencia del resultado positivo
    // -----------------------------------------------------------------------
    test('8. isStable deja de autorizar cuando vence la vigencia', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);
      DateTime tiempo = inicio;
      final tracker = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => tiempo,
      );

      // Frames cercanos para llegar a estabilidad
      tracker.update(isReady: true, timestamp: tiempo); // t=0
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      tracker.update(isReady: true, timestamp: tiempo); // t=472
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      tracker.update(isReady: true, timestamp: tiempo); // t=944

      // Avanzar reloj a t=1000 (sin frame): estabilidad alcanzada
      tiempo = tiempo.add(const Duration(milliseconds: 56));
      expect(tracker.isStable, isTrue);
      expect(tracker.tieneResultadoReciente, isTrue);

      // Avanzar reloj a t=1500: resultado positivo obsoleto (556 ms > 500 ms)
      tiempo = tiempo.add(const Duration(milliseconds: 500));
      expect(tracker.isStable, isFalse);
      expect(tracker.tieneResultadoReciente, isFalse);
      expect(tracker.ultimoResultadoRecienteObsoleto, isTrue);
    });

    // -----------------------------------------------------------------------
    // 9. invalidarResultadoReciente: limpia continuidad y último resultado positivo
    // -----------------------------------------------------------------------
    test('9. invalidarResultadoReciente limpia estado y diagnósticos', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);
      DateTime tiempo = inicio;
      final tracker = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => tiempo,
      );

      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      tracker.update(isReady: true, timestamp: tiempo);
      expect(tracker.isStable, isTrue);
      expect(tracker.tieneResultadoReciente, isTrue);

      tracker.invalidarResultadoReciente();
      expect(tracker.tieneResultadoReciente, isFalse);
      expect(tracker.isStable, isFalse);
      expect(tracker.tiempoAcumuladoEstabilidadMs, 0);
      expect(tracker.motivoUltimoReinicio, isNull);
    });

    // -----------------------------------------------------------------------
    // 10. reiniciar: limpia completamente estado y diagnósticos
    // -----------------------------------------------------------------------
    test('10. reiniciar limpia completamente estado y diagnósticos', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);
      DateTime tiempo = inicio;
      final tracker = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => tiempo,
      );

      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      tracker.update(isReady: true, timestamp: tiempo);
      expect(tracker.isStable, isTrue);
      expect(tracker.ultimoIsReady, isTrue);

      tracker.reiniciar();
      expect(tracker.isStable, isFalse);
      expect(tracker.tieneResultadoReciente, isFalse);
      expect(tracker.tiempoAcumuladoEstabilidadMs, 0);
      expect(tracker.tiempoRestanteEstabilidadMs, 1000);
      expect(tracker.ultimoIsReady, isNull);
      expect(tracker.motivoUltimoReinicio, isNull);
      expect(tracker.ultimoResultadoRecienteObsoleto, isTrue);
      expect(tracker.ultimoTimestampProcesado, isNull);
    });

    // -----------------------------------------------------------------------
    // 11. Varios frames obsoletos consecutivos no alcanzan estabilidad
    // -----------------------------------------------------------------------
    test('11. Varios frames obsoletos consecutivos no alcanzan estabilidad', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);
      DateTime tiempo = inicio;
      final tracker = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => tiempo,
      );

      tracker.update(isReady: true, timestamp: tiempo); // t=0
      for (int i = 1; i <= 10; i++) {
        tiempo = tiempo.add(const Duration(seconds: 1));
        tracker.update(isReady: true, timestamp: tiempo);
      }
      // El último frame inició una nueva ventana, pero no alcanzó estabilidad
      expect(tracker.isStable, isFalse);
      expect(tracker.tiempoAcumuladoEstabilidadMs, 0);
    });

    // -----------------------------------------------------------------------
    // 12. Umbral exacto: 500 ms no es obsoleto, 501 ms sí
    // -----------------------------------------------------------------------
    test('12. Umbral exacto de antigüedad', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);

      // 500 ms desde el previo NO es obsoleto (500 > 500 es falso)
      final trackerA = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => inicio,
      );
      trackerA.update(isReady: true, timestamp: inicio); // t=0
      trackerA.update(isReady: true, timestamp: inicio.add(const Duration(milliseconds: 500))); // t=500
      expect(trackerA.tieneResultadoReciente, isTrue);
      expect(trackerA.ultimoResultadoRecienteObsoleto, isFalse);

      // 501 ms desde el previo SÍ es obsoleto (501 > 500)
      final trackerB = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => inicio,
      );
      trackerB.update(isReady: true, timestamp: inicio); // t=0
      trackerB.update(isReady: true, timestamp: inicio.add(const Duration(milliseconds: 501))); // t=501
      expect(trackerB.tieneResultadoReciente, isFalse);
      expect(trackerB.ultimoResultadoRecienteObsoleto, isTrue);
    });

    // -----------------------------------------------------------------------
    // 13. Captura automática tras varios frames estables
    // -----------------------------------------------------------------------
    test('13. Captura automática tras varios frames estables', () {
      final inicio = DateTime(2026, 1, 1, 12, 0, 0);
      DateTime tiempo = inicio;
      final tracker = CaptureStabilityTracker(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaMs: 500,
        intervaloMaximoEntreObservacionesMs: 2000,
        reloj: () => tiempo,
      );

      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      tracker.update(isReady: true, timestamp: tiempo);
      tiempo = tiempo.add(const Duration(milliseconds: 472));
      expect(
        tracker.update(isReady: true, timestamp: tiempo),
        isTrue,
      );
      expect(tracker.isStable, isTrue);
    });

    // -----------------------------------------------------------------------
    // 14. PRUEBA OBLIGATORIA: reloj avanza sin nuevos frames y vence la vigencia
    //
    // El tracker recibe varias observaciones positivas con timestamps
    // explícitos. Luego se deja de enviar observaciones, pero el reloj
    // inyectado continúa avanzando. Al superar antiguedadMaximaMs,
    // tieneResultadoReciente debe ser false e isStable debe ser false,
    // sin necesidad de recibir otro frame ni llamar manualmente a
    // setTiempoActual().
    // -----------------------------------------------------------------------
    test(
      '14. Reloj avanza sin frames: vence vigencia sin nuevos frames ni setTiempoActual',
      () {
        final inicio = DateTime(2026, 1, 1, 12, 0, 0);
        DateTime tiempo = inicio;
        final tracker = CaptureStabilityTracker(
          estabilidadVentanaMs: 1000,
          antiguedadMaximaMs: 500,
          intervaloMaximoEntreObservacionesMs: 2000,
          reloj: () => tiempo,
        );

        // Varias observaciones positivas con timestamps explícitos
        tracker.update(isReady: true, timestamp: tiempo); // t=0
        tiempo = tiempo.add(const Duration(milliseconds: 472));
        tracker.update(isReady: true, timestamp: tiempo); // t=472
        tiempo = tiempo.add(const Duration(milliseconds: 472));
        tracker.update(isReady: true, timestamp: tiempo); // t=944

        // El reloj alcanza t=1000: estabilidad alcanzada
        tiempo = tiempo.add(const Duration(milliseconds: 56));
        expect(tracker.isStable, isTrue);
        expect(tracker.tieneResultadoReciente, isTrue);

        // Se deja de enviar observaciones. El reloj inyectado continúa
        // avanzando por sí mismo (no hay más llamadas a update).
        // t=1500: resultado positivo obsoleto (556 ms > 500 ms)
        tiempo = tiempo.add(const Duration(milliseconds: 500));

        // Sin nuevo frame, sin setTiempoActual: el getter usa el reloj inyectado
        expect(tracker.tieneResultadoReciente, isFalse);
        expect(tracker.isStable, isFalse);
        expect(tracker.ultimoResultadoRecienteObsoleto, isTrue);
      },
    );
  });
}
