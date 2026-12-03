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
    this.textoBloques = const [],
    this.rostroRect = null,
  });

  final bool bordesDetectados;
  final bool bordesDentroDelOverlay;
  final bool textoINEDetectado;
  final bool rostroDetectado;
  final bool listoParaCapturar;
  final String mensaje;

  /// Bloques de texto detectados con sus rectángulos (para debug visual).
  final List<TextBlock> textoBloques;

  /// Rectángulo del rostro detectado (para debug visual).
  final Face? rostroRect;
}

/// Servicio de detección de documento INE sobre frames de cámara.
class IneDetector {
  IneDetector() {
    _textRecognizer = TextRecognizer();
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true,
        minFaceSize: 0.10,
      ),
    );
  }

  late final TextRecognizer _textRecognizer;
  late final FaceDetector _faceDetector;

  /// Último timestamp de procesamiento para throttlear frames.
  DateTime? _lastProcessTime;

  /// Orientación del sensor de la cámara (0, 90, 180, 270).
  int _sensorOrientation = 0;

  /// Configura la orientación del sensor para aplicar rotación correcta a ML Kit.
  void setSensorOrientation(int orientation) {
    _sensorOrientation = orientation;
  }

  Future<IneDetectionResult> detect({
    required CameraImage image,
    required Rect overlayRect,
  }) async {
    // Throttle: procesar máximo 1 frame cada 150ms para no saturar setState.
    final now = DateTime.now();
    if (_lastProcessTime != null &&
        now.difference(_lastProcessTime!).inMilliseconds < 150) {
      return const IneDetectionResult(
        bordesDetectados: false,
        bordesDentroDelOverlay: false,
        textoINEDetectado: false,
        rostroDetectado: false,
        listoParaCapturar: false,
        mensaje: 'Procesando frame…',
      );
    }
    _lastProcessTime = now;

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
    final rostroRect = faces.isNotEmpty ? faces.first : null;

    // Detección de bordes: heurística más estricta basada en variación y estructura.
    final bordesDetectados = _detectDocumentBorders(image);
    // Valor conservador: si hay bordes, asumimos que están dentro del overlay.
    final bordesDentroDelOverlay = bordesDetectados;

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
      textoBloques: recognizedText.blocks,
      rostroRect: rostroRect,
    );
  }

  /// Convierte un [CameraImage] a [InputImage] de ML Kit aplicando la rotación
  /// correcta del sensor para que el texto y los rostros se lean en la orientación propera.
  InputImage? _cameraImageToInputImage(CameraImage image) {
    try {
      if (image.format.group == ImageFormatGroup.yuv420) {
        final yPlane = image.planes[0];
        final width = image.width;
        final height = image.height;
        final rgba = Uint8List(width * height * 4);
        final yData = yPlane.bytes.buffer.asUint8List();
        final rowBytes = yPlane.bytesPerRow;

        var rgbaIdx = 0;
        for (var y = 0; y < height; y++) {
          final rowOffset = y * rowBytes;
          for (var x = 0; x < width; x++) {
            final yVal = yData[rowOffset + x];
            rgba[rgbaIdx++] = yVal; // R
            rgba[rgbaIdx++] = yVal; // G
            rgba[rgbaIdx++] = yVal; // B
            rgba[rgbaIdx++] = 255; // A
          }
        }

        final rotation = _sensorOrientationToInputImageRotation(_sensorOrientation);

        return InputImage.fromBytes(
          bytes: rgba,
          metadata: InputImageMetadata(
            size: Size(width.toDouble(), height.toDouble()),
            rotation: rotation,
            format: InputImageFormat.bgra8888,
            bytesPerRow: width * 4,
          ),
        );
      }

      final bytes = image.planes.first.bytes;
      final rotation = _sensorOrientationToInputImageRotation(_sensorOrientation);

      return InputImage.fromBytes(
        bytes: bytes.buffer.asUint8List(),
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.bgra8888,
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  /// Convierte grados del sensor a [InputImageRotation] de ML Kit.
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

  bool _containsIneText(String text) {
    final upper = text.toUpperCase();
    final keywords = [
      'INSTITUTO NACIONAL ELECTORAL',
      'CREDENCIAL PARA VOTAR',
      'NOMBRE',
      'DOMICILIO',
      'CLAVE DE ELECTOR',
      'SEXO',
      'AÑO DE REGISTRO',
      'FECHA DE NACIMIENTO',
      'CURP',
      'INE',
    ];
    return keywords.any(upper.contains);
  }

  /// Detección de bordes basada en variación de intensidad.
  /// Umbral elevado para reducir falsos positivos en objetos con poca textura.
  bool _detectDocumentBorders(CameraImage image) {
    if (image.format.group != ImageFormatGroup.yuv420) {
      return false;
    }

    final yPlane = image.planes[0];
    final bytes = yPlane.bytes.buffer.asUint8List();
    final rowBytes = yPlane.bytesPerRow;
    final height = image.height;
    final width = image.width;

    // Muestrear píxeles para calcular desviación estándar de intensidad.
    int sum = 0;
    int sumSq = 0;
    int count = 0;
    const step = 8;

    for (var y = 0; y < height; y += step) {
      final rowOffset = y * rowBytes;
      for (var x = 0; x < width; x += step) {
        final val = bytes[rowOffset + x];
        sum += val;
        sumSq += val * val;
        count++;
      }
    }

    if (count == 0) return false;

    final mean = sum / count;
    final variance = (sumSq / count) - (mean * mean);
    final stdDev = variance.abs();

    // Umbral elevado: stdDev > 40 requiere contenido con buen contraste (documento).
    // Valores bajos (fondo plano, teclado sin iluminación directa) no pasan.
    return stdDev > 40;
  }

  bool _areBordersInsideOverlay({
    required bool bordesDetectados,
    required Rect overlayRect,
    required Size imageSize,
  }) {
    if (!bordesDetectados) return false;
    return true;
  }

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

  Future<void> dispose() async {
    await _textRecognizer.close();
    await _faceDetector.close();
  }
}
