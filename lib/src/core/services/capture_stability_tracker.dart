/// Rastreador de estabilidad temporal para captura automática.
///
/// Independiente de ML Kit y CameraImage. Permite inyectar un reloj
/// controlado para pruebas determinísticas.
///
/// La estabilidad se considera alcanzada cuando:
/// 1. Existe una ventana de estabilidad iniciada (_estabilidadInicio != null).
/// 2. Han transcurrido al menos [estabilidadVentanaMs] desde el inicio.
/// 3. La última observación positiva no es obsoleta
///    (antigüedad <= [antiguedadMaximaMs]).
///
/// Los frames con isReady=false o resultados obsoletos reinician la ventana
/// pero NO inician una nueva; solo un frame positivo y reciente la inicia.
class CaptureStabilityTracker {
  CaptureStabilityTracker({
    required this.estabilidadVentanaMs,
    required this.antiguedadMaximaMs,
    required this.intervaloMaximoEntreObservacionesMs,
    DateTime Function()? reloj,
  }) : _reloj = reloj ?? (() => DateTime.now());

  /// Ventana de tiempo (ms) que debe mantenerse `isReady == true` continua
  /// para considerar la detección estable.
  final int estabilidadVentanaMs;

  /// Antigüedad máxima (ms) que se tolera para considerar un resultado como
  /// actual. Tras este tiempo, el resultado se considera obsoleto.
  final int antiguedadMaximaMs;

  /// Intervalo máximo (ms) entre observaciones positivas antes de reiniciar.
  final int intervaloMaximoEntreObservacionesMs;

  DateTime Function() _reloj;

  /// Timestamp del último frame procesado (cualquier resultado).
  DateTime? _ultimoTimestampProcesado;

  /// Timestamp de la última observación positiva.
  DateTime? _ultimaObservacionPositiva;

  /// Timestamp del inicio de la ventana de estabilidad actual.
  DateTime? _estabilidadInicio;

  bool? _ultimoIsReady;
  String? _ultimoMotivoReinicio;

  // Contadores acumulados por causa de reinicio (solo diagnóstico).
  // No participan en ninguna decisión y NO se limpian en [reiniciar] para
  // que sigan siendo útiles durante toda la sesión de diagnóstico.
  int _reiniciosNoListo = 0;
  int _reiniciosObsoleto = 0;
  int _reiniciosIntervalo = 0;

  /// Reloj actual. En producción devuelve [DateTime.now]; en pruebas puede
  /// ser inyectado para avanzar el tiempo sin necesidad de nuevos frames.
  DateTime get _ahora => _reloj();

  /// Indica si la estabilidad ha sido alcanzada y se mantiene.
  ///
  /// Requiere:
  /// - Una ventana de estabilidad iniciada.
  /// - Tiempo transcurrido >= [estabilidadVentanaMs].
  /// - La última observación positiva no obsoleta.
  bool get isStable {
    if (_estabilidadInicio == null) return false;
    if (_ultimaObservacionPositiva == null) return false;
    final transcurrido = _ahora.difference(_estabilidadInicio!).inMilliseconds;
    final esObsoleto =
        _ahora.difference(_ultimaObservacionPositiva!).inMilliseconds > antiguedadMaximaMs;
    return transcurrido >= estabilidadVentanaMs && !esObsoleto;
  }

  /// Indica si hay un resultado positivo reciente válido (no obsoleto).
  ///
  /// Se refiere a [_ultimaObservacionPositiva], no al último frame procesado.
  bool get tieneResultadoReciente {
    if (_ultimaObservacionPositiva == null) return false;
    final antiguedad = _ahora.difference(_ultimaObservacionPositiva!).inMilliseconds;
    return antiguedad <= antiguedadMaximaMs;
  }

  /// Tiempo transcurrido (ms) desde el inicio de la ventana de estabilidad actual.
  int get tiempoAcumuladoEstabilidadMs {
    if (_estabilidadInicio == null) return 0;
    return _ahora.difference(_estabilidadInicio!).inMilliseconds;
  }

  /// Tiempo total (ms) requerido para alcanzar la estabilidad.
  int get tiempoRequeridoEstabilidadMs => estabilidadVentanaMs;

  /// Tiempo restante (ms) para alcanzar la estabilidad.
  int get tiempoRestanteEstabilidadMs {
    if (_estabilidadInicio == null) return estabilidadVentanaMs;
    final transcurrido = _ahora.difference(_estabilidadInicio!).inMilliseconds;
    return (estabilidadVentanaMs - transcurrido).clamp(0, estabilidadVentanaMs);
  }

  /// Indica si el último resultado positivo es obsoleto.
  bool get ultimoResultadoRecienteObsoleto {
    if (_ultimaObservacionPositiva == null) return true;
    final antiguedad = _ahora.difference(_ultimaObservacionPositiva!).inMilliseconds;
    return antiguedad > antiguedadMaximaMs;
  }

  /// Último valor de [isReady] recibido (para diagnóstico).
  bool? get ultimoIsReady => _ultimoIsReady;

  /// Motivo del último reinicio de ventana de estabilidad (para diagnóstico).
  String? get motivoUltimoReinicio => _ultimoMotivoReinicio;

  /// Contador acumulado de reinicios por frame con `isReady == false`
  /// (diagnóstico, solo lectura).
  int get reiniciosPorNoListo => _reiniciosNoListo;

  /// Contador acumulado de reinicios por observación positiva obsoleta
  /// (diagnóstico, solo lectura).
  int get reiniciosPorObsoleto => _reiniciosObsoleto;

  /// Contador acumulado de reinicios por intervalo entre observaciones
  /// excedido (diagnóstico, solo lectura).
  int get reiniciosPorIntervalo => _reiniciosIntervalo;

  /// Total de reinicios acumulados (diagnóstico, solo lectura).
  int get totalReinicios =>
      _reiniciosNoListo + _reiniciosObsoleto + _reiniciosIntervalo;

  /// Milisegundos transcurridos desde la última observación positiva.
  /// `null` si aún no ha habido ninguna (diagnóstico, solo lectura).
  int? get msDesdeUltimaObservacionPositiva =>
      _ultimaObservacionPositiva == null
          ? null
          : _ahora.difference(_ultimaObservacionPositiva!).inMilliseconds;

  /// Timestamp del último frame procesado (para diagnóstico).
  DateTime? get ultimoTimestampProcesado => _ultimoTimestampProcesado;

  /// Actualiza el estado con una nueva observación.
  ///
  /// [isReady] indica si el frame actual cumple los criterios de captura.
  /// [timestamp] es opcional; si se omite, se usa [_reloj].
  ///
  /// Retorna true si después de esta actualización la estabilidad se ha
  /// alcanzado.
  bool update({
    required bool isReady,
    DateTime? timestamp,
  }) {
    final ahora = timestamp ?? _ahora;

    // 1. Rechazar timestamps iguales o anteriores antes de modificar cualquier estado.
    if (_ultimoTimestampProcesado != null && !ahora.isAfter(_ultimoTimestampProcesado!)) {
      return false;
    }

    // 2. Actualizar el último frame procesado y el valor de isReady.
    _ultimoTimestampProcesado = ahora;
    _ultimoIsReady = isReady;

    // Nota: el timestamp del frame se usa únicamente para la lógica interna
    // (validación de orden, intervalos y continuidad de estabilidad). No se
    // usa para fijar el reloj de los getters: ese rol lo cumple [_reloj],
    // que en producción es DateTime.now() y avanza aunque no lleguen frames.

    // 3. Frame no listo: reiniciar ventana y limpiar observación positiva.
    if (!isReady) {
      _estabilidadInicio = null;
      _ultimaObservacionPositiva = null;
      _ultimoMotivoReinicio = 'resultado_no_listo';
      _reiniciosNoListo++;
      return false;
    }

    // 4. Resultado previo obsoleto: reiniciar ventana y limpiar observación.
    //    No se inicia una nueva ventana aquí; la próxima observación positiva
    //    la iniciará.
    if (_ultimaObservacionPositiva != null &&
        ahora.difference(_ultimaObservacionPositiva!).inMilliseconds > antiguedadMaximaMs) {
      _estabilidadInicio = null;
      _ultimaObservacionPositiva = null;
      _ultimoMotivoReinicio = 'resultado_obsoleto';
      _reiniciosObsoleto++;
      return false;
    }

    // 5. Frame positivo y reciente.
    if (_estabilidadInicio == null) {
      _estabilidadInicio = ahora;
    } else {
      // Verificar intervalo máximo entre observaciones positivas.
      if (_ultimaObservacionPositiva != null) {
        final intervalo = ahora.difference(_ultimaObservacionPositiva!).inMilliseconds;
        if (intervalo > intervaloMaximoEntreObservacionesMs) {
          _estabilidadInicio = ahora;
          _ultimoMotivoReinicio = 'intervalo_entre_observaciones_excedido';
          _reiniciosIntervalo++;
        }
      }
    }

    _ultimaObservacionPositiva = ahora;
    return isStable;
  }

  /// Registra que se omitió un frame (por throttle u otra razón).
  ///
  /// No afecta la estabilidad.
  void registrarFrameOmitido() {}

  /// Invalida el resultado reciente y la continuidad de estabilidad.
  void invalidarResultadoReciente() {
    _ultimaObservacionPositiva = null;
    _estabilidadInicio = null;
    _ultimoMotivoReinicio = null;
  }

  /// Reinicia completamente el rastreador y los diagnósticos.
  void reiniciar() {
    _ultimoTimestampProcesado = null;
    _ultimaObservacionPositiva = null;
    _estabilidadInicio = null;
    _ultimoIsReady = null;
    _ultimoMotivoReinicio = null;
  }

  /// Establece un reloj personalizado (para pruebas determinísticas).
  void setReloj(DateTime Function() reloj) {
    _reloj = reloj;
  }

  /// Establece el tiempo actual como un valor fijo (para pruebas determinísticas).
  ///
  /// Sobrescribe el reloj con una función que devuelve siempre [tiempo].
  void setTiempoActual(DateTime tiempo) {
    _reloj = () => tiempo;
  }
}
