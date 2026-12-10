import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../core/models/verification_enums.dart';
import '../../core/services/camera_coordinate_mapper.dart';
import '../../core/services/capture_stability_tracker.dart';

/// Resultado de la detección de documento INE sobre un frame de cámara.
///
/// Todos los campos booleanos reflejan el estado del último frame procesado
/// **válido y reciente**. [documentoRect] es una **estimación aproximada**
/// construida a partir de los bloques de texto reconocidos y el rostro
/// detectado por ML Kit. No es un contorno físico detectado mediante análisis
/// de bordes o contornos.
class IneDetectionResult {
  const IneDetectionResult({
    required this.indicadoresPresentes,
    required this.textoINEDetectado,
    required this.rostroDetectado,
    required this.documentoDentroDelOverlay,
    required this.listoParaCapturar,
    required this.mensaje,
    required this.tipoCaptura,
    required this.timestamp,
    this.textoBloques = const [],
    this.rostroRect = null,
    this.sensorOrientation = 0,
    this.mlKitRotation = InputImageRotation.rotation0deg,
    this.textoReconocido = '',
    this.documentoRect = null,
    this.frameFormat,
    this.frameWidth = 0,
    this.frameHeight = 0,
    this.procesamientoMs = 0,
    this.analisisFps = 0,
    this.yuvConversionMs = 0,
    this.inputImageCreationMs = 0,
    this.ocrMs = 0,
    this.faceDetectionMs = 0,
    this.documentoRectMs = 0,
    this.coordenadasMs = 0,
    this.contencionMs = 0,
    this.stabilityTrackerMs = 0,
    this.framesRecibidos = 0,
    this.framesDescartadosThrottle = 0,
    this.framesDescartadosProcesamiento = 0,
    this.procesamientosIniciados = 0,
    this.procesamientosFinalizados = 0,
    this.textoAcumulado = false,
    this.rostroAcumulado = false,
    this.alineacionSuperiorIzquierda = null,
    this.alineacionSuperiorDerecha = null,
    this.alineacionInferiorIzquierda = null,
    this.alineacionInferiorDerecha = null,
    this.qrDetectados = 0,
    this.qrRects = const [],
    this.qrGrandes = 0,
    this.qrAcumulado = false,
    this.qrMs = 0,
    this.rostroYaw,
    this.rostroPitch,
  });

  /// ¿Hay indicios de documento en el frame (texto reconocido OU rostro)?
  /// Esto NO implica que se haya detectado un contorno físico de credencial.
  final bool indicadoresPresentes;

  /// ¿Se leyó texto característico de INE?
  final bool textoINEDetectado;

  /// ¿Hay un rostro detectado?
  final bool rostroDetectado;

  /// ¿El rectángulo estimado del documento está dentro del marco del overlay?
  final bool documentoDentroDelOverlay;

  /// ¿Listo para capturar automáticamente?
  final bool listoParaCapturar;

  /// Texto de estado para mostrar al usuario.
  final String mensaje;

  /// Tipo de captura para la cual se evaluó: INE o selfie.
  final CaptureKind tipoCaptura;

  /// Momento en que se procesó este frame (para detectar resultados obsoletos).
  final DateTime timestamp;

  /// Bloques de texto detectados con sus rectángulos (para debug visual).
  final List<TextBlock> textoBloques;

  /// Rectángulo del rostro detectado (para debug visual).
  final Face? rostroRect;

  /// Orientación del sensor de la cámara (grados).
  final int sensorOrientation;

  /// Rotación aplicada a ML Kit.
  final InputImageRotation mlKitRotation;

  /// Texto completo reconocido por ML Kit (para debug).
  final String textoReconocido;

  /// Rectángulo estimado de la credencial, en coordenadas de la imagen
  /// corregida por ML Kit (retrato). **Es una estimación por OCR + rostro,
  /// no un contorno físico detectado.**
  final Rect? documentoRect;

  /// Formato del frame recibido de la cámara (para debug).
  final String? frameFormat;

  /// Ancho del frame (para debug).
  final int frameWidth;

  /// Alto del frame (para debug).
  final int frameHeight;

  /// Tiempo de procesamiento del frame en milisegundos (para debug).
  final int procesamientoMs;

  /// Tiempo de conversión YUV420 → NV21 en milisegundos (para debug).
  final int yuvConversionMs;

  /// Tiempo de creación de InputImage en milisegundos (para debug).
  final int inputImageCreationMs;

  /// Tiempo de OCR (texto) en milisegundos (para debug).
  final int ocrMs;

  /// Tiempo de detección facial en milisegundos (para debug).
  final int faceDetectionMs;

  /// Tiempo de construcción de documentoRect en milisegundos (para debug).
  final int documentoRectMs;

  /// Tiempo de transformación de coordenadas en milisegundos (para debug).
  final int coordenadasMs;

  /// Tiempo de evaluación de contención en milisegundos (para debug).
  final int contencionMs;

  /// Tiempo de actualización del stabilityTracker en milisegundos (para debug).
  final int stabilityTrackerMs;

  /// Frecuencia real de análisis en FPS (para debug).
  final double analisisFps;

  /// Número total de frames recibidos por la cámara (contador acumulativo).
  final int framesRecibidos;

  /// Número total de frames descartados por throttle (contador acumulativo).
  final int framesDescartadosThrottle;

  /// Número total de frames descartados por procesamiento concurrente
  /// (contador acumulativo).
  final int framesDescartadosProcesamiento;

  /// Número total de procesamientos iniciados (contador acumulativo).
  final int procesamientosIniciados;

  /// Número total de procesamientos finalizados (contador acumulativo).
  final int procesamientosFinalizados;

  /// ¿Se detectó texto INE en algún momento reciente (acumulado)?
  /// Una vez en true, se mantiene hasta que cambie el tipo de captura o
  /// expire por tiempo. No se resetea por frames negativos aislados.
  final bool textoAcumulado;

  /// ¿Se detectó rostro en algún momento reciente (acumulado)?
  final bool rostroAcumulado;

  /// Alineación de la esquina superior izquierda del documento vs overlay.
  /// null = sin documento estimado, true = dentro (con tolerancia), false = fuera.
  final bool? alineacionSuperiorIzquierda;

  /// Alineación de la esquina superior derecha del documento vs overlay.
  final bool? alineacionSuperiorDerecha;

  /// Alineación de la esquina inferior izquierda del documento vs overlay.
  final bool? alineacionInferiorIzquierda;

  /// Alineación de la esquina inferior derecha del documento vs overlay.
  final bool? alineacionInferiorDerecha;

  /// Código QR detectados en el frame (reverso de la INE).
  final int qrDetectados;

  /// Rectángulos (espacio ML Kit corregido) de cada QR detectado.
  /// Permite ver en debug cuál QR se leyó y de qué tamaño es.
  final List<Rect> qrRects;

  /// Cuántos de esos QR son «grandes» (≥18% del ancho del documento estimado).
  /// La INE trae 2 grandes + 1 pequeño.
  final int qrGrandes;

  /// Bandera acumulativa de estructura de QR válida (3 QR, 2 grandes),
  /// con la misma tolerancia temporal que texto/rostro.
  final bool qrAcumulado;

  /// Tiempo de la detección de códigos (ms, solo reverso).
  final int qrMs;

  /// Giro de cabeza horizontal en grados (`headEulerAngleY` de ML Kit).
  /// `null` si ML Kit no entregó el ángulo o no hay rostro.
  final double? rostroYaw;

  /// Inclinación de cabeza vertical en grados (`headEulerAngleX`).
  /// `null` si ML Kit no entregó el ángulo o no hay rostro.
  final double? rostroPitch;
}

/// Tipo de captura para diferenciar criterios de validación.
enum TipoCaptura { ine, selfie }

/// Servicio de detección de documento INE sobre frames de cámara.
///
/// Procesa frames de forma secuencial (un análisis a la vez) con throttle
/// configurable (5-10 FPS). Separa estrictamente el último resultado para
/// visualización del estado utilizado para autorizar la captura.
class IneDetector {
  IneDetector({
    this.throttleIntervalMs = 150, // ~6-7 FPS por defecto
    this.estabilidadVentanaMs = 1000, // 1 segundo de estabilidad
    // Resultado obsoleto tras 1200 ms.
    // Evidencia en dispositivo (SM-A536E): el pipeline OCR+rostro tarda
    // 478-757 ms por frame (1.3-2.1 FPS), de modo que con 500 ms cada
    // observación positiva llegaba ya obsoleta y la regla 4 del tracker
    // reiniciaba la ventana en cero (motivo: resultado_obsoleto).
    // 1200 ms cubre el peor frame medido con margen, y sigue por debajo
    // de intervaloMaximoEntreObservacionesMs (1500).
    this.antiguedadMaximaResultadoMs = 1200,
  }) {
    _textRecognizer = TextRecognizer();
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true,
        minFaceSize: 0.10,
      ),
    );
    // Escáner de QR: solo se usa en el reverso (CaptureKind.back).
    _barcodeScanner = BarcodeScanner(formats: const [BarcodeFormat.qrCode]);
    _stabilityTracker = CaptureStabilityTracker(
      estabilidadVentanaMs: estabilidadVentanaMs,
      antiguedadMaximaMs: antiguedadMaximaResultadoMs,
      intervaloMaximoEntreObservacionesMs:
          1500, // 1500ms máximo entre observaciones
    );
  }

  late final TextRecognizer _textRecognizer;
  late final FaceDetector _faceDetector;
  late final BarcodeScanner _barcodeScanner;

  /// Intervalo mínimo entre análisis (ms). Controla la frecuencia de análisis.
  final int throttleIntervalMs;

  /// Ventana de tiempo (ms) que debe mantenerse `listoParaCapturar` continuo
  /// para considerar la detección estable.
  final int estabilidadVentanaMs;

  /// Antigüedad máxima (ms) que se tolera para considerar un resultado como
  /// actual. Tras este tiempo, el resultado se considera obsoleto y no se usa
  /// para autorizar captura.
  final int antiguedadMaximaResultadoMs;

  /// Último timestamp de procesamiento para throttlear frames.
  DateTime? _lastProcessTime;

  /// Flags acumulativos que NO se resetean por frames negativos aislados.
  bool _textoAcumulado = false;
  bool _rostroAcumulado = false;
  DateTime? _ultimoTextoDetectado;
  DateTime? _ultimoRostroDetectado;

  /// Flag acumulativo de estructura de QR del reverso (3 QR: 2 grandes + 1
  /// pequeño). Misma tolerancia temporal que texto/rostro.
  bool _qrAcumulado = false;
  DateTime? _ultimoQrDetectado;

  /// Diagnóstico (solo lectura): último valor instantáneo de
  /// `listoParaCapturarInstantaneo` evaluado. No participa en decisiones.
  bool _ultimoListoInstantaneo = false;

  /// Timeout para resetear los flags acumulativos (ms). Si no se detecta
  /// texto/rostro durante este tiempo, el flag acumulado se resetea.
  /// Se mantiene un margen de retención para evitar que un solo frame negativo
  /// borre el checklist del usuario (se mantiene ~3 segundos de tolerancia).
  static const int _acumuladoTimeoutMs = 3000;

  /// Tolerancia al margen del overlay (fracción del tamaño del overlay).
  /// 0.08 = 8% del ancho/alto del overlay se permite como margen.
  static const double _toleranciaOverlay = 0.08;

  /// Fracción del ancho del documento por debajo de la cual un QR se
  /// considera «pequeño». La INE real: QRs grandes ≈30% del ancho,
  /// QR pequeño ≈15%. Solo informativo (debug): los QR grandes traen
  /// contenido binario muy denso que ML Kit no decodifica a 720p.
  static const double _qrGrandeRatio = 0.18;

  /// Orientación del sensor de la cámara (grados: 0, 90, 180, 270).
  int _sensorOrientation = 0;

  /// Configura la orientación del sensor para aplicar rotación correcta a ML Kit.
  void setSensorOrientation(int orientation) {
    _sensorOrientation = orientation;
  }

  /// Estado de procesamiento secuencial.
  bool _isProcessing = false;

  /// Contadores acumulativos de frames y procesamientos.
  int _framesRecibidos = 0;
  int _framesDescartadosThrottle = 0;
  int _framesDescartadosProcesamiento = 0;
  int _procesamientosIniciados = 0;
  int _procesamientosFinalizados = 0;

  /// Último resultado procesado (se usa SOLO para visualización durante
  /// throttling o frames omitidos. NO se usa para autorizar captura).
  IneDetectionResult? _ultimoResultadoVisual;

  /// Resultado más reciente válido y reciente (dentro de antiguedadMaxima).
  /// Este es el que se usa para autorización de captura.
  IneDetectionResult? _resultadoReciente;

  /// Rastreador de estabilidad temporal (independiente de ML Kit).
  late final CaptureStabilityTracker _stabilityTracker;

  /// Configura el tipo de captura activo (INE o selfie).
  void setTipoCaptura(TipoCaptura tipo) {
    _textoAcumulado = false;
    _rostroAcumulado = false;
    _ultimoTextoDetectado = null;
    _ultimoRostroDetectado = null;
    _qrAcumulado = false;
    _ultimoQrDetectado = null;
    _stabilityTracker.invalidarResultadoReciente();
  }

  /// Ejecuta la detección sobre un frame de cámara.
  ///
  /// Procesamiento secuencial: si ya hay un análisis en vuelo, se descarta
  /// este frame. Durante throttle, se devuelve el último resultado para
  /// visualización, pero no se actualiza la estabilidad.
  Future<IneDetectionResult> detect({
    required CameraImage image,
    required CaptureKind tipoCaptura,
    required Rect overlayRectPreview, // overlay en coordenadas de pantalla
    required CameraCoordinateMapper coordenadas, // mapeador frame→preview
    required Size previewSize, // tamaño real del widget de preview en pantalla
  }) async {
    final ahora = DateTime.now();

    // Contador de frames recibidos.
    _framesRecibidos++;

    // Throttle: respetar intervalo mínimo entre análisis.
    if (_lastProcessTime != null &&
        ahora.difference(_lastProcessTime!).inMilliseconds <
            throttleIntervalMs) {
      // Devolver último resultado para visualización sin reprocesar ni tocar estabilidad.
      _framesDescartadosThrottle++;
      return _ultimoResultadoVisual ??
          _resultadoVacio(
            tipoCaptura: _mapearTipoCaptura(tipoCaptura),
            mensaje: 'Throttle activo',
            timestamp: ahora,
            frameFormat: image.format.group.toString(),
            frameWidth: image.width,
            frameHeight: image.height,
          );
    }
    _lastProcessTime = ahora;

    // Procesamiento secuencial: si ya estamos procesando, descartar este frame.
    if (_isProcessing) {
      _framesDescartadosProcesamiento++;
      return _ultimoResultadoVisual ??
          _resultadoVacio(
            tipoCaptura: _mapearTipoCaptura(tipoCaptura),
            mensaje: 'Procesando frame anterior',
            timestamp: ahora,
            frameFormat: image.format.group.toString(),
            frameWidth: image.width,
            frameHeight: image.height,
          );
    }
    _isProcessing = true;
    _procesamientosIniciados++;

    try {
      // Medición individual: conversión YUV420 → NV21.
      final stopwatchYuv = Stopwatch()..start();
      final inputImage = _cameraImageToInputImage(image);
      final yuvConversionMs = stopwatchYuv.elapsedMilliseconds;

      if (inputImage == null) {
        final resultado = _resultadoVacio(
          tipoCaptura: _mapearTipoCaptura(tipoCaptura),
          mensaje: 'No se pudo procesar el frame de cámara.',
          timestamp: ahora,
          frameFormat: image.format.group.toString(),
          frameWidth: image.width,
          frameHeight: image.height,
        );
        _ultimoResultadoVisual = resultado;
        _resultadoReciente = null; // invalido
        return resultado;
      }

      // Medición individual: creación de InputImage.
      final stopwatchInputImage = Stopwatch()..start();
      final inputImageCreationMs = stopwatchInputImage.elapsedMilliseconds;

      // Ejecutar texto y rostro en paralelo.
      // El reverso NO tiene rostro: se omite el detector (ahorra tiempo de
      // frame) y en su lugar se buscan los códigos QR de la credencial.
      final esReverso = tipoCaptura == CaptureKind.back;
      final stopwatchOcr = Stopwatch()..start();
      final stopwatchFace = Stopwatch()..start();
      final futures = await Future.wait([
        _textRecognizer.processImage(inputImage),
        if (esReverso)
          Future.value(const <Face>[])
        else
          _faceDetector.processImage(inputImage),
      ]);
      final ocrMs = stopwatchOcr.elapsedMilliseconds;
      final faceDetectionMs = stopwatchFace.elapsedMilliseconds;

      final recognizedText = futures[0] as RecognizedText;
      final faces = futures[1] as List<Face>;

      // Detección de QR (solo se ejecuta en el reverso).
      List<Barcode> qrCodes = const [];
      int qrMs = 0;
      if (esReverso) {
        final stopwatchQr = Stopwatch()..start();
        qrCodes = await _barcodeScanner.processImage(inputImage);
        qrMs = stopwatchQr.elapsedMilliseconds;
      }

      // Medición individual: construcción de documentoRect.
      final stopwatchDocumentoRect = Stopwatch()..start();
      final rostroRect = faces.isNotEmpty ? faces.first : null;
      final documentoRect = _calcularDocumentoRectEstimado(
        textoBloques: recognizedText.blocks,
        rostroRect: rostroRect,
        frameSize: Size(image.width.toDouble(), image.height.toDouble()),
        mlKitRotation: _sensorOrientationToInputImageRotation(
          _sensorOrientation,
        ),
      );
      final documentoRectMs = stopwatchDocumentoRect.elapsedMilliseconds;

      // Medición individual: transformación de coordenadas.
      final stopwatchCoordenadas = Stopwatch()..start();
      final documentoEnPreview =
          documentoRect != null
              ? coordenadas.mapFrameRectToPreview(documentoRect, previewSize)
              : null;
      final coordenadasMs = stopwatchCoordenadas.elapsedMilliseconds;

      // Medición individual: evaluación de contención.
      final stopwatchContencion = Stopwatch()..start();
      final documentoDentroDelOverlay =
          documentoEnPreview != null
              ? _documentoDentroDelOverlayCompleto(
                documentoEnPreview,
                overlayRectPreview,
              )
              : false;
      final contencionMs = stopwatchContencion.elapsedMilliseconds;

      // Evaluar alineación por esquina del documento vs overlay.
      bool? alineacionSI, alineacionSD, alineacionII, alineacionID;
      if (documentoEnPreview != null) {
        final overlayConMargen = _overlayConMargen(overlayRectPreview);
        alineacionSI = _puntoDentroDeRect(
          Offset(documentoEnPreview.left, documentoEnPreview.top),
          overlayConMargen,
        );
        alineacionSD = _puntoDentroDeRect(
          Offset(documentoEnPreview.right, documentoEnPreview.top),
          overlayConMargen,
        );
        alineacionII = _puntoDentroDeRect(
          Offset(documentoEnPreview.left, documentoEnPreview.bottom),
          overlayConMargen,
        );
        alineacionID = _puntoDentroDeRect(
          Offset(documentoEnPreview.right, documentoEnPreview.bottom),
          overlayConMargen,
        );
      }

      // Medición individual: actualización del stabilityTracker.
      final stopwatchStabilityTracker = Stopwatch()..start();

      // Indicadores presentes: texto reconocido O rostro detectado (anverso),
      // o QR / MRZ (reverso). Esto NO es detección de bordes físicos.
      // Regla A del reverso: ≥1 QR (ML Kit solo decodifica el pequeño a
      // 720p; los grandes traen contenido binario denso) + MRZ + overlay.
      final textoINEDetectado =
          esReverso
              ? _containsMrzText(recognizedText.text)
              : _containsIneText(recognizedText.text);
      final rostroDetectado = faces.isNotEmpty;

      final qrRects =
          qrCodes
              .map((b) => b.boundingBox)
              .where((r) => r.width > 0 && r.height > 0)
              .toList();
      final anchoDocumento = documentoRect?.width ?? 0;
      final qrGrandes =
          anchoDocumento > 0
              ? qrRects
                  .where((r) => r.width >= anchoDocumento * _qrGrandeRatio)
                  .length
              : 0;
      // Regla A: basta 1 QR visible (el pequeño siempre se lee).
      final qrEstructuraValida = esReverso && qrRects.isNotEmpty;

      final indicadoresPresentes =
          esReverso
              ? (qrRects.isNotEmpty || textoINEDetectado || rostroDetectado)
              : (textoINEDetectado || rostroDetectado);

      // Actualizar flags acumulativos: una vez detectado, se mantiene
      // hasta que expire por timeout (no se resetea por frames negativos).
      if (textoINEDetectado) {
        _textoAcumulado = true;
        _ultimoTextoDetectado = ahora;
      } else if (_ultimoTextoDetectado != null &&
          ahora.difference(_ultimoTextoDetectado!).inMilliseconds >
              _acumuladoTimeoutMs) {
        _textoAcumulado = false;
      }

      if (rostroDetectado) {
        _rostroAcumulado = true;
        _ultimoRostroDetectado = ahora;
      } else if (_ultimoRostroDetectado != null &&
          ahora.difference(_ultimoRostroDetectado!).inMilliseconds >
              _acumuladoTimeoutMs) {
        _rostroAcumulado = false;
      }

      // Misma regla acumulativa para la estructura de QR del reverso.
      if (qrEstructuraValida) {
        _qrAcumulado = true;
        _ultimoQrDetectado = ahora;
      } else if (_ultimoQrDetectado != null &&
          ahora.difference(_ultimoQrDetectado!).inMilliseconds >
              _acumuladoTimeoutMs) {
        _qrAcumulado = false;
      }

      // Evaluar criterios según tipo de captura.
      // Para INE se requiere EXPLÍCITAMENTE texto INE (no solo rostro).
      final listoParaCapturarInstantaneo = _evaluarListoParaCapturarInstantaneo(
        tipoCaptura: tipoCaptura,
        indicadoresPresentes: indicadoresPresentes,
        documentoDentroDelOverlay: documentoDentroDelOverlay,
        textoINEDetectado: _textoAcumulado,
        rostroDetectado: _rostroAcumulado,
        qrEstructuraAcumulado: _qrAcumulado,
      );
      // Espejo de diagnóstico (no altera ninguna decisión).
      _ultimoListoInstantaneo = listoParaCapturarInstantaneo;

      // Actualizar estabilidad temporal SOLO con resultados recientes y actuales.
      // La lógica de estabilidad vive en CaptureStabilityTracker, independiente
      // de ML Kit y CameraImage.
      final listoEstable = _stabilityTracker.update(
        isReady: listoParaCapturarInstantaneo,
        timestamp: ahora,
      );
      final stabilityTrackerMs = stopwatchStabilityTracker.elapsedMilliseconds;

      final mensaje = _buildMessage(
        indicadoresPresentes: indicadoresPresentes,
        documentoDentroDelOverlay: documentoDentroDelOverlay,
        textoINEDetectado: textoINEDetectado,
        rostroDetectado: rostroDetectado,
        qrEstructuraValido: qrEstructuraValida,
        listoEstable: listoEstable,
        tipoCaptura: tipoCaptura,
      );

      // Calcular tiempo total de procesamiento.
      final procesamientoTotalMs = stopwatchYuv.elapsedMilliseconds;

      // Calcular FPS aproximado basado en el tiempo total de procesamiento.
      final fps = procesamientoTotalMs > 0 ? 1000 / procesamientoTotalMs : 0.0;

      final resultado = IneDetectionResult(
        indicadoresPresentes: indicadoresPresentes,
        textoINEDetectado: textoINEDetectado,
        rostroDetectado: rostroDetectado,
        documentoDentroDelOverlay: documentoDentroDelOverlay,
        listoParaCapturar: listoEstable,
        mensaje: mensaje,
        tipoCaptura: tipoCaptura,
        timestamp: ahora,
        textoBloques: recognizedText.blocks,
        rostroRect: rostroRect,
        sensorOrientation: _sensorOrientation,
        mlKitRotation: _sensorOrientationToInputImageRotation(
          _sensorOrientation,
        ),
        textoReconocido: recognizedText.text,
        documentoRect: documentoRect,
        frameFormat: image.format.group.toString(),
        frameWidth: image.width,
        frameHeight: image.height,
        procesamientoMs: procesamientoTotalMs,
        analisisFps: fps,
        // Nuevos campos de tiempo por operación:
        yuvConversionMs: yuvConversionMs,
        inputImageCreationMs: inputImageCreationMs,
        ocrMs: ocrMs,
        faceDetectionMs: faceDetectionMs,
        documentoRectMs: documentoRectMs,
        coordenadasMs: coordenadasMs,
        contencionMs: contencionMs,
        stabilityTrackerMs: stabilityTrackerMs,
        // Contadores acumulativos:
        framesRecibidos: _framesRecibidos,
        framesDescartadosThrottle: _framesDescartadosThrottle,
        framesDescartadosProcesamiento: _framesDescartadosProcesamiento,
        procesamientosIniciados: _procesamientosIniciados,
        procesamientosFinalizados: _procesamientosFinalizados + 1,
        // Estado acumulativo y alineación:
        textoAcumulado: _textoAcumulado,
        rostroAcumulado: _rostroAcumulado,
        alineacionSuperiorIzquierda: alineacionSI,
        alineacionSuperiorDerecha: alineacionSD,
        alineacionInferiorIzquierda: alineacionII,
        alineacionInferiorDerecha: alineacionID,
        qrDetectados: qrRects.length,
        qrRects: qrRects,
        qrGrandes: qrGrandes,
        qrAcumulado: _qrAcumulado,
        qrMs: qrMs,
        rostroYaw: rostroRect?.headEulerAngleY,
        rostroPitch: rostroRect?.headEulerAngleX,
      );

      // Mantener último resultado para visualización.
      _ultimoResultadoVisual = resultado;

      // Mantener resultado reciente SOLO si no es obsoleto.
      _resultadoReciente = resultado;

      return resultado;
    } catch (e) {
      final resultado = _resultadoVacio(
        tipoCaptura: _mapearTipoCaptura(tipoCaptura),
        mensaje: 'Error de detección: $e',
        timestamp: ahora,
        frameFormat: image.format.group.toString(),
        frameWidth: image.width,
        frameHeight: image.height,
      );
      _ultimoResultadoVisual = resultado;
      _resultadoReciente = null;
      return resultado;
    } finally {
      _isProcessing = false;
      _procesamientosFinalizados++;
    }
  }

  /// Mapea CaptureKind (de verification_enums) a TipoCaptura (interno).
  TipoCaptura _mapearTipoCaptura(CaptureKind k) {
    switch (k) {
      case CaptureKind.selfie:
        return TipoCaptura.selfie;
      case CaptureKind.front:
      case CaptureKind.back:
        return TipoCaptura.ine;
    }
  }

  /// Construye un resultado vacío (sin detección).
  IneDetectionResult _resultadoVacio({
    required TipoCaptura tipoCaptura,
    required String mensaje,
    required DateTime timestamp,
    String? frameFormat,
    int? frameWidth,
    int? frameHeight,
  }) {
    return IneDetectionResult(
      indicadoresPresentes: false,
      textoINEDetectado: false,
      rostroDetectado: false,
      documentoDentroDelOverlay: false,
      listoParaCapturar: false,
      mensaje: mensaje,
      tipoCaptura: _mapearTipoCapturaInverso(tipoCaptura),
      timestamp: timestamp,
      frameFormat: frameFormat,
      frameWidth: frameWidth ?? 0,
      frameHeight: frameHeight ?? 0,
      procesamientoMs: 0,
      analisisFps: 0,
      yuvConversionMs: 0,
      inputImageCreationMs: 0,
      ocrMs: 0,
      faceDetectionMs: 0,
      documentoRectMs: 0,
      coordenadasMs: 0,
      contencionMs: 0,
      stabilityTrackerMs: 0,
      framesRecibidos: _framesRecibidos,
      framesDescartadosThrottle: _framesDescartadosThrottle,
      framesDescartadosProcesamiento: _framesDescartadosProcesamiento,
      procesamientosIniciados: _procesamientosIniciados,
      procesamientosFinalizados: _procesamientosFinalizados,
    );
  }

  /// Mapea TipoCaptura interno a CaptureKind para el resultado.
  CaptureKind _mapearTipoCapturaInverso(TipoCaptura t) {
    switch (t) {
      case TipoCaptura.selfie:
        return CaptureKind.selfie;
      case TipoCaptura.ine:
        return CaptureKind.front; // representa cualquier tipo INE
    }
  }

  /// Convierte un [CameraImage] a [InputImage] de ML Kit.
  ///
  /// Para Android (ImageFormatGroup.yuv420, 3 planos YUV_420_888), convierte
  /// a NV21 (plano Y + plano UV intercalado en orden VU), respetando
  /// bytesPerRow y bytesPerPixel de cada plano.
  ///
  /// Para iOS y otros formatos, declara el formato del grupo de cámara
  /// tal cual se recibió, sin conversiones aproximadas.
  InputImage? _cameraImageToInputImage(CameraImage image) {
    try {
      if (image.format.group == ImageFormatGroup.yuv420) {
        if (image.planes.length < 3) {
          final bytes = image.planes.first.bytes;
          return InputImage.fromBytes(
            bytes: bytes.buffer.asUint8List(),
            metadata: InputImageMetadata(
              size: Size(image.width.toDouble(), image.height.toDouble()),
              rotation: _sensorOrientationToInputImageRotation(
                _sensorOrientation,
              ),
              format: InputImageFormat.yuv420,
              bytesPerRow: image.planes.first.bytesPerRow,
            ),
          );
        }

        final yPlane = image.planes[0];
        final uPlane = image.planes[1];
        final vPlane = image.planes[2];

        final width = image.width;
        final height = image.height;

        final nv21 = convertYuv420ToNv21(
          yBytes: yPlane.bytes.buffer.asUint8List(),
          yBytesPerRow: yPlane.bytesPerRow,
          yBytesPerPixel: yPlane.bytesPerPixel,
          uBytes: uPlane.bytes.buffer.asUint8List(),
          uBytesPerRow: uPlane.bytesPerRow,
          uBytesPerPixel: uPlane.bytesPerPixel,
          vBytes: vPlane.bytes.buffer.asUint8List(),
          vBytesPerRow: vPlane.bytesPerRow,
          vBytesPerPixel: vPlane.bytesPerPixel,
          width: width,
          height: height,
        );

        if (nv21 == null) return null;

        return InputImage.fromBytes(
          bytes: nv21,
          metadata: InputImageMetadata(
            size: Size(width.toDouble(), height.toDouble()),
            rotation: _sensorOrientationToInputImageRotation(
              _sensorOrientation,
            ),
            format: InputImageFormat.nv21,
            bytesPerRow: width,
          ),
        );
      }

      // Para otros formatos (iOS y restantes), no hay conversión implementada.
      // Rechazar de forma controlada para no etiquetar bytes desconocidos como YUV420.
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Convierte un frame YUV_420_888 (3 planos: Y, U, V) a búfer NV21
  /// (plano Y seguido de plano UV intercalado en orden VU).
  ///
  /// Respeta [bytesPerRow] y [bytesPerPixel] de cada plano de forma
  /// independiente, sin asumir contigüidad ni stride de 1 byte por píxel.
  ///
  /// Retorna `null` si los buffers son insuficientes o si algún
  /// [bytesPerPixel] es nulo o cero.
  static Uint8List? convertYuv420ToNv21({
    required Uint8List yBytes,
    required int yBytesPerRow,
    required int? yBytesPerPixel,
    required Uint8List uBytes,
    required int uBytesPerRow,
    required int? uBytesPerPixel,
    required Uint8List vBytes,
    required int vBytesPerRow,
    required int? vBytesPerPixel,
    required int width,
    required int height,
  }) {
    // Validar bytesPerPixel: no puede ser null ni <= 0.
    if (yBytesPerPixel == null || yBytesPerPixel <= 0) return null;
    if (uBytesPerPixel == null || uBytesPerPixel <= 0) return null;
    if (vBytesPerPixel == null || vBytesPerPixel <= 0) return null;

    // Dimensiones cromáticas para YUV420: la mitad (redondeando hacia arriba
    // para soportar dimensiones impares).
    final uvWidth = (width + 1) ~/ 2;
    final uvHeight = (height + 1) ~/ 2;

    // Tamaño del búfer NV21: Y + UV intercalado (VU, 2 bytes por píxel cromático).
    final ySize = width * height;
    final uvSize = uvWidth * uvHeight * 2;
    final totalSize = ySize + uvSize;

    // Validar que los buffers de origen tengan suficientes bytes.
    final yNeeded = (height - 1) * yBytesPerRow + width * yBytesPerPixel;
    final uNeeded = (uvHeight - 1) * uBytesPerRow + uvWidth * uBytesPerPixel;
    final vNeeded = (uvHeight - 1) * vBytesPerRow + uvWidth * vBytesPerPixel;

    if (yBytes.length < yNeeded) return null;
    if (uBytes.length < uNeeded) return null;
    if (vBytes.length < vNeeded) return null;

    final nv21 = Uint8List(totalSize);
    int nv21Idx = 0;

    // Copiar plano Y fila por fila, respetando bytesPerRow y bytesPerPixel.
    for (var y = 0; y < height; y++) {
      final yRowOffset = y * yBytesPerRow;
      for (var x = 0; x < width; x++) {
        final idx = yRowOffset + x * yBytesPerPixel;
        if (idx >= yBytes.length) return null;
        nv21[nv21Idx++] = yBytes[idx];
      }
    }

    // Copiar plano UV intercalado en orden VU (NV21: primero V, luego U).
    // Respetar bytesPerRow y bytesPerPixel de U y V de forma independiente.
    for (var y = 0; y < uvHeight; y++) {
      final uvRowOffset = y * uBytesPerRow;
      for (var x = 0; x < uvWidth; x++) {
        final uIdx = uvRowOffset + x * uBytesPerPixel;
        final vIdx = uvRowOffset + x * vBytesPerPixel;
        if (uIdx >= uBytes.length || vIdx >= vBytes.length) return null;
        // NV21: VU, VU, VU...
        nv21[nv21Idx++] = vBytes[vIdx];
        nv21[nv21Idx++] = uBytes[uIdx];
      }
    }

    // Validar que llenamos exactamente el búfer esperado.
    if (nv21Idx != totalSize) return null;

    return nv21;
  }

  /// Convierte grados del sensor a [InputImageRotation] de ML Kit.
  ///
  /// La rotación pasada a ML Kit es la rotación necesaria para corregir la
  /// imagen y dejarla en orientación vertical (retrato).
  InputImageRotation _sensorOrientationToInputImageRotation(int orientation) {
    switch (orientation % 360) {
      case 0:
        return InputImageRotation.rotation0deg;
      case 90:
        return InputImageRotation.rotation90deg;
      case 180:
        return InputImageRotation.rotation180deg;
      case 270:
        return InputImageRotation.rotation270deg;
      default:
        return InputImageRotation.rotation0deg;
    }
  }

  /// Evalúa si el texto reconocido contiene palabras clave de la INE mexicana.
  ///
  /// Busca solo los términos esenciales de la INE, permitiendo que
  /// cualquiera de ellos cuente como "texto INE detectado":
  /// - "INSTITUTO NACIONAL ELECTORAL" (nombre completo)
  /// - "INSTITUTO", "NACIONAL", "ELECTORAL" (parciales del nombre)
  /// - "CURP" (clave del identificador)
  bool _containsIneText(String text) {
    final upper = text.toUpperCase();
    final keywords = [
      'INSTITUTO NACIONAL ELECTORAL',
      'INSTITUTO',
      'NACIONAL',
      'ELECTORAL',
      'CURP',
    ];
    return keywords.any(upper.contains);
  }

  /// Detecta la zona MRZ del reverso (líneas tipo
  /// `IDMEX2044864864<<4100083287019` / `DIAZ<MARTINEZ<<DANIEL`).
  ///
  /// El reverso no contiene las palabras clave del anverso, así que
  /// [_containsIneText] nunca daría true ahí. La MRZ se reconoce por
  /// secuencias con múltiples `<` y el prefijo de país/documento.
  bool _containsMrzText(String text) {
    final upper = text.toUpperCase();
    // Prefijos típicos de la MRZ mexicana.
    if (upper.contains('IDMEX') || upper.contains('I<MEX')) return true;
    // Líneas MRZ: 2+ '<' seguidos o '<' intercalados en bloque largo.
    return RegExp(r'[A-Z0-9]<{2,}').hasMatch(upper) ||
        RegExp(r'<[A-Z0-9]').hasMatch(upper) &&
            upper.split('\n').any((l) => l.trim().length >= 20);
  }

  /// Calcula el rectángulo estimado de la credencial como el bounding box
  /// que contiene a todos los bloques de texto detectados y, si existe, al rostro.
  ///
  /// **Esto es una estimación por OCR + rostro, no un contorno físico detectado.**
  ///
  /// Las coordenadas de ML Kit (`boundingBox`) están en el sistema de la
  /// imagen **corregida por rotación** (retrato en sensores 90/270). Por eso
  /// el `clamp` se aplica contra [_tamanoImagenCorregida] y no contra las
  /// dimensiones crudas del frame: usar el espacio equivocado recortaba
  /// (o dejaba salir) el rect estimado.
  Rect? _calcularDocumentoRectEstimado({
    required List<TextBlock> textoBloques,
    required Face? rostroRect,
    required Size frameSize,
    required InputImageRotation mlKitRotation,
  }) {
    final rects = <Rect>[];

    for (final block in textoBloques) {
      rects.add(block.boundingBox);
    }

    if (rostroRect != null) {
      rects.add(rostroRect.boundingBox);
    }

    if (rects.isEmpty) return null;

    double minX = rects.map((r) => r.left).reduce((a, b) => a < b ? a : b);
    double minY = rects.map((r) => r.top).reduce((a, b) => a < b ? a : b);
    double maxX = rects.map((r) => r.right).reduce((a, b) => a > b ? a : b);
    double maxY = rects.map((r) => r.bottom).reduce((a, b) => a > b ? a : b);

    // Agregar margen de seguridad (~10%) para aproximar el contorno físico.
    final ancho = maxX - minX;
    final alto = maxY - minY;
    final margenX = ancho * 0.10;
    final margenY = alto * 0.10;

    final rectConMargen = Rect.fromLTRB(
      minX - margenX,
      minY - margenY,
      maxX + margenX,
      maxY + margenY,
    );

    // Límites en el MISMO espacio que entrega ML Kit (imagen corregida).
    return limitarRectAlEspacioCorregido(
      rect: rectConMargen,
      frameSize: frameSize,
      mlKitRotation: mlKitRotation,
    );
  }

  /// Dimensiones de la imagen en el espacio de coordenadas de ML Kit.
  ///
  /// ML Kit rota la imagen según `InputImageMetadata.rotation` y devuelve los
  /// `boundingBox` sobre esa imagen ya rotada. Para rotaciones de 90°/270° el
  /// ancho y el alto quedan intercambiados respecto al frame crudo.
  ///
  /// Es el mismo criterio que usa `CameraCoordinateMapper.correctedSize`
  /// (sensor 90/270 ↔ rotación 90/270°), de modo que el rect estimado y el
  /// mapper trabajan en un espacio común.
  static Size tamanoImagenCorregida({
    required Size frameSize,
    required InputImageRotation mlKitRotation,
  }) {
    if (mlKitRotation == InputImageRotation.rotation90deg ||
        mlKitRotation == InputImageRotation.rotation270deg) {
      return Size(frameSize.height, frameSize.width);
    }
    return frameSize;
  }

  /// Limita [rect] a los límites de la imagen **corregida por rotación**.
  ///
  /// Aplicar el límite sobre las dimensiones crudas del frame recortaba el
  /// rect verticalmente en sensores landscape (90°/270°) y permitía que se
  /// extendiera fuera del ancho real de la imagen corregida.
  static Rect limitarRectAlEspacioCorregido({
    required Rect rect,
    required Size frameSize,
    required InputImageRotation mlKitRotation,
  }) {
    final limites = tamanoImagenCorregida(
      frameSize: frameSize,
      mlKitRotation: mlKitRotation,
    );
    return Rect.fromLTRB(
      rect.left.clamp(0.0, limites.width),
      rect.top.clamp(0.0, limites.height),
      rect.right.clamp(0.0, limites.width),
      rect.bottom.clamp(0.0, limites.height),
    );
  }

  /// Evalúa si el frame actual es listo para capturar según el tipo de captura.
  ///
  /// Para INE (`front`/`back`) se requiere EXPLÍCITAMENTE:
  /// - texto INE reconocido (no solo rostro)
  /// - documento dentro del overlay
  /// - rostro detectado
  ///
  /// Para selfie solo se requiere rostro detectado.
  ///
  /// Esta es la evaluación instantánea del frame actual. La estabilidad
  /// temporal se maneja por separado en [_actualizarEstabilidad].
  bool _evaluarListoParaCapturarInstantaneo({
    required CaptureKind tipoCaptura,
    required bool indicadoresPresentes,
    required bool documentoDentroDelOverlay,
    required bool textoINEDetectado,
    required bool rostroDetectado,
    required bool qrEstructuraAcumulado,
  }) {
    // Reverso (regla A): ≥1 QR acumulado + MRZ + contención en el overlay.
    // El reverso NO tiene rostro, por lo que exigirlo hacía imposible que
    // esta evaluación diera true.
    if (tipoCaptura == CaptureKind.back) {
      return qrEstructuraAcumulado &&
          textoINEDetectado &&
          documentoDentroDelOverlay;
    }

    if (tipoCaptura == CaptureKind.front) {
      // Para el anverso, texto INE es obligatorio. Un rostro sin texto INE
      // nunca habilita la captura de credencial.
      return textoINEDetectado && documentoDentroDelOverlay && rostroDetectado;
    }

    // Selfie: solo rostro detectado.
    return rostroDetectado;
  }

  /// Construye el mensaje de estado para mostrar al usuario.
  String _buildMessage({
    required bool indicadoresPresentes,
    required bool documentoDentroDelOverlay,
    required bool textoINEDetectado,
    required bool rostroDetectado,
    required bool qrEstructuraValido,
    required bool listoEstable,
    required CaptureKind tipoCaptura,
  }) {
    final esIne =
        tipoCaptura == CaptureKind.front || tipoCaptura == CaptureKind.back;

    if (!indicadoresPresentes) {
      if (tipoCaptura == CaptureKind.back) {
        return 'Coloca el REVERSO de tu credencial en el área visible';
      }
      return esIne
          ? 'Coloca el FRENTE de tu credencial en el área visible'
          : 'Coloca tu rostro dentro del óvalo';
    }

    // Mensajes para el usuario en INE: SOLO dos estados.
    //
    // 1. Alineación ("Alinea el FRENTE/REVERSO...") mientras falte
    //    cualquier condición (texto, rostro, QR, MRZ, contención) o la
    //    estabilidad. No se informa qué se está buscando adentro
    //    (QR, texto, rostro): el usuario no lo interpreta.
    // 2. "Enfocando, no mueva la cámara" cuando todo está listo y la
    //    pantalla asienta el enfoque antes de capturar.
    // Reverso (regla A): QR + MRZ + contención. Sin rostro.
    if (tipoCaptura == CaptureKind.back) {
      if (!qrEstructuraValido ||
          !textoINEDetectado ||
          !documentoDentroDelOverlay ||
          !listoEstable) {
        return 'Alinea el REVERSO de tu credencial dentro del marco';
      }
      return 'Enfocando, no mueva la cámara';
    }

    if (esIne &&
        (!textoINEDetectado ||
            !documentoDentroDelOverlay ||
            !rostroDetectado ||
            !listoEstable)) {
      return 'Alinea el FRENTE de tu credencial dentro del marco';
    }

    if (!rostroDetectado) {
      return 'Rostro no detectado, colócate frente a la cámara';
    }

    // Selfie: la guía visual de la pantalla manda; este texto es residual.
    if (!listoEstable) return 'Validando estabilidad…';
    return 'Enfocando, no mueva la cámara';
  }

  /// Verifica si un rectángulo está dentro del overlay (con tolerancia).
  ///
  /// Usa la misma tolerancia ([_toleranciaOverlay]) que la validación por
  /// esquinas, de modo que ambas validaciones son coherentes entre sí.
  bool _documentoDentroDelOverlayCompleto(
    Rect documentoRect,
    Rect overlayRect,
  ) {
    if (documentoRect.isEmpty || overlayRect.isEmpty) return false;

    final overlay = _overlayConMargen(overlayRect);

    return documentoRect.left >= overlay.left &&
        documentoRect.top >= overlay.top &&
        documentoRect.right <= overlay.right &&
        documentoRect.bottom <= overlay.bottom;
  }

  /// Expande el overlay con la tolerancia [_toleranciaOverlay] (fracción del
  /// tamaño del overlay). Es la única fuente de tolerancia: la usan la
  /// contención completa y la validación por esquinas.
  Rect _overlayConMargen(Rect overlayRect) {
    final margenX = overlayRect.width * _toleranciaOverlay;
    final margenY = overlayRect.height * _toleranciaOverlay;
    return Rect.fromLTRB(
      overlayRect.left - margenX,
      overlayRect.top - margenY,
      overlayRect.right + margenX,
      overlayRect.bottom + margenY,
    );
  }

  /// Verifica si un punto está dentro de un rectángulo.
  bool _puntoDentroDeRect(Offset punto, Rect rect) {
    return punto.dx >= rect.left &&
        punto.dx <= rect.right &&
        punto.dy >= rect.top &&
        punto.dy <= rect.bottom;
  }

  /// Libera los recursos de ML Kit.
  Future<void> dispose() async {
    await _textRecognizer.close();
    await _faceDetector.close();
    await _barcodeScanner.close();
  }

  /// Obtiene el último resultado para visualización (durante throttle).
  IneDetectionResult? get ultimoResultadoVisual => _ultimoResultadoVisual;

  /// Obtiene el resultado reciente válido para autorizar captura.
  /// Devuelve null si el resultado es obsoleto o no existe.
  IneDetectionResult? get resultadoRecienteValido {
    if (_resultadoReciente == null) return null;
    final ahora = DateTime.now();
    if (ahora.difference(_resultadoReciente!.timestamp).inMilliseconds >
        antiguedadMaximaResultadoMs) {
      return null;
    }
    return _resultadoReciente;
  }

  /// Tiempo acumulado de estabilidad actual en ms (para debug).
  int get tiempoAcumuladoEstabilidadMs =>
      _stabilityTracker.tiempoAcumuladoEstabilidadMs;

  /// Tiempo requerido para estabilidad en ms.
  int get tiempoRequeridoEstabilidadMs =>
      _stabilityTracker.tiempoRequeridoEstabilidadMs;

  /// Tiempo restante para alcanzar la estabilidad en ms.
  int get tiempoRestanteEstabilidadMs =>
      _stabilityTracker.tiempoRestanteEstabilidadMs;

  /// Indica si el último resultado reciente es obsoleto (para debug).
  bool get ultimoResultadoRecienteObsoleto =>
      _stabilityTracker.ultimoResultadoRecienteObsoleto;

  /// Motivo del último reinicio de ventana de estabilidad (para debug).
  String? get motivoUltimoReinicio => _stabilityTracker.motivoUltimoReinicio;

  /// Último valor de isReady recibido (para debug).
  bool? get ultimoIsReady => _stabilityTracker.ultimoIsReady;

  // ── Diagnóstico de sesión (solo lectura, sin efectos secundarios) ──────

  /// Último valor instantáneo de `listoParaCapturar` evaluado (debug).
  bool get ultimoListoInstantaneo => _ultimoListoInstantaneo;

  /// Milisegundos desde la última detección de texto INE (-1 si nunca).
  int get msDesdeUltimoTextoDetectado =>
      _ultimoTextoDetectado == null
          ? -1
          : DateTime.now().difference(_ultimoTextoDetectado!).inMilliseconds;

  /// Milisegundos desde la última detección de rostro (-1 si nunca).
  int get msDesdeUltimoRostroDetectado =>
      _ultimoRostroDetectado == null
          ? -1
          : DateTime.now().difference(_ultimoRostroDetectado!).inMilliseconds;

  /// Intervalo (ms) desde la última observación positiva del tracker
  /// (-1 si no hay ninguna) (debug).
  int get intervaloDesdeObservacionPositivaMs =>
      _stabilityTracker.msDesdeUltimaObservacionPositiva ?? -1;

  /// Reinicios acumulados del tracker por frame no listo (debug).
  int get reiniciosPorNoListo => _stabilityTracker.reiniciosPorNoListo;

  /// Reinicios acumulados del tracker por observación obsoleta (debug).
  int get reiniciosPorObsoleto => _stabilityTracker.reiniciosPorObsoleto;

  /// Reinicios acumulados del tracker por intervalo excedido (debug).
  int get reiniciosPorIntervalo => _stabilityTracker.reiniciosPorIntervalo;
}
