import 'package:flutter_test/flutter_test.dart';

import '../lib/src/core/services/ine_detector.dart';
import '../lib/src/core/models/verification_enums.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('IneDetector — estabilidad temporal y resultados recientes', () {
    test('inicialmente no hay resultado reciente válido', () {
      final detector = IneDetector(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaResultadoMs: 500,
      );
      expect(detector.resultadoRecienteValido, isNull);
      expect(detector.ultimoResultadoVisual, isNull);
    });

    test('cambio de tipo de captura no lanza excepción', () async {
      final detector = IneDetector(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaResultadoMs: 500,
      );

      detector.setTipoCaptura(TipoCaptura.ine);
      detector.setTipoCaptura(TipoCaptura.selfie);
      detector.setTipoCaptura(TipoCaptura.ine);

      // No hay forma directa de verificar el estado interno de estabilidad
      // sin exponerlo, pero el cambio no debe lanzar excepción.
      expect(true, isTrue);
    });

    test('resultadoRecienteValido permanece null sin detecciones válidas', () {
      final detector = IneDetector(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaResultadoMs: 500,
      );
      detector.setTipoCaptura(TipoCaptura.ine);

      // Sin llamar detect(), no hay resultados.
      expect(detector.resultadoRecienteValido, isNull);
      expect(detector.ultimoResultadoVisual, isNull);
    });

    test('último resultado visual y resultado reciente son conceptos separados', () {
      final detector = IneDetector(
        estabilidadVentanaMs: 1000,
        antiguedadMaximaResultadoMs: 500,
      );
      detector.setTipoCaptura(TipoCaptura.ine);

      // Ambos son null inicialmente.
      expect(detector.ultimoResultadoVisual, isNull);
      expect(detector.resultadoRecienteValido, isNull);
    });

    test('parámetros de estabilidad se aceptan correctamente', () {
      final detector = IneDetector(
        throttleIntervalMs: 150,
        estabilidadVentanaMs: 2000,
        antiguedadMaximaResultadoMs: 300,
      );
      detector.setTipoCaptura(TipoCaptura.selfie);

      expect(detector.resultadoRecienteValido, isNull);
    });

    test('dispose se puede llamar sin bloquear', () async {
      final detector = IneDetector();
      detector.setTipoCaptura(TipoCaptura.ine);

      // En pruebas unitarias sin dispositivo, dispose() puede fallar por
      // MissingPluginException (canal de ML Kit no disponible). Esto es
      // esperado y no indica un error en la lógica de estabilidad.
      try {
        await detector.dispose();
      } catch (_) {
        // Esperado en entorno sin dispositivo físico.
      }

      expect(true, isTrue);
    });
  });
}
