import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/config/identity_verification_config.dart';
import '../../core/services/ine_detector.dart';
import '../../core/theme/identity_verification_theme.dart';
import '../../core/models/verification_enums.dart';

class CameraCaptureScreen extends StatefulWidget {
  const CameraCaptureScreen({
    super.key,
    required this.kind,
    required this.config,
    required this.theme,
  });

  final CaptureKind kind;
  final IdentityVerificationConfig config;
  final IdentityVerificationTheme theme;

  @override
  State<CameraCaptureScreen> createState() => _CameraCaptureScreenState();
}

class _CameraCaptureScreenState extends State<CameraCaptureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _initializing = true;
  bool _capturing = false;
  String? _error;
  Timer? _timeout;
  Timer? _manualTimeout;
  IneDetector? _detector;
  IneDetectionResult? _lastResult;
  int _stableFrames = 0;
  bool _autoCaptured = false;
  bool _showManualCapture = false;
  int imageWidth = 0;
  int imageHeight = 0;

  bool get _isSelfie => widget.kind == CaptureKind.selfie;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _detector = IneDetector();
    _requestPermissionAndInitialize();
    _manualTimeout = Timer(widget.config.manualCaptureTimeout, () {
      if (mounted && !_autoCaptured && !_showManualCapture) {
        setState(() => _showManualCapture = true);
      }
    });
  }

  Future<void> _requestPermissionAndInitialize() async {
    final status = await Permission.camera.request();
    if (status != PermissionStatus.granted) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'Permiso de cámara denegado. No se puede continuar.';
      });
      return;
    }
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final cameras = await availableCameras();
      final desired = _isSelfie
          ? CameraLensDirection.front
          : CameraLensDirection.back;
      final camera = cameras.firstWhere(
        (item) => item.lensDirection == desired,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _initializing = false;
      });
      // Configurar orientación del sensor para ML Kit (rotación correcta de imagen)
      final sensorOrientation = controller.description.sensorOrientation;
      _detector?.setSensorOrientation(sensorOrientation);
      _startImageStream();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'No fue posible iniciar la cámara: $error';
      });
    }
  }

  void _startImageStream() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    controller.startImageStream((image) async {
      if (_capturing || _autoCaptured) return;
      final detector = _detector;
      if (detector == null) return;

      // Usar dimensiones del frame de cámara directamente (más confiable que previewSize)
      final width = image.width.toDouble();
      final height = image.height.toDouble();
      if (width == 0 || height == 0) return;
      imageWidth = image.width;
      imageHeight = image.height;
      final overlayWidth = width * 0.88;
      final overlayHeight = width * 0.56;
      final overlayRect = Rect.fromCenter(
        center: Offset(width / 2, height * 0.45),
        width: overlayWidth,
        height: overlayHeight,
      );

      try {
        final result = await detector.detect(
          image: image,
          overlayRect: overlayRect,
        );
        if (!mounted) return;
        setState(() {
          _lastResult = result;
          if (result.listoParaCapturar) {
            _stableFrames++;
            if (_stableFrames >= widget.config.stableFramesForAutoCapture &&
                !_autoCaptured) {
              _autoCaptured = true;
              _takePicture();
            }
          } else {
            _stableFrames = 0;
          }
        });
      } catch (_) {
        // Ignorar errores de frame individual
      }
    });
  }

  Future<void> _takePicture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _capturing) {
      return;
    }
    setState(() => _capturing = true);
    try {
      final image = await controller.takePicture();
      if (!mounted) return;
      Navigator.of(context).pop(image.path);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _error = 'No se pudo tomar la fotografía. Inténtalo nuevamente.';
      });
    }
  }

  void _onManualCapture() {
    _takePicture();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      controller.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed) {
      _initialize();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timeout?.cancel();
    _manualTimeout?.cancel();
    _detector?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Color _overlayColor() {
    final result = _lastResult;
    if (result == null) return const Color(0xFFF5A623); // Ámbar inicial
    if (result.listoParaCapturar) return Colors.green;
    if (result.bordesDetectados && !result.bordesDentroDelOverlay) {
      return Colors.red;
    }
    return const Color(0xFFF5A623); // Ámbar buscando
  }

  String _statusMessage() {
    final result = _lastResult;
    if (result == null) return 'Iniciando cámara…';
    return result.mensaje;
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_isSelfie ? 'Captura de selfie' : 'Captura de INE'),
      ),
      body: _initializing
          ? const Center(child: CircularProgressIndicator())
          : _error != null && controller == null
              ? _errorView()
              : controller == null
                  ? _errorView()
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        CameraPreview(controller),
                        CustomPaint(
                          painter: _CaptureOverlayPainter(
                            isSelfie: _isSelfie,
                            color: _overlayColor(),
                          ),
                        ),
                        if (widget.config.debugDetector && _lastResult != null)
                          CustomPaint(
                            painter: _DetectionBoxesPainter(
                              textoBloques: _lastResult!.textoBloques,
                              rostroRect: _lastResult!.rostroRect,
                              imageSize: Size(
                                imageWidth.toDouble(),
                                imageHeight.toDouble(),
                              ),
                            ),
                          ),
                        Positioned(
                          top: 24,
                          left: 24,
                          right: 24,
                          child: Text(
                            _isSelfie
                                ? 'Centra tu rostro dentro del óvalo'
                                : _statusMessage(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              shadows: [Shadow(blurRadius: 8)],
                            ),
                          ),
                        ),
                        if (_showManualCapture && !_autoCaptured)
                          Positioned(
                            bottom: 110,
                            left: 20,
                            right: 20,
                            child: Text(
                              'No se detectó la credencial automáticamente',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                shadows: [Shadow(blurRadius: 4)],
                              ),
                            ),
                          ),
                        if (_showManualCapture && !_autoCaptured)
                          Positioned(
                            bottom: 56,
                            left: 24,
                            right: 24,
                            child: SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: _capturing ? null : _onManualCapture,
                                icon: const Icon(Icons.camera_alt),
                                label: const Text('Tomar foto manualmente'),
                              ),
                            ),
                          ),
                        if (!_showManualCapture && !_autoCaptured)
                          Positioned(
                            bottom: 28,
                            left: 24,
                            right: 24,
                            child: FilledButton.icon(
                              onPressed: _capturing ? null : _takePicture,
                              icon: const Icon(Icons.camera_alt),
                              label: Text(_capturing
                                  ? 'Capturando…'
                                  : _isSelfie
                                      ? 'Mantener posición y capturar'
                                      : 'Tomar fotografía'),
                            ),
                          ),
                        if (widget.config.debugDetector && _lastResult != null)
                          _buildDebugOverlay(),
                      ],
                    ),
    );
  }

  Widget _buildDebugOverlay() {
    final result = _lastResult!;
    return Positioned(
      top: 80,
      left: 12,
      right: 12,
      child: Container(
        padding: const EdgeInsets.all(8),
        color: Colors.black.withValues(alpha: 0.7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'DEBUG DETECTOR',
              style: const TextStyle(
                color: Colors.yellow,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text('bordes: ${result.bordesDetectados}',
                style: const TextStyle(color: Colors.white, fontSize: 10)),
            Text('dentro: ${result.bordesDentroDelOverlay}',
                style: const TextStyle(color: Colors.white, fontSize: 10)),
            Text('textoINE: ${result.textoINEDetectado}',
                style: const TextStyle(color: Colors.white, fontSize: 10)),
            Text('rostro: ${result.rostroDetectado}',
                style: const TextStyle(color: Colors.white, fontSize: 10)),
            Text('listo: ${result.listoParaCapturar}',
                style: const TextStyle(color: Colors.white, fontSize: 10)),
            Text('frames: $_stableFrames',
                style: const TextStyle(color: Colors.white, fontSize: 10)),
            Text('msg: ${result.mensaje}',
                style: const TextStyle(color: Colors.white, fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget _errorView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.camera_alt_outlined,
                  color: Colors.white, size: 48),
              const SizedBox(height: 16),
              Text(_error ?? 'Cámara no disponible',
                  style: const TextStyle(color: Colors.white),
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  setState(() {
                    _error = null;
                    _initializing = true;
                  });
                  _initialize();
                },
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
}

class _CaptureOverlayPainter extends CustomPainter {
  _CaptureOverlayPainter({required this.isSelfie, required this.color});

  final bool isSelfie;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final rect = isSelfie
        ? Rect.fromCenter(
            center: Offset(size.width / 2, size.height * 0.43),
            width: size.width * 0.68,
            height: size.height * 0.43,
          )
        : Rect.fromCenter(
            center: Offset(size.width / 2, size.height * 0.45),
            width: size.width * 0.88,
            height: size.width * 0.56,
          );
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(isSelfie ? rect.width / 2 : 16),
    );
    canvas.drawRRect(rrect, paint);
    final shade = Paint()..color = Colors.black.withValues(alpha: 0.35);
    final full = Path()..addRect(Offset.zero & size);
    final cutout = Path()..addRRect(rrect);
    canvas.drawPath(
      Path.combine(PathOperation.difference, full, cutout),
      shade,
    );
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _CaptureOverlayPainter oldDelegate) =>
      oldDelegate.isSelfie != isSelfie || oldDelegate.color != color;
}

/// Dibuja los rectángulos de texto y rostro detectados por ML Kit
/// sobre la vista de cámara (solo modo debug).
class _DetectionBoxesPainter extends CustomPainter {
  _DetectionBoxesPainter({
    required this.textoBloques,
    required this.rostroRect,
    required this.imageSize,
  });

  final List<TextBlock> textoBloques;
  final Face? rostroRect;
  final Size imageSize;

  @override
  void paint(Canvas canvas, Size screenSize) {
    // Escalar coordenadas de la imagen de cámara al tamaño de pantalla
    final scaleX = screenSize.width / imageSize.width;
    final scaleY = screenSize.height / imageSize.height;

    // Dibujar bloques de texto en cyan
    final textoPaint = Paint()
      ..color = Colors.cyan.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (final block in textoBloques) {
      final rect = _scaleRect(block.boundingBox, scaleX, scaleY, screenSize);
      canvas.drawRect(rect, textoPaint);
    }

    // Dibujar rostro en magenta
    if (rostroRect != null) {
      final rostroPaint = Paint()
        ..color = Colors.deepPurple.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      final rect = _scaleRect(
        rostroRect!.boundingBox,
        scaleX,
        scaleY,
        screenSize,
      );
      canvas.drawRect(rect, rostroPaint);
    }
  }

  Rect _scaleRect(
    Rect rect,
    double scaleX,
    double scaleY,
    Size screenSize,
  ) {
    return Rect.fromLTWH(
      rect.left * scaleX,
      rect.top * scaleY,
      rect.width * scaleX,
      rect.height * scaleY,
    );
  }

  @override
  bool shouldRepaint(covariant _DetectionBoxesPainter oldDelegate) =>
      oldDelegate.textoBloques != textoBloques ||
      oldDelegate.rostroRect != rostroRect;
}
