import '../models/verification_enums.dart';

class IdentityVerificationConfig {
  const IdentityVerificationConfig({
    this.documentType = IdentityDocumentType.mexicanIne,
    this.autoCapture = false,
    this.selfieCountdown = const Duration(seconds: 3),
    this.captureTimeout = const Duration(seconds: 45),
    this.imageQuality = 95,
    this.showProgressIndicator = true,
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
    this.backInstructions =
        'Gira tu INE y coloca el reverso dentro del marco.',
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
