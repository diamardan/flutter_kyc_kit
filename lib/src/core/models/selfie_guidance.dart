/// Paso de la guía visual de selfie, en orden estricto.
///
/// 1. [centrar]: rostro presente y con su centro dentro del óvalo.
/// 2. [mirarFrente]: cabeza de frente a la cámara (proxy de mirada:
///    ML Kit no mide la dirección de los ojos, solo la orientación de
///    la cabeza vía ángulos Euler).
/// 3. [noMoverse]: todo lo anterior se sostiene; corre la cuenta
///    regresiva y al llegar a cero se captura.
enum SelfieGuidanceStep { centrar, mirarFrente, noMoverse }

/// Lógica pura (sin widgets ni temporizadores) de la guía de selfie.
///
/// Recibe las señales ya calculadas del frame y decide qué paso mostrar.
/// La cuenta regresiva y la captura viven en la pantalla; este modelo
/// solo clasifica el estado instantáneo.
class SelfieGuidance {
  const SelfieGuidance._();

  /// Tolerancia en grados para considerar la cabeza "de frente".
  static const double toleranciaFrenteGrados = 15;

  /// ¿Cabeza de frente? Sin ángulos disponibles (ML Kit no los entregó)
  /// no se bloquea: se asume de frente y manda el resto de señales.
  static bool cabezaDeFrente(double? yaw, double? pitch) {
    if (yaw == null && pitch == null) return true;
    const tol = toleranciaFrenteGrados;
    if (yaw != null && yaw.abs() > tol) return false;
    if (pitch != null && pitch.abs() > tol) return false;
    return true;
  }

  /// Paso actual según las señales del frame.
  ///
  /// [rostroCentrado] = centro del rostro dentro del óvalo visual.
  /// [yaw]/[pitch] = ángulos Euler de ML Kit (Y = giro, X = inclinación).
  static SelfieGuidanceStep pasoActual({
    required bool rostroDetectado,
    required bool rostroCentrado,
    required double? yaw,
    required double? pitch,
  }) {
    if (!rostroDetectado || !rostroCentrado) {
      return SelfieGuidanceStep.centrar;
    }
    if (!cabezaDeFrente(yaw, pitch)) {
      return SelfieGuidanceStep.mirarFrente;
    }
    return SelfieGuidanceStep.noMoverse;
  }

  /// Texto principal de cada paso (en negro, sobre el fondo del overlay).
  static String mensajePara(SelfieGuidanceStep paso) {
    switch (paso) {
      case SelfieGuidanceStep.centrar:
        return 'Centra tu rostro en el marco';
      case SelfieGuidanceStep.mirarFrente:
        return 'Mira al frente';
      case SelfieGuidanceStep.noMoverse:
        return 'Permanezca quieto, por favor';
    }
  }
}
