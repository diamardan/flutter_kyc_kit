# identity_verification_kit

Paquete Flutter standalone para un flujo guiado de captura de INE mexicana y selfie.

> Estado: MVP de captura / base de integración. Este paquete todavía NO certifica la autenticidad de una INE, NO realiza detección documental automática, NO ejecuta face matching y NO realiza liveness. Esas capacidades requieren analizadores/proveedores reales conectados mediante los contratos incluidos.

## Requisitos

- Flutter 3.29+ / Dart 3.7+
- Android e iOS
- Permisos de cámara configurados en la aplicación anfitriona

## Instalación local

```yaml
dependencies:
  identity_verification_kit:
    path: ../identity_verification_kit
```

También puede instalarse desde Git cuando se publique el repositorio:

```yaml
dependencies:
  identity_verification_kit:
    git:
      url: https://github.com/ORGANIZATION/identity_verification_kit.git
      ref: main
```

## Uso

```dart
import 'package:flutter/material.dart';
import 'package:identity_verification_kit/identity_verification_kit.dart';

class VerifyIdentityPage extends StatelessWidget {
  const VerifyIdentityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return IdentityVerificationFlow(
      config: const IdentityVerificationConfig(
        documentType: IdentityDocumentType.mexicanIne,
        autoCapture: false,
        selfieCountdown: Duration(seconds: 3),
      ),
      theme: const IdentityVerificationTheme(
        primaryColor: Color(0xFFF5C600),
        foregroundColor: Color(0xFF171717),
      ),
      onCompleted: (result) {
        // result.front, result.back, result.selfie son XFile.
        // Enviar a un backend seguro; no asumir que ya están verificadas.
      },
      onCancelled: () {},
      onError: (error) {
        debugPrint('Identity verification error: $error');
      },
    );
  }
}
```

## Permisos

### Android

En `android/app/src/main/AndroidManifest.xml`, dentro de `<manifest>`:

```xml
<uses-permission android:name="android.permission.CAMERA" />
```

### iOS

En `ios/Runner/Info.plist`:

```xml
<key>NSCameraUsageDescription</key>
<string>Necesitamos usar la cámara para capturar tu INE y selfie.</string>
```

## Alcance actual

Incluye:
- Flujo secuencial de onboarding, anverso, reverso, instrucciones de selfie y selfie.
- Cámara frontal/trasera.
- Overlay visual para documento y rostro.
- Captura y retorno de tres archivos.
- Tema configurable.
- Contratos para analizadores documentales, detección facial, face matching y liveness.
- Estados y modelos iniciales.

No incluye todavía:
- Detección automática de los cuatro bordes de INE.
- Evaluación real de sombras, reflejos, desenfoque o perspectiva en vivo.
- Detección facial en stream ni validación de posición durante los tres segundos.
- OCR de INE.
- Comparación biométrica.
- Prueba de vida.
- Persistencia cifrada / backend / retención y borrado de documentos.

`autoCapture` se mantiene desactivado. No se debe activar hasta conectar un analizador en tiempo real que certifique que el documento/rostro está bien posicionado y la imagen cumple umbrales de calidad. El contador de selfie actual es una interacción guiada iniciada por el usuario; no es una validación facial.

## Arquitectura de proveedores

Implementar `DocumentCaptureAnalyzer`, `FaceCaptureAnalyzer`, `FaceMatchingProvider` y `LivenessProvider` para integrar motores reales. El matching y liveness deben ejecutarse en un proveedor confiable, con consentimiento, cifrado, política de retención y controles contra replay.

## Versionado

Este entregable es `0.1.0` (base inicial). Ejecutar `flutter pub get`, `dart format lib test` y `flutter analyze` dentro del paquete antes de integrarlo en producción.
