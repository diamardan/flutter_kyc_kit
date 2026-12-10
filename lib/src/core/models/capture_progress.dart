/// Estado visual de una etapa del progreso de captura.
///
/// Es un estado **visual**; no confundir con la validación de la detección
/// (que vive en `IneDetectionResult` y `CaptureStabilityTracker`).
enum CaptureStepState {
  /// La etapa aún no empezó.
  pending,

  /// Es la etapa en la que se está trabajando ahora.
  active,

  /// La etapa terminó correctamente y se mantiene completada.
  completed,

  /// La etapa falló (solo aplica a la captura de fotografía).
  error,
}

/// Una etapa del progreso, con su nombre para mostrar.
class CaptureStep {
  const CaptureStep({required this.nombre, required this.estado});

  final String nombre;
  final CaptureStepState estado;

  @override
  bool operator ==(Object other) =>
      other is CaptureStep && other.nombre == nombre && other.estado == estado;

  @override
  int get hashCode => Object.hash(nombre, estado);
}

/// Estado inmutable del progreso lineal de captura (4 etapas).
///
/// Reglas:
/// - Una etapa `completed` **no retrocede** por resultados negativos de frames
///   posteriores (latch). Solo se reinicia con una sesión de captura nueva.
/// - El estado solo cambia cuando cambia el resultado de validación, nunca
///   «por frame».
/// - La etapa de encuadre depende de la estabilidad real
///   (`IneDetectionResult.listoParaCapturar`), no de un frame aislado.
/// - La etapa de captura solo es `completed` cuando la fotografía ya se obtuvo.
class CaptureProgress {
  const CaptureProgress({
    required this.texto,
    required this.rostro,
    required this.encuadre,
    required this.captura,
    this.nombresEtapas = nombres,
  });

  /// Progreso inicial: todo pendiente.
  static const CaptureProgress inicial = CaptureProgress(
    texto: CaptureStepState.pending,
    rostro: CaptureStepState.pending,
    encuadre: CaptureStepState.pending,
    captura: CaptureStepState.pending,
  );

  /// Progreso inicial del **reverso** de la INE.
  ///
  /// El reverso no tiene rostro: la validación es estructura de QR (3 códigos)
  /// y texto (MRZ / cabecera), así que las etapas se renombran.
  static const CaptureProgress inicialReverso = CaptureProgress(
    texto: CaptureStepState.pending,
    rostro: CaptureStepState.pending,
    encuadre: CaptureStepState.pending,
    captura: CaptureStepState.pending,
    nombresEtapas: [
      'Revisar QRs',
      'Revisar texto',
      'Revisar encuadre',
      'Capturar foto',
    ],
  );

  /// Paso 1. Revisar texto (OCR + criterios de INE).
  final CaptureStepState texto;

  /// Paso 2. Revisar rostro (rostro impreso en la credencial).
  final CaptureStepState rostro;

  /// Paso 3. Revisar encuadre (documento dentro del overlay, con estabilidad).
  final CaptureStepState encuadre;

  /// Paso 4. Capturar fotografía.
  final CaptureStepState captura;

  /// Nombres de las etapas, en orden.
  static const List<String> nombres = [
    'Revisar texto',
    'Revisar rostro',
    'Revisar encuadre',
    'Capturar foto',
  ];

  /// Nombres concretos de las etapas de **esta** instancia.
  ///
  /// Permite que el reverso muestre etapas distintas (QR / texto) sin cambiar
  /// el modelo ni el widget. Se propaga en [CaptureProgress.derivar].
  final List<String> nombresEtapas;

  /// Etapas en orden, para que el widget visual solo recorra la lista.
  List<CaptureStep> get pasos => [
        CaptureStep(nombre: nombresEtapas[0], estado: texto),
        CaptureStep(nombre: nombresEtapas[1], estado: rostro),
        CaptureStep(nombre: nombresEtapas[2], estado: encuadre),
        CaptureStep(nombre: nombresEtapas[3], estado: captura),
      ];

  /// Nombre de la primera etapa que no está completada.
  /// `null` si las cuatro están completadas.
  String? get nombreEtapaActual {
    if (texto != CaptureStepState.completed) return nombresEtapas[0];
    if (rostro != CaptureStepState.completed) return nombresEtapas[1];
    if (encuadre != CaptureStepState.completed) return nombresEtapas[2];
    if (captura != CaptureStepState.completed) return nombresEtapas[3];
    return null;
  }

  /// Índice (0-3) de la primera etapa que no está completada.
  /// `null` si las cuatro están completadas.
  int? get indiceEtapaActual {
    if (texto != CaptureStepState.completed) return 0;
    if (rostro != CaptureStepState.completed) return 1;
    if (encuadre != CaptureStepState.completed) return 2;
    if (captura != CaptureStepState.completed) return 3;
    return null;
  }

  bool get todasCompletadas =>
      texto == CaptureStepState.completed &&
      rostro == CaptureStepState.completed &&
      encuadre == CaptureStepState.completed &&
      captura == CaptureStepState.completed;

  /// Deriva el siguiente estado a partir del anterior y de la validación.
  ///
  /// Es una función **pura**: no depende de frames ni de temporizadores.
  /// [anterior] aporta el latch de las etapas ya completadas.
  ///
  /// - [textoAcumulado] / [rostroAcumulado]: banderas acumulativas del
  ///   detector (una detección aislada no las activa).
  /// - [encuadreEstable]: estabilidad real del tracker
  ///   (`IneDetectionResult.listoParaCapturar`).
  /// - [capturaEnCurso]: hay una `takePicture()` en vuelo.
  /// - [capturaCompletada]: la fotografía ya se obtuvo correctamente.
  /// - [capturaError]: el último intento de captura falló.
  static CaptureProgress derivar({
    required CaptureProgress anterior,
    required bool textoAcumulado,
    required bool rostroAcumulado,
    required bool encuadreEstable,
    required bool capturaEnCurso,
    required bool capturaCompletada,
    required bool capturaError,
  }) {
    // Latch: una etapa completada permanece completada en la sesión.
    final textoOk =
        anterior.texto == CaptureStepState.completed || textoAcumulado;
    final rostroOk =
        anterior.rostro == CaptureStepState.completed || rostroAcumulado;
    final encuadreOk =
        anterior.encuadre == CaptureStepState.completed || encuadreEstable;

    final captura = capturaCompletada
        ? CaptureStepState.completed
        : capturaEnCurso
            ? CaptureStepState.active
            : capturaError
                ? CaptureStepState.error
                : (textoOk && rostroOk && encuadreOk)
                    ? CaptureStepState.active
                    : CaptureStepState.pending;

    return CaptureProgress(
      texto: textoOk ? CaptureStepState.completed : CaptureStepState.active,
      rostro: rostroOk
          ? CaptureStepState.completed
          : textoOk
              ? CaptureStepState.active
              : CaptureStepState.pending,
      encuadre: encuadreOk
          ? CaptureStepState.completed
          : (textoOk && rostroOk)
              ? CaptureStepState.active
              : CaptureStepState.pending,
      captura: captura,
      // Los nombres son un dato de la sesión (anverso vs reverso): se
      // conservan del estado anterior para que no se «reconfiguren» por frame.
      nombresEtapas: anterior.nombresEtapas,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CaptureProgress &&
      other.texto == texto &&
      other.rostro == rostro &&
      other.encuadre == encuadre &&
      other.captura == captura;

  @override
  int get hashCode => Object.hash(texto, rostro, encuadre, captura);

  @override
  String toString() =>
      'CaptureProgress(texto: $texto, rostro: $rostro, encuadre: $encuadre, captura: $captura)';
}
