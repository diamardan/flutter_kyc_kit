import 'dart:ui';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Mapeador único de coordenadas entre el frame de cámara y el preview widget.
///
/// Centraliza toda la transformación para que los painters no calculen
/// escalas o rotaciones de forma independiente e inconsistente.
///
/// Considera:
/// - Resolución real del frame (ancho x alto en píxeles del sensor).
/// - Orientación del sensor (grados: 0, 90, 180, 270).
/// - Rotación aplicada a ML Kit para corregir la imagen.
/// - Tamaño real del preview widget en pantalla (pasado como argumento).
/// - Escalado proporcional (BoxFit.cover) y recorte resultante.
/// - Desplazamientos por recorte horizontal o vertical.
/// - Cámara frontal (espejo horizontal) cuando corresponde.
///
/// Las coordenadas de entrada (documentoRect) se asumen en el sistema de la
/// imagen ya corregida por ML Kit (retrato). El mapeador las transforma a
/// coordenadas de pantalla del preview widget.
class CameraCoordinateMapper {
  CameraCoordinateMapper({
    required this.frameSize,
    required this.sensorOrientation,
    required this.mlKitRotation,
    this.isFrontCamera = false,
  });

  /// Tamaño real del frame entregado por la cámara (píxeles del sensor).
  final Size frameSize;

  /// Orientación del sensor de la cámara (grados: 0, 90, 180, 270).
  final int sensorOrientation;

  /// Rotación aplicada a ML Kit para corregir la imagen (InputImageRotation).
  final InputImageRotation mlKitRotation;

  /// Si la cámara es frontal, se aplica espejo horizontal.
  final bool isFrontCamera;

  /// Dimensiones de la imagen corregida por ML Kit (siempre retrato).
  Size get correctedSize {
    if (sensorOrientation == 90 || sensorOrientation == 270) {
      // El frame original es landscape; tras corrección de ML Kit es retrato.
      return Size(frameSize.height, frameSize.width);
    }
    return Size(frameSize.width, frameSize.height);
  }

  /// Escalado efectivo aplicado al frame corregido para llenar el preview con BoxFit.cover.
  double scale(Size previewSize) {
    if (correctedSize.width == 0 || correctedSize.height == 0) return 1.0;
    final frameRatio = correctedSize.width / correctedSize.height;
    final previewRatio = previewSize.width / previewSize.height;
    if (frameRatio > previewRatio) {
      // El frame corregido es más ancho relativo al preview: se recorta horizontalmente.
      return previewSize.height / correctedSize.height;
    } else {
      // El frame corregido es más alto relativo al preview: se recorta verticalmente.
      return previewSize.width / correctedSize.width;
    }
  }

  /// Desplazamiento en X producido por el recorte de BoxFit.cover.
  double offsetX(Size previewSize) {
    if (correctedSize.width == 0 || correctedSize.height == 0) return 0.0;
    final scaledWidth = correctedSize.width * scale(previewSize);
    return (previewSize.width - scaledWidth) / 2;
  }

  /// Desplazamiento en Y producido por el recorte de BoxFit.cover.
  double offsetY(Size previewSize) {
    if (correctedSize.width == 0 || correctedSize.height == 0) return 0.0;
    final scaledHeight = correctedSize.height * scale(previewSize);
    return (previewSize.height - scaledHeight) / 2;
  }

  /// Convierte un [Rect] de la imagen corregida por ML Kit a coordenadas de
  /// pantalla del preview widget.
  ///
  /// El [rect] se asume en coordenadas de la imagen corregida (retrato).
  /// Se aplica:
  /// 1. Escalado proporcional (BoxFit.cover).
  /// 2. Desplazamiento por recorte.
  /// 3. Espejo horizontal si es cámara frontal.
  ///
  /// [previewSize] es el tamaño real del widget de preview en pantalla.
  /// Si tiene dimensiones cero, se retorna Rect.zero.
  Rect mapFrameRectToPreview(Rect rect, Size previewSize) {
    if (correctedSize.width == 0 || correctedSize.height == 0) return Rect.zero;
    if (previewSize.width == 0 || previewSize.height == 0) return Rect.zero;

    // Las 4 esquinas del rectángulo en coordenadas de imagen corregida.
    final p1 = Offset(rect.left, rect.top);
    final p2 = Offset(rect.right, rect.top);
    final p3 = Offset(rect.right, rect.bottom);
    final p4 = Offset(rect.left, rect.bottom);

    // Transformar cada esquina independientemente sin reutilizar
    // coordenadas ya modificadas.
    final t1 = _transformPoint(p1, previewSize);
    final t2 = _transformPoint(p2, previewSize);
    final t3 = _transformPoint(p3, previewSize);
    final t4 = _transformPoint(p4, previewSize);

    // Calcular el rectángulo final a partir de los puntos transformados.
    final finalLeft = [
      t1.dx,
      t2.dx,
      t3.dx,
      t4.dx,
    ].reduce((a, b) => a < b ? a : b);
    final finalTop = [
      t1.dy,
      t2.dy,
      t3.dy,
      t4.dy,
    ].reduce((a, b) => a < b ? a : b);
    final finalRight = [
      t1.dx,
      t2.dx,
      t3.dx,
      t4.dx,
    ].reduce((a, b) => a > b ? a : b);
    final finalBottom = [
      t1.dy,
      t2.dy,
      t3.dy,
      t4.dy,
    ].reduce((a, b) => a > b ? a : b);

    return Rect.fromLTRB(
      finalLeft.clamp(0, previewSize.width),
      finalTop.clamp(0, previewSize.height),
      finalRight.clamp(0, previewSize.width),
      finalBottom.clamp(0, previewSize.height),
    );
  }

  /// Transforma un punto individual de coordenadas de imagen corregida a
  /// coordenadas de pantalla del preview.
  Offset _transformPoint(Offset point, Size previewSize) {
    // Paso 1: Escalar con BoxFit.cover.
    final scaledX = point.dx * scale(previewSize) + offsetX(previewSize);
    final scaledY = point.dy * scale(previewSize) + offsetY(previewSize);

    // Paso 2: Espejo horizontal para cámara frontal.
    if (isFrontCamera) {
      return Offset(previewSize.width - scaledX, scaledY);
    }

    return Offset(scaledX, scaledY);
  }

  /// Convierte un [Offset] de la imagen corregida a coordenadas de pantalla del preview.
  Offset mapFramePointToPreview(Offset point, Size previewSize) {
    return _transformPoint(point, previewSize);
  }

  /// Inversa de [_transformPoint]: un punto en pantalla vuelve al sistema
  /// de la imagen corregida por ML Kit (sin espejo, sin cover ni offsets).
  Offset _inverseTransformPoint(Offset point, Size previewSize) {
    // Deshacer espejo frontal y el cover (escala + offsets).
    final scaledX = isFrontCamera ? previewSize.width - point.dx : point.dx;
    final s = scale(previewSize);
    if (s == 0) return Offset.zero;
    return Offset(
      (scaledX - offsetX(previewSize)) / s,
      (point.dy - offsetY(previewSize)) / s,
    );
  }

  /// Convierte un [Rect] en coordenadas de pantalla del preview al sistema
  /// de la imagen corregida, recortado a [correctedSize].
  ///
  /// Es la inversa de [mapFrameRectToPreview]. Se usa para el autorecorte:
  /// el rect del overlay (pantalla) se expresa en píxeles de la foto.
  Rect mapPreviewRectToCorrectedFrame(Rect rect, Size previewSize) {
    if (correctedSize.width == 0 || correctedSize.height == 0) return Rect.zero;
    if (previewSize.width == 0 || previewSize.height == 0) return Rect.zero;

    final corners =
        [
          Offset(rect.left, rect.top),
          Offset(rect.right, rect.top),
          Offset(rect.right, rect.bottom),
          Offset(rect.left, rect.bottom),
        ].map((p) => _inverseTransformPoint(p, previewSize)).toList();

    final left = corners.map((p) => p.dx).reduce((a, b) => a < b ? a : b);
    final top = corners.map((p) => p.dy).reduce((a, b) => a < b ? a : b);
    final right = corners.map((p) => p.dx).reduce((a, b) => a > b ? a : b);
    final bottom = corners.map((p) => p.dy).reduce((a, b) => a > b ? a : b);

    return Rect.fromLTRB(
      left.clamp(0.0, correctedSize.width),
      top.clamp(0.0, correctedSize.height),
      right.clamp(0.0, correctedSize.width),
      bottom.clamp(0.0, correctedSize.height),
    );
  }

  /// Fracciones (0..1) de [rect] en el preview dentro de la imagen corregida.
  ///
  /// Independiente de la resolución: multiplicar por el tamaño real de la
  /// foto guardada da el rect en píxeles de la foto.
  Rect fraccionesDesdePreview(Rect rect, Size previewSize) {
    if (correctedSize.width == 0 || correctedSize.height == 0) return Rect.zero;
    final frameRect = mapPreviewRectToCorrectedFrame(rect, previewSize);
    return Rect.fromLTRB(
      frameRect.left / correctedSize.width,
      frameRect.top / correctedSize.height,
      frameRect.right / correctedSize.width,
      frameRect.bottom / correctedSize.height,
    );
  }
}
