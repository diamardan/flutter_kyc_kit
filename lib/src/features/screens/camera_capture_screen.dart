import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/identity_verification_config.dart';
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
  Timer? _countdownTimer;
  int? _countdown;

  bool get _isSelfie => widget.kind == CaptureKind.selfie;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
    _timeout = Timer(widget.config.captureTimeout, () {
      if (mounted && !_capturing) {
        setState(() => _error =
            'Se agotó el tiempo. Comprueba los permisos y vuelve a intentarlo.');
      }
    });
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
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'No fue posible iniciar la cámara: $error';
      });
    }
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
      context.pop(image.path);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _error = 'No se pudo tomar la fotografía. Inténtalo nuevamente.';
      });
    }
  }

  void _startSelfieCountdown() {
    if (_countdownTimer?.isActive ?? false) return;
    setState(() => _countdown = widget.config.selfieCountdown.inSeconds);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final value = (_countdown ?? 1) - 1;
      if (value <= 0) {
        timer.cancel();
        setState(() => _countdown = null);
        _takePicture();
      } else {
        setState(() => _countdown = value);
      }
    });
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
    _countdownTimer?.cancel();
    _controller?.dispose();
    super.dispose();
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
                  : SafeArea(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CameraPreview(controller),
                          CustomPaint(
                            painter: _CaptureOverlayPainter(
                              isSelfie: _isSelfie,
                              color: widget.theme.primaryColor,
                            ),
                          ),
                          Positioned(
                            top: 24,
                            left: 24,
                            right: 24,
                            child: Text(
                              _isSelfie
                                  ? 'Centra tu rostro dentro del óvalo'
                                  : 'Alinea toda tu credencial dentro del marco',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                shadows: [Shadow(blurRadius: 8)],
                              ),
                            ),
                          ),
                          if (_countdown != null)
                            Center(
                              child: Text(
                                '$_countdown',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 88,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          if (_error != null)
                            Positioned(
                              bottom: 110,
                              left: 20,
                              right: 20,
                              child: Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                          Positioned(
                            bottom: 28,
                            left: 24,
                            right: 24,
                            child: FilledButton.icon(
                              onPressed: _capturing
                                  ? null
                                  : _isSelfie
                                      ? _startSelfieCountdown
                                      : _takePicture,
                              icon: const Icon(Icons.camera_alt),
                              label: Text(_capturing
                                  ? 'Capturando…'
                                  : _isSelfie
                                      ? 'Mantener posición y capturar'
                                      : 'Tomar fotografía'),
                            ),
                          ),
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
            center: Offset(size.width / 2, size.height * .43),
            width: size.width * .68,
            height: size.height * .43,
          )
        : Rect.fromCenter(
            center: Offset(size.width / 2, size.height * .45),
            width: size.width * .88,
            height: size.width * .56,
          );
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(isSelfie ? rect.width / 2 : 16),
    );
    canvas.drawRRect(rrect, paint);
    final shade = Paint()..color = Colors.black.withValues(alpha: .35);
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
