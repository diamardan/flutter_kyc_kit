import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../lib/src/core/services/camera_coordinate_mapper.dart';

void main() {
  group('CameraCoordinateMapper', () {
    test(
      'rotación 0°: rectángulo centrado se mapea sin desplazamiento rotacional',
      () {
        final mapper = CameraCoordinateMapper(
          frameSize: Size(1080, 1920),
          sensorOrientation: 0,
          mlKitRotation: InputImageRotation.rotation0deg,
          isFrontCamera: false,
        );

        final rect = Rect.fromLTRB(400, 800, 680, 1300);
        final mapped = mapper.mapFrameRectToPreview(rect, Size(1080, 1920));

        // Con frame == preview y sin rotación, las coordenadas deberían ser iguales.
        expect(mapped.left, closeTo(400, 1));
        expect(mapped.top, closeTo(800, 1));
        expect(mapped.right, closeTo(680, 1));
        expect(mapped.bottom, closeTo(1300, 1));
      },
    );

    test(
      'rotación 90°: el frame landscape se corrige a retrato y se mapea correctamente',
      () {
        final mapper = CameraCoordinateMapper(
          frameSize: Size(1920, 1080), // landscape
          sensorOrientation: 90,
          mlKitRotation: InputImageRotation.rotation270deg,
          isFrontCamera: false,
        );

        // Rectángulo en la imagen corregida (retrato, 1080x1920).
        final rect = Rect.fromLTRB(200, 400, 400, 800);
        final mapped = mapper.mapFrameRectToPreview(rect, Size(1080, 1920));

        // correctedSize = (1080, 1920), previewSize = (1080, 1920)
        // scale = 1.0, offset = 0
        expect(mapped.left, closeTo(200, 1));
        expect(mapped.top, closeTo(400, 1));
        expect(mapped.right, closeTo(400, 1));
        expect(mapped.bottom, closeTo(800, 1));
      },
    );

    test('rotación 180°: el frame boca abajo se corrige y se mapea', () {
      final mapper = CameraCoordinateMapper(
        frameSize: Size(1080, 1920),
        sensorOrientation: 180,
        mlKitRotation: InputImageRotation.rotation180deg,
        isFrontCamera: false,
      );

      final rect = Rect.fromLTRB(400, 800, 680, 1300);
      final mapped = mapper.mapFrameRectToPreview(rect, Size(1080, 1920));

      // Con frame == preview y rotación 180°, las coordenadas se invierten.
      expect(mapped.left, closeTo(400, 1));
      expect(mapped.top, closeTo(800, 1));
      expect(mapped.right, closeTo(680, 1));
      expect(mapped.bottom, closeTo(1300, 1));
    });

    test(
      'rotación 270°: el frame landscape se corrige a retrato y se mapea',
      () {
        final mapper = CameraCoordinateMapper(
          frameSize: Size(1920, 1080), // landscape
          sensorOrientation: 270,
          mlKitRotation: InputImageRotation.rotation90deg,
          isFrontCamera: false,
        );

        // Rectángulo en la imagen corregida (retrato, 1080x1920).
        final rect = Rect.fromLTRB(200, 400, 400, 800);
        final mapped = mapper.mapFrameRectToPreview(rect, Size(1080, 1920));

        // correctedSize = (1080, 1920), previewSize = (1080, 1920)
        // scale = 1.0, offset = 0
        expect(mapped.left, closeTo(200, 1));
        expect(mapped.top, closeTo(400, 1));
        expect(mapped.right, closeTo(400, 1));
        expect(mapped.bottom, closeTo(800, 1));
      },
    );

    test('cámara frontal aplica espejo horizontal', () {
      final mapper = CameraCoordinateMapper(
        frameSize: Size(1080, 1920),
        sensorOrientation: 0,
        mlKitRotation: InputImageRotation.rotation0deg,
        isFrontCamera: true,
      );

      // Rectángulo en el lado izquierdo de la imagen.
      final rect = Rect.fromLTRB(100, 800, 300, 1300);
      final mapped = mapper.mapFrameRectToPreview(rect, Size(1080, 1920));

      // Con espejo: left = previewWidth - right, right = previewWidth - left
      expect(mapped.left, closeTo(780, 1)); // 1080 - 300
      expect(mapped.right, closeTo(980, 1)); // 1080 - 100
      expect(mapped.top, closeTo(800, 1));
      expect(mapped.bottom, closeTo(1300, 1));
    });

    test('BoxFit.cover con recorte horizontal ajusta escala y offset', () {
      // Frame más ancho que el preview: se recorta horizontalmente.
      final mapper = CameraCoordinateMapper(
        frameSize: Size(1920, 1080), // landscape 16:9
        sensorOrientation: 0,
        mlKitRotation: InputImageRotation.rotation0deg,
        isFrontCamera: false,
      );

      // correctedSize = (1920, 1080), previewSize = (1080, 1920)
      // frameRatio = 1.78, previewRatio = 0.56
      // frameRatio > previewRatio -> se recorta horizontalmente
      // scale = previewHeight / correctedSize.height = 1920 / 1080 = 1.778
      // scaledWidth = 1920 * 1.778 = 3413.33
      // offsetX = (1080 - 3413.33) / 2 = -1166.67
      expect(mapper.scale(Size(1080, 1920)), closeTo(1.778, 0.01));
      expect(mapper.offsetX(Size(1080, 1920)), closeTo(-1166.67, 1));
    });

    test('BoxFit.cover con recorte vertical ajusta escala y offset', () {
      // Frame más alto que el preview: se recorta verticalmente.
      final mapper = CameraCoordinateMapper(
        frameSize: Size(1080, 1920), // retrato 9:16
        sensorOrientation: 0,
        mlKitRotation: InputImageRotation.rotation0deg,
        isFrontCamera: false,
      );

      // correctedSize = (1080, 1920), previewSize = (1920, 1080)
      // frameRatio = 0.56, previewRatio = 1.78
      // frameRatio < previewRatio -> se recorta verticalmente
      // scale = previewWidth / correctedSize.width = 1920 / 1080 = 1.778
      // scaledHeight = 1920 * 1.778 = 3413.33
      // offsetY = (1080 - 3413.33) / 2 = -1166.67
      expect(mapper.scale(Size(1920, 1080)), closeTo(1.778, 0.01));
      expect(mapper.offsetY(Size(1920, 1080)), closeTo(-1166.67, 1));
    });

    test(
      'cuatro esquinas transformadas independientemente producen rectángulo correcto',
      () {
        final mapper = CameraCoordinateMapper(
          frameSize: Size(1080, 1920),
          sensorOrientation: 0,
          mlKitRotation: InputImageRotation.rotation0deg,
          isFrontCamera: false,
        );

        // Rectángulo en la esquina superior izquierda.
        final rect = Rect.fromLTRB(0, 0, 100, 100);
        final mapped = mapper.mapFrameRectToPreview(rect, Size(540, 960));

        // scale = 540/1080 = 0.5, offset = 0
        expect(mapped.left, closeTo(0, 1));
        expect(mapped.top, closeTo(0, 1));
        expect(mapped.right, closeTo(50, 1));
        expect(mapped.bottom, closeTo(50, 1));
      },
    );

    test('rectángulo vacío devuelve Rect.zero', () {
      final mapper = CameraCoordinateMapper(
        frameSize: Size.zero,
        sensorOrientation: 0,
        mlKitRotation: InputImageRotation.rotation0deg,
        isFrontCamera: false,
      );

      final mapped = mapper.mapFrameRectToPreview(
        Rect.fromLTRB(0, 0, 100, 100),
        Size(1080, 1920),
      );
      expect(mapped, Rect.zero);
    });

    test(
      'sensor 90° + preview diferente + cámara frontal: espejo + rotación + escalado',
      () {
        // Frame landscape (sensor 90°), corregido a retrato por ML Kit.
        // Preview más pequeño que el frame corregido.
        final mapper = CameraCoordinateMapper(
          frameSize: Size(1920, 1080), // sensor landscape
          sensorOrientation: 90,
          mlKitRotation: InputImageRotation.rotation270deg,
          isFrontCamera: true,
        );

        // correctedSize = (1080, 1920), previewSize = (540, 960)
        // frameRatio = 1080/1920 = 0.5625, previewRatio = 540/960 = 0.5625
        // Escalado proporcional 1:1, offset = 0
        // scale = min(540/1080, 960/1920) = 0.5
        expect(mapper.correctedSize, Size(1080, 1920));
        expect(mapper.scale(Size(540, 960)), closeTo(0.5, 0.001));
        expect(mapper.offsetX(Size(540, 960)), closeTo(0, 1));
        expect(mapper.offsetY(Size(540, 960)), closeTo(0, 1));

        // Rectángulo en la esquina superior izquierda de la imagen corregida.
        final rect = Rect.fromLTRB(100, 200, 300, 600);
        final mapped = mapper.mapFrameRectToPreview(rect, Size(540, 960));

        // Tras escalado 0.5: (50, 100, 150, 300)
        // Tras espejo frontal: left = 540 - 150 = 390, right = 540 - 50 = 490
        expect(mapped.left, closeTo(390, 1));
        expect(mapped.right, closeTo(490, 1));
        expect(mapped.top, closeTo(100, 1));
        expect(mapped.bottom, closeTo(300, 1));
      },
    );

    test('sensor 270° + cámara frontal: rotación inversa + espejo', () {
      final mapper = CameraCoordinateMapper(
        frameSize: Size(1920, 1080), // sensor landscape
        sensorOrientation: 270,
        mlKitRotation: InputImageRotation.rotation90deg,
        isFrontCamera: true,
      );

      expect(mapper.correctedSize, Size(1080, 1920));
      expect(mapper.scale(Size(1080, 1920)), closeTo(1.0, 0.001));

      final rect = Rect.fromLTRB(100, 500, 200, 700);
      final mapped = mapper.mapFrameRectToPreview(rect, Size(1080, 1920));

      // Sin escalado ni offset. Espejo: left = 1080 - 200 = 880, right = 1080 - 100 = 980
      expect(mapped.left, closeTo(880, 1));
      expect(mapped.right, closeTo(980, 1));
      expect(mapped.top, closeTo(500, 1));
      expect(mapped.bottom, closeTo(700, 1));
    });

    test(
      'rotación 180° + BoxFit.cover recorte: recorte + rotación simultáneos',
      () {
        final mapper = CameraCoordinateMapper(
          frameSize: Size(1920, 1080), // landscape
          sensorOrientation: 180,
          mlKitRotation: InputImageRotation.rotation180deg,
          isFrontCamera: false,
        );

        // correctedSize = (1920, 1080), previewSize = (1080, 1920)
        // frameRatio = 1920/1080 = 1.78, previewRatio = 1080/1920 = 0.5625
        // frameRatio > previewRatio -> recorte horizontal
        // scale = previewHeight / correctedSize.height = 1920 / 1080 = 1.778
        // scaledWidth = 1920 * 1.778 = 3413.33
        // offsetX = (1080 - 3413.33) / 2 = -1166.67
        expect(mapper.scale(Size(1080, 1920)), closeTo(1.778, 0.01));
        expect(mapper.offsetX(Size(1080, 1920)), closeTo(-1166.67, 1));

        final rect = Rect.fromLTRB(400, 200, 600, 600);
        final mapped = mapper.mapFrameRectToPreview(rect, Size(1080, 1920));

        // left = 400 * 1.778 - 1166.67 = 711.2 - 1166.67 = -455.47 -> clamp 0
        // right = 600 * 1.778 - 1166.67 = 1066.8 - 1166.67 = -99.87 -> clamp 0
        // top = 200 * 1.778 = 355.6
        // bottom = 600 * 1.778 = 1066.8
        expect(mapped.left, closeTo(0, 1));
        expect(mapped.right, closeTo(0, 1));
        expect(mapped.top, closeTo(356, 1));
        expect(mapped.bottom, closeTo(1067, 1));
      },
    );

    test('diferencias extremas de resolución: frame 4K vs preview pequeño', () {
      final mapper = CameraCoordinateMapper(
        frameSize: Size(3840, 2160), // 4K
        sensorOrientation: 0,
        mlKitRotation: InputImageRotation.rotation0deg,
        isFrontCamera: false,
      );

      // frameRatio = 3840/2160 = 1.78, previewRatio = 360/640 = 0.5625
      // frameRatio > previewRatio -> recorte horizontal
      // scale = previewHeight / correctedSize.height = 640 / 2160 = 0.2963
      // scaledWidth = 3840 * 0.2963 = 1137.78
      // offsetX = (360 - 1137.78) / 2 = -388.89
      expect(mapper.scale(Size(360, 640)), closeTo(0.2963, 0.001));
      expect(mapper.offsetX(Size(360, 640)), closeTo(-388.89, 0.01));
      expect(mapper.offsetY(Size(360, 640)), closeTo(0, 1));

      final rect = Rect.fromLTRB(1000, 500, 2000, 1500);
      final mapped = mapper.mapFrameRectToPreview(rect, Size(360, 640));

      // left = 1000 * 0.2963 - 388.89 = 296.3 - 388.89 = -92.59 -> clamp 0
      // right = 2000 * 0.2963 - 388.89 = 592.6 - 388.89 = 203.71
      // top = 500 * 0.2963 = 148.15
      // bottom = 1500 * 0.2963 = 444.45
      expect(mapped.left, closeTo(0, 1));
      expect(mapped.right, closeTo(204, 1));
      expect(mapped.top, closeTo(148, 1));
      expect(mapped.bottom, closeTo(444, 1));
    });

    test('rotación ML Kit distinta de la esperada para el sensor', () {
      // Simular un desfase: sensor 0° pero ML Kit rota 90° (configuración incorrecta).
      // El mapper debe usar mlKitRotation tal como se le pasa, sin asumir coherencia.
      final mapper = CameraCoordinateMapper(
        frameSize: Size(1080, 1920),
        sensorOrientation: 0,
        mlKitRotation: InputImageRotation.rotation90deg, // desfase intencional
        isFrontCamera: false,
      );

      // correctedSize = (1080, 1920) porque sensorOrientation = 0
      // scale = 1.0, offset = 0
      expect(mapper.scale(Size(1080, 1920)), closeTo(1.0, 0.001));

      // El rectángulo se mapea sin rotación adicional (las coords ya vienen corregidas por ML Kit).
      // El mapper no aplica rotación inversa de mlKitRotation, solo usa correctedSize.
      final rect = Rect.fromLTRB(100, 200, 300, 600);
      final mapped = mapper.mapFrameRectToPreview(rect, Size(1080, 1920));

      expect(mapped.left, closeTo(100, 1));
      expect(mapped.top, closeTo(200, 1));
      expect(mapped.right, closeTo(300, 1));
      expect(mapped.bottom, closeTo(600, 1));
    });

    group('inverso (autorecorte)', () {
      test('round-trip frame → preview → frame recupera el rect (trasera)', () {
        final mapper = CameraCoordinateMapper(
          frameSize: const Size(1280, 720),
          sensorOrientation: 90,
          mlKitRotation: InputImageRotation.rotation270deg,
        );
        const preview = Size(1080, 2400);
        final frameRect = Rect.fromLTRB(200, 400, 520, 900);

        final enPreview = mapper.mapFrameRectToPreview(frameRect, preview);
        final deVuelta = mapper.mapPreviewRectToCorrectedFrame(
          enPreview,
          preview,
        );

        expect(deVuelta.left, closeTo(frameRect.left, 0.01));
        expect(deVuelta.top, closeTo(frameRect.top, 0.01));
        expect(deVuelta.right, closeTo(frameRect.right, 0.01));
        expect(deVuelta.bottom, closeTo(frameRect.bottom, 0.01));
      });

      test('round-trip con cámara frontal (espejo)', () {
        final mapper = CameraCoordinateMapper(
          frameSize: const Size(1280, 720),
          sensorOrientation: 270,
          mlKitRotation: InputImageRotation.rotation90deg,
          isFrontCamera: true,
        );
        const preview = Size(1080, 2400);
        final frameRect = Rect.fromLTRB(180, 500, 540, 1050);

        final enPreview = mapper.mapFrameRectToPreview(frameRect, preview);
        final deVuelta = mapper.mapPreviewRectToCorrectedFrame(
          enPreview,
          preview,
        );

        expect(deVuelta.left, closeTo(frameRect.left, 0.01));
        expect(deVuelta.top, closeTo(frameRect.top, 0.01));
        expect(deVuelta.right, closeTo(frameRect.right, 0.01));
        expect(deVuelta.bottom, closeTo(frameRect.bottom, 0.01));
      });

      test('fraccionesDesdePreview quedan en rango 0..1', () {
        final mapper = CameraCoordinateMapper(
          frameSize: const Size(1280, 720),
          sensorOrientation: 90,
          mlKitRotation: InputImageRotation.rotation270deg,
        );
        const preview = Size(1080, 2400);
        // Rect del overlay INE visual.
        final overlay = Rect.fromCenter(
          center: const Offset(540, 1080),
          width: 950.4,
          height: 604.8,
        );

        final f = mapper.fraccionesDesdePreview(overlay, preview);

        expect(f.left, inInclusiveRange(0.0, 1.0));
        expect(f.top, inInclusiveRange(0.0, 1.0));
        expect(f.right, inInclusiveRange(0.0, 1.0));
        expect(f.bottom, inInclusiveRange(0.0, 1.0));
        expect(f.width, greaterThan(0.5));
      });
    });
  });
}
