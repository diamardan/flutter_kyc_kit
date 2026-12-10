import 'dart:io';
import 'dart:ui' show Rect, Size;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Procesa la foto recién tomada antes de devolverla al flujo.
///
/// Dos pasos, en orden:
///
/// 1. **Normalizar a vertical**: `bakeOrientation` aplica el tag EXIF a
///    los píxeles. La foto de cámara nace landscape de sensor y solo se
///    ve derecha por el EXIF; tras este paso los píxeles ya son portrait
///    (alto > ancho) y el JPEG re-codificado no necesita EXIF.
/// 2. **Recorte opcional al overlay**: si [fraccionesRecorte] no es null,
///    se recorta el rectángulo (fracciones 0..1 de la foto ya derecha).
///
/// El trabajo (decodificar una foto completa) corre en un isolate vía
/// [compute]. Ante cualquier fallo devuelve la ruta original: procesar
/// nunca debe perder una captura ya tomada.
class CapturedPhotoProcessor {
  const CapturedPhotoProcessor._();

  /// Expande un rect en fracciones (0..1) según márgenes proporcionales
  /// al tamaño del propio rect, recortando el resultado a 0..1.
  ///
  /// [margenHorizontal] aplica a izquierda/derecha como fracción del
  /// ancho del rect; [margenSuperior]/[margenInferior] como fracción del
  /// alto. Así la selfie puede recibir más tolerancia abajo
  /// (barbilla/cuello) que arriba.
  static Rect expandir(
    Rect fracciones, {
    required double margenHorizontal,
    double? margenSuperior,
    double? margenInferior,
  }) {
    if (fracciones.isEmpty) return fracciones;
    final sup = margenSuperior ?? margenHorizontal;
    final inf = margenInferior ?? margenHorizontal;
    return Rect.fromLTRB(
      (fracciones.left - fracciones.width * margenHorizontal).clamp(0.0, 1.0),
      (fracciones.top - fracciones.height * sup).clamp(0.0, 1.0),
      (fracciones.right + fracciones.width * margenHorizontal).clamp(0.0, 1.0),
      (fracciones.bottom + fracciones.height * inf).clamp(0.0, 1.0),
    );
  }

  /// Convierte un rect en fracciones (0..1) a píxeles de una imagen de
  /// [tamanoImagen], recortado a los bordes. Rect vacío si no cabe.
  static Rect rectEnPixeles(Size tamanoImagen, Rect fracciones) {
    if (tamanoImagen.width <= 0 || tamanoImagen.height <= 0) return Rect.zero;
    final left = (fracciones.left * tamanoImagen.width).clamp(
      0.0,
      tamanoImagen.width,
    );
    final top = (fracciones.top * tamanoImagen.height).clamp(
      0.0,
      tamanoImagen.height,
    );
    final right = (fracciones.right * tamanoImagen.width).clamp(
      0.0,
      tamanoImagen.width,
    );
    final bottom = (fracciones.bottom * tamanoImagen.height).clamp(
      0.0,
      tamanoImagen.height,
    );
    if (right - left < 1 || bottom - top < 1) return Rect.zero;
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// Normaliza (y opcionalmente recorta) la foto en [sourcePath].
  ///
  /// Devuelve la ruta del archivo procesado, o [sourcePath] sin cambios
  /// si algo falla. [fraccionesRecorte] es null cuando no hay recorte.
  static Future<String> procesar({
    required String sourcePath,
    Rect? fraccionesRecorte,
    int quality = 95,
  }) async {
    try {
      return await compute(_procesarIsolate, <String, Object?>{
        'sourcePath': sourcePath,
        'quality': quality,
        if (fraccionesRecorte != null) ...{
          'fLeft': fraccionesRecorte.left,
          'fTop': fraccionesRecorte.top,
          'fRight': fraccionesRecorte.right,
          'fBottom': fraccionesRecorte.bottom,
        },
      });
    } catch (_) {
      // Nunca perder la foto por un fallo de procesamiento.
      return sourcePath;
    }
  }
}

/// Cuerpo del isolate. Función top-level (requisito de [compute]).
Future<String> _procesarIsolate(Map<String, Object?> args) async {
  final sourcePath = args['sourcePath'] as String;
  final quality = args['quality'] as int;

  final bytes = await File(sourcePath).readAsBytes();
  final decoded = img.decodeJpg(bytes);
  if (decoded == null) return sourcePath;

  debugPrint('CapturedPhotoProcessor: foto ${decoded.width}x${decoded.height}');

  // 1) EXIF a píxeles: portrait real, sin depender del tag al mostrar.
  var image = img.bakeOrientation(decoded);

  // 2) Recorte al overlay, ahora en coordenadas de la foto ya derecha.
  if (args.containsKey('fLeft')) {
    final fracciones = Rect.fromLTRB(
      args['fLeft'] as double,
      args['fTop'] as double,
      args['fRight'] as double,
      args['fBottom'] as double,
    );
    final rect = CapturedPhotoProcessor.rectEnPixeles(
      Size(image.width.toDouble(), image.height.toDouble()),
      fracciones,
    );
    if (!rect.isEmpty) {
      image = img.copyCrop(
        image,
        x: rect.left.toInt(),
        y: rect.top.toInt(),
        width: rect.width.toInt(),
        height: rect.height.toInt(),
      );
    }
  }

  debugPrint('CapturedPhotoProcessor: salida ${image.width}x${image.height}');

  final encoded = img.encodeJpg(image, quality: quality);
  final outPath = _rutaSalida(sourcePath, args.containsKey('fLeft'));
  await File(outPath).writeAsBytes(encoded, flush: true);
  return outPath;
}

/// Ruta del archivo procesado: mismo directorio, sufijo según el paso.
String _rutaSalida(String sourcePath, bool conRecorte) {
  final lower = sourcePath.toLowerCase();
  final ext =
      (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) ? '.jpg' : '.jpg';
  final sinExt = sourcePath.substring(0, sourcePath.length - ext.length);
  final sufijo = conRecorte ? '_crop' : '_vertical';
  return '$sinExt$sufijo$ext';
}
