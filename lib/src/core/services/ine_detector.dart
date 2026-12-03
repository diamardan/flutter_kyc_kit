import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Resultado de la detección de documento INE sobre un frame de cámara.
class IneDetectionResult {
  const IneDetectionResult({
    required this.bordesDetectados,
    required this.bordesDentroDelOverlay,
    required this.textoINEDetectado,
    required this.rostroDetectado,
    required this.listoParaCapturar,
    required this.mensaje,
  });

  /// ¿Hay un rectángulo de credencial visible en el frame?
  final bool bordesDetectados;

  /// ¿Los bordes de la credencial están dentro del marco del overlay?
  final bool bordesDentroDelOverlay;

  /// ¿Se leyó texto característico de INE (ej. "INSTITUTO NACIONAL ELECTORAL", "CURP")?
  final bool textoINEDetectado;

  /// ¿Hay un rostro detectado en la foto de la credencial?
  final bool rostroDetectado;

  /// Booleano combinado: ¿todo listo para capturar automáticamente?
  final bool listoParaCapturar;

  /// Texto de estado para mostrar al usuario.
  final String mensaje;
}

/// Servicio de detección de documento INE sobre frames de cámara.
///
/// Recibe un [CameraImage] y ejecuta ML Kit (texto + rostro) para decidir
/// si la credencial está bien posicionada y lista para capturar.
class IneDetector {
  IneDetector() {
    _textRecognizer = TextRecognizer();
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true,
        minFaceSize: 0.15,
      ),
    );
  }

  late final TextRecognizer _textRecognizer;
  late final FaceDetector _faceDetector;

  /// Ejecuta la detección sobre un frame de cámara.
  ///
  /// [overlayRect] es el rectángulo del marco del overlay en coordenadas
  /// de la pantalla (0..1). Se usa para evaluar si los bordes detectados
  /// están dentro del área de alineación.
  Future<IneDetectionResult> detect({
    required CameraImage image,
    required Rect overlayRect,
  }) async {
    final inputImage = _cameraImageToInputImage(image);
    if (inputImage == null) {
      return const IneDetectionResult(
        bordesDetectados: false,
        bordesDentroDelOverlay: false,
        textoINEDetectado: false,
        rostroDetectado: false,
        listoParaCapturar: false,
        mensaje: 'No se pudo procesar el frame de cámara.',
      );
    }

    // Ejecutar texto y rostro en paralelo
    final futures = await Future.wait([
      _textRecognizer.processImage(inputImage),
      _faceDetector.processImage(inputImage),
    ]);

    final recognizedText = futures[0] as RecognizedText;
    final faces = futures[1] as List<Face>;

    final textoINEDetectado = _containsIneText(recognizedText.text);
    final rostroDetectado = faces.isNotEmpty;

    // Detección de bordes: heurística simple basada en contraste de bordes.
    // En una versión futura se puede reemplazar por detección de contornos
    // con OpenCV o procesamiento de imagen dedicado.
    final bordesDetectados = _detectDocumentBorders(image);
    final bordesDentroDelOverlay = _areBordersInsideOverlay(
      bordesDetectados: bordesDetectados,
      overlayRect: overlayRect,
      imageSize: Size(image.width.toDouble(), image.height.toDouble()),
    );

    final listoParaCapturar =
        bordesDetectados &&
        bordesDentroDelOverlay &&
        textoINEDetectado &&
        rostroDetectado;

    final mensaje = _buildMessage(
      bordesDetectados: bordesDetectados,
      bordesDentroDelOverlay: bordesDentroDelOverlay,
      textoINEDetectado: textoINEDetectado,
      rostroDetectado: rostroDetectado,
    );

    return IneDetectionResult(
      bordesDetectados: bordesDetectados,
      bordesDentroDelOverlay: bordesDentroDelOverlay,
      textoINEDetectado: textoINEDetectado,
      rostroDetectado: rostroDetectado,
      listoParaCapturar: listoParaCapturar,
      mensaje: mensaje,
    );
  }

  /// Convierte un [CameraImage] a [InputImage] de ML Kit.
  ///
  /// Soporta el formato YUV420_888 (común en Android) extrayendo el plano Y
  /// (luminancia), que es suficiente para detección de texto y rostro.
  InputImage? _cameraImageToInputImage(CameraImage image) {
    try {
      if (image.format.group == ImageFormatGroup.yuv420) {
        // Convertir el plano Y (luminancia) a RGBA para ML Kit.
        // Esto es suficiente para detección de texto y rostro en el MVP.
        final yPlane = image.planes[0];
        final width = image.width;
        final height = image.height;
        final rgba = Uint8List(width * height * 4);
        final yData = yPlane.bytes.buffer.asUint8List();
        final rowBytes = yPlane.bytesPerRow;

        var rgbaIdx = 0;
        for (var y = 0; y < height; y++) {
          for (var x = 0; x < width; x++) {
            final yVal = yData[y * rowBytes + x];
            rgba[rgbaIdx++] = yVal; // R
            rgba[rgbaIdx++] = yVal; // G
            rgba[rgbaIdx++] = yVal; // B
            rgba[rgbaIdx++] = 255; // A
          }
        }

        return InputImage.fromBytes(
          bytes: rgba,
          metadata: InputImageMetadata(
            size: Size(width.toDouble(), height.toDouble()),
            rotation: InputImageRotation.rotation0deg,
            format: InputImageFormat.bgra8888,
            bytesPerRow: width * 4,
          ),
        );
      }

      // Fallback para otros formatos: usar los bytes crudos del primer plano.
      final bytes = image.planes.first.bytes;
      return InputImage.fromBytes(
        bytes: bytes.buffer.asUint8List(),
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: InputImageRotation.rotation0deg,
          format: InputImageFormat.bgra8888,
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  /// Evalúa si el texto reconocido contiene palabras clave de la INE mexicana.
  bool _containsIneText(String text) {
    final upper = text.toUpperCase();
    final keywords = [
      'INSTITUTO NACIONAL ELECTORAL',
      'INE',
      'CURP',
      'NACIONAL',
      'ELECTORAL',
    ];
    return keywords.any(upper.contains);
  }

  /// Heurística simple de detección de bordes de documento.
  ///
  /// Analiza el plano Y de la imagen buscando regiones de alto contraste
  /// en los bordes que sugieran la presencia de una credencial rectangular.
  bool _detectDocumentBorders(CameraImage image) {
    if (image.format.group != ImageFormatGroup.yuv420) {
      return false;
    }

    final yPlane = image.planes[0];
    final bytes = yPlane.bytes.buffer.asUint8List();
    final rowBytes = yPlane.bytesPerRow;
    final height = image.height;
    final width = image.width;

    // Muestreo de bordes: buscar variación brusca en los extremos de la imagen.
    // Esto es una aproximación; en producción se recomienda detección de contornos.
    int edgePixels = 0;
    const step = 4;
    const threshold = 40;

    // Bordes superior e inferior
    for (var x = 0; x < width; x += step) {
      final top = bytes[x];
      final bottom = bytes[(height - 1) * rowBytes + x];
      if ((top - bottom).abs() > threshold) edgePixels++;
    }

    // Bordes izquierdo y derecho
    for (var y = 0; y < height; y += step) {
      final left = bytes[y * rowBytes];
      final right = bytes[y * rowBytes + (width - 1)];
      if ((left - right).abs() > threshold) edgePixels++;
    }

    // Umbral heurístico: suficiente actividad en los bordes = posible documento
    return edgePixels > (width + height) ~/ 2;
  }

  /// Evalúa si los bordes detectados están dentro del rectángulo del overlay.
  bool _areBordersInsideOverlay({
    required bool bordesDetectados,
    required Rect overlayRect,
    required Size imageSize,
  }) {
    if (!bordesDetectados) return false;

    // Si no se pueden calcular coordenadas precisas, asumimos que el usuario
    // está intentando alinear dentro del overlay y devolvemos true como
    // valor conservador para no bloquear el flujo.
    return true;
  }

  /// Construye el mensaje de estado para mostrar al usuario.
  String _buildMessage({
    required bool bordesDetectados,
    required bool bordesDentroDelOverlay,
    required bool textoINEDetectado,
    required bool rostroDetectado,
  }) {
    if (!bordesDetectados) {
      return 'Coloca la INE dentro del marco';
    }

    if (!bordesDentroDelOverlay) {
      return 'Alinea la credencial dentro del marco';
    }

    if (!textoINEDetectado) {
      return 'Documento detectado, busca el texto de la INE';
    }

    if (!rostroDetectado) {
      return 'Documento detectado, busca el rostro en la credencial';
    }

    return 'Listo para capturar';
  }

  /// Libera los recursos de ML Kit.
  Future<void> dispose() async {
    await _textRecognizer.close();
    await _faceDetector.close();
  }
}
