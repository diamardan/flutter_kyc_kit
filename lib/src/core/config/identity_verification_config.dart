import 'dart:ui' show Color;

import '../models/verification_enums.dart';

class IdentityVerificationConfig {
  const IdentityVerificationConfig({
    this.documentType = IdentityDocumentType.mexicanIne,
    this.autoCapture = false,
    this.selfieCountdown = const Duration(seconds: 3),
    this.captureTimeout = const Duration(seconds: 45),
    this.imageQuality = 95,
    this.showProgressIndicator = true,
    this.showCaptureProgressBar = false,
    this.overlayOutsideColor = const Color(0xFFFFFFFF),
    this.autoCropToOverlay = false,
    this.autoCropMarginFraction = 0.10,
    this.preCaptureFocusDelay = const Duration(milliseconds: 900),
    this.allowRetake = true,
    this.debugDetector = false,
    this.stableFramesForAutoCapture = 10,
    this.manualCaptureTimeout = const Duration(seconds: 25),
    this.onboardingTitle = 'Verifiquemos tu identidad',
    this.onboardingDescription =
        'Necesitamos validar tu identidad para proteger tu cuenta.',
    this.privacyNotice =
        'Tus documentos e imágenes se utilizarán únicamente para el proceso de verificación, conforme al aviso de privacidad de la aplicación.',
    this.frontInstructions =
        'Coloca el anverso de tu INE sobre una superficie plana. Evita sombras y reflejos.',
    this.backInstructions = 'Gira tu INE y coloca el reverso dentro del marco.',
    this.selfieInstructions =
        'Retira gorras y accesorios que oculten tu rostro. Busca iluminación uniforme y mira a la cámara.',
    this.reviewButtonLabel = 'Continuar',
    this.reviewDescription =
        'Revisa que las imágenes se vean bien antes de continuar.',
    this.showReviewImages = true,
    this.reviewSuccessMessage =
        'Tus documentos de identidad fueron capturados correctamente.',
  }) : assert(imageQuality >= 1 && imageQuality <= 100);

  final IdentityDocumentType documentType;

  /// Reserved for a real-time CaptureReadinessAnalyzer integration.
  /// It remains false by default: a timer alone must never be treated as validation.
  final bool autoCapture;
  final Duration selfieCountdown;
  final Duration captureTimeout;
  final int imageQuality;
  final bool showProgressIndicator;

  /// Muestra la barra de 4 etapas dentro del overlay de captura (INE).
  ///
  /// Por defecto `false`: la app host decide si la muestra.
  /// Es distinta de [showProgressIndicator], que es la barra lineal del
  /// `AppBar` del flujo principal.
  final bool showCaptureProgressBar;

  /// Color de fondo del overlay fuera de la zona de captura (vista previa).
  ///
  /// Por defecto blanco 100% opaco. Solo afecta el preview: la fotografía
  /// guardada no incluye este color (salvo el recorte opcional).
  final Color overlayOutsideColor;

  /// Recorta la foto al área del overlay de captura tras tomarla (INE o
  /// selfie). Por defecto `false`.
  ///
  /// Independientemente de este flag, la foto devuelta siempre se
  /// normaliza a vertical aplicando el EXIF a los píxeles (la imagen ya
  /// no depende del tag de orientación para verse derecha).
  final bool autoCropToOverlay;

  /// Tolerancia del autorecorte: el rect recortado se expande esta
  /// fracción (del tamaño del rect) hacia cada lado — 0.10 = 10% extra
  /// por lado. En selfie se suma un extra inferior (barbilla/cuello,
  /// que el óvalo visual deja fuera). Recortado a los bordes de la foto.
  final double autoCropMarginFraction;

  /// Pausa tras lograr estabilidad en INE, mostrando
  /// "Enfocando, no mueva la cámara" antes de capturar: da tiempo al
  /// autoenfoque de asentarse con el documento quieto. En selfie no
  /// aplica (ahí manda la cuenta regresiva de la guía).
  final Duration preCaptureFocusDelay;
  final bool allowRetake;

  /// Muestra información de debug del detector sobre el overlay (solo desarrollo).
  /// Por defecto `false` para que la app host no lo vea.
  final bool debugDetector;

  /// Cantidad de frames consecutivos con `listoParaCapturar == true` antes de
  /// disparar la captura automática.
  final int stableFramesForAutoCapture;

  /// Tiempo tras el cual se muestra el aviso y se habilita el botón de captura
  /// manual si no se capturó automáticamente.
  final Duration manualCaptureTimeout;
  final String onboardingTitle;
  final String onboardingDescription;
  final String privacyNotice;
  final String frontInstructions;
  final String backInstructions;
  final String selfieInstructions;

  /// Etiqueta del botón de la pantalla de revisión.
  final String reviewButtonLabel;

  /// Texto de ayuda de la pantalla de revisión.
  final String reviewDescription;

  /// Decide si la pantalla final muestra las tres imágenes con opción de
  /// retomarlas (`true`) o solo el mensaje de éxito (`false`).
  final bool showReviewImages;

  /// Mensaje de éxito que sustituye a la lista de imágenes cuando
  /// [showReviewImages] es `false`.
  final String reviewSuccessMessage;
}
