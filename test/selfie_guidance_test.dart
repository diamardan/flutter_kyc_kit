import 'package:flutter_test/flutter_test.dart';
import 'package:identity_verification_kit/identity_verification_kit.dart';

void main() {
  group('SelfieGuidance — pasos', () {
    test('sin rostro → centrar', () {
      expect(
        SelfieGuidance.pasoActual(
          rostroDetectado: false,
          rostroCentrado: false,
          yaw: 0,
          pitch: 0,
        ),
        SelfieGuidanceStep.centrar,
      );
    });

    test('rostro fuera del centro → centrar aunque mire al frente', () {
      expect(
        SelfieGuidance.pasoActual(
          rostroDetectado: true,
          rostroCentrado: false,
          yaw: 0,
          pitch: 0,
        ),
        SelfieGuidanceStep.centrar,
      );
    });

    test('centrado pero girado → mirar al frente', () {
      expect(
        SelfieGuidance.pasoActual(
          rostroDetectado: true,
          rostroCentrado: true,
          yaw: 30,
          pitch: 0,
        ),
        SelfieGuidanceStep.mirarFrente,
      );
      expect(
        SelfieGuidance.pasoActual(
          rostroDetectado: true,
          rostroCentrado: true,
          yaw: 0,
          pitch: -25,
        ),
        SelfieGuidanceStep.mirarFrente,
      );
    });

    test('centrado y de frente → no moverse', () {
      expect(
        SelfieGuidance.pasoActual(
          rostroDetectado: true,
          rostroCentrado: true,
          yaw: 10,
          pitch: -12,
        ),
        SelfieGuidanceStep.noMoverse,
      );
    });

    test('sin ángulos de ML Kit no bloquea el paso de frente', () {
      expect(
        SelfieGuidance.pasoActual(
          rostroDetectado: true,
          rostroCentrado: true,
          yaw: null,
          pitch: null,
        ),
        SelfieGuidanceStep.noMoverse,
      );
    });

    test('mensajes en orden: centrar, mirar al frente, no moverse', () {
      expect(
        SelfieGuidance.mensajePara(SelfieGuidanceStep.centrar),
        'Centra tu rostro en el marco',
      );
      expect(
        SelfieGuidance.mensajePara(SelfieGuidanceStep.mirarFrente),
        'Mira al frente',
      );
      expect(
        SelfieGuidance.mensajePara(SelfieGuidanceStep.noMoverse),
        'Permanezca quieto, por favor',
      );
    });
  });
}
