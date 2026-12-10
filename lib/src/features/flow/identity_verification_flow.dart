import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/identity_verification_config.dart';
import '../../core/models/identity_verification_result.dart';
import '../../core/models/verification_enums.dart';
import '../../core/theme/identity_verification_theme.dart';
import '../screens/camera_capture_screen.dart';
import '../screens/instructions_screen.dart';

/// ¿Es el crash conocido de `camera 0.11.4` al cerrar la cámara?
///
/// Bug del plugin (corregido recién en `camera 0.12.0+2`): el closure de
/// `onCameraError` en `_initializeWithDescription` asigna `value` después
/// de `dispose()`, lanzando "A CameraController was used after being
/// disposed" (camera_controller.dart:359). Como 0.12.x exige Flutter
/// 3.38+ y este kit soporta desde 3.29, se filtra **solo ese error
/// exacto** mientras el flujo está activo; todo lo demás se reporta
/// normal. Quitar junto con el filtro cuando se actualice el plugin.
bool esErrorConocidoCameraDisposed(FlutterErrorDetails details) {
  final texto = details.exceptionAsString();
  if (!texto.contains('A CameraController was used after being disposed')) {
    return false;
  }
  final stack = details.stack?.toString() ?? '';
  return stack.contains('CameraController._initializeWithDescription') ||
      stack.contains('camera_controller.dart:359');
}

class IdentityVerificationFlow extends StatelessWidget {
  const IdentityVerificationFlow({
    super.key,
    required this.config,
    required this.onCompleted,
    this.onCancelled,
    this.theme = const IdentityVerificationTheme(),
    this.onError,
  });

  final IdentityVerificationConfig config;
  final IdentityVerificationTheme theme;
  final ValueChanged<IdentityVerificationResult> onCompleted;
  final VoidCallback? onCancelled;
  final ValueChanged<Object>? onError;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      child: Theme(
        data: theme.toThemeData(),
        child: _VerificationFlowBody(
          config: config,
          theme: theme,
          onCompleted: onCompleted,
          onCancelled: onCancelled,
          onError: onError,
        ),
      ),
    );
  }
}

class _VerificationFlowBody extends StatefulWidget {
  const _VerificationFlowBody({
    required this.config,
    required this.theme,
    required this.onCompleted,
    this.onCancelled,
    this.onError,
  });

  final IdentityVerificationConfig config;
  final IdentityVerificationTheme theme;
  final ValueChanged<IdentityVerificationResult> onCompleted;
  final VoidCallback? onCancelled;
  final ValueChanged<Object>? onError;

  @override
  State<_VerificationFlowBody> createState() => _VerificationFlowBodyState();
}

class _VerificationFlowBodyState extends State<_VerificationFlowBody> {
  VerificationStep _step = VerificationStep.onboarding;
  String? _frontPath;
  String? _backPath;
  String? _selfiePath;
  bool _busy = false;

  /// Handler previo de [FlutterError.onError], restaurado al salir.
  void Function(FlutterErrorDetails)? _handlerPrevio;

  /// Handler instalado por este flujo (para restaurarlo si sigue puesto).
  void Function(FlutterErrorDetails)? _nuestroHandler;

  @override
  void initState() {
    super.initState();
    // Filtro del bug conocido de camera 0.11.4 (ver
    // [esErrorConocidoCameraDisposed]). Solo vive mientras el flujo
    // está montado — las pantallas de captura cuelgan de este árbol.
    _handlerPrevio = FlutterError.onError;
    final previo = _handlerPrevio;
    _nuestroHandler = (details) {
      if (esErrorConocidoCameraDisposed(details)) return;
      previo?.call(details);
    };
    FlutterError.onError = _nuestroHandler;
  }

  @override
  void dispose() {
    // Restaurar solo si el handler sigue siendo el nuestro (la app host
    // pudo instalar el suyo encima; en ese caso no lo tocamos).
    if (identical(FlutterError.onError, _nuestroHandler)) {
      FlutterError.onError = _handlerPrevio;
    }
    super.dispose();
  }

  int get _progress {
    switch (_step) {
      case VerificationStep.onboarding:
        return 0;
      case VerificationStep.frontCapture:
        return 1;
      case VerificationStep.backCapture:
        return 2;
      case VerificationStep.selfieInstructions:
      case VerificationStep.selfieCapture:
        return 3;
      case VerificationStep.completed:
        return 4;
    }
  }

  void _start() {
    setState(() => _step = VerificationStep.frontCapture);
  }

  Future<void> _capture(CaptureKind kind) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final path = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder:
              (_) => CameraCaptureScreen(
                kind: kind,
                config: widget.config,
                theme: widget.theme,
              ),
        ),
      );
      if (!mounted) return;
      if (path == null) {
        setState(() => _busy = false);
        return;
      }
      setState(() {
        switch (kind) {
          case CaptureKind.front:
            _frontPath = path;
            _step = VerificationStep.backCapture;
          case CaptureKind.back:
            _backPath = path;
            _step = VerificationStep.selfieInstructions;
          case CaptureKind.selfie:
            _selfiePath = path;
            _step = VerificationStep.completed;
        }
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      widget.onError?.call(error);
    }
  }

  void _finish() {
    if (_frontPath == null || _backPath == null || _selfiePath == null) {
      return;
    }
    widget.onCompleted(
      IdentityVerificationResult(
        front: _file(_frontPath!),
        back: _file(_backPath!),
        selfie: _file(_selfiePath!),
        status: VerificationStatus.pendingBiometricVerification,
        completedAt: DateTime.now(),
      ),
    );
  }

  XFile _file(String path) => XFile(path);

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: widget.onCancelled,
          tooltip: 'Cancelar',
        ),
        title: const Text('Verificación de identidad'),
        centerTitle: true,
        bottom:
            config.showProgressIndicator
                ? PreferredSize(
                  preferredSize: const Size.fromHeight(4),
                  child: LinearProgressIndicator(value: _progress / 4),
                )
                : null,
      ),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: _buildStep(),
        ),
      ),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case VerificationStep.onboarding:
        return InstructionsScreen(
          key: const ValueKey('onboarding'),
          icon: Icons.verified_user_outlined,
          title: widget.config.onboardingTitle,
          description: widget.config.onboardingDescription,
          details: [
            'Fotografía del anverso de tu INE.',
            'Fotografía del reverso de tu INE.',
            'Una selfie para validar tu identidad.',
            widget.config.privacyNotice,
          ],
          buttonLabel: 'Comenzar',
          onContinue:
              (ctx) => setState(() => _step = VerificationStep.frontCapture),
        );
      case VerificationStep.frontCapture:
        return _CaptureStage(
          key: const ValueKey('front'),
          title: 'Anverso de tu INE',
          description: widget.config.frontInstructions,
          icon: Icons.credit_card,
          busy: _busy,
          onCapture: (ctx) => _capture(CaptureKind.front),
        );
      case VerificationStep.backCapture:
        return _CaptureStage(
          key: const ValueKey('back'),
          title: 'Reverso de tu INE',
          description: widget.config.backInstructions,
          icon: Icons.flip,
          busy: _busy,
          onCapture: (ctx) => _capture(CaptureKind.back),
        );
      case VerificationStep.selfieInstructions:
        return InstructionsScreen(
          key: const ValueKey('selfie-instructions'),
          icon: Icons.face_retouching_natural,
          title: 'Prepárate para tu selfie',
          description: widget.config.selfieInstructions,
          details: const [
            'Retira gorras y accesorios que cubran tu rostro.',
            'Evita contraluz y sombras fuertes.',
            'Coloca tu rostro de frente y dentro del óvalo.',
          ],
          buttonLabel: 'Continuar',
          onContinue:
              (ctx) => setState(() => _step = VerificationStep.selfieCapture),
        );
      case VerificationStep.selfieCapture:
        return _CaptureStage(
          key: const ValueKey('selfie'),
          title: 'Toma tu selfie',
          description: 'Coloca tu rostro al centro y mira a la cámara.',
          icon: Icons.face,
          busy: _busy,
          onCapture: (ctx) => _capture(CaptureKind.selfie),
        );
      case VerificationStep.completed:
        return InstructionsScreen(
          key: const ValueKey('completed'),
          icon: Icons.check_circle_outline,
          title: 'Capturas completadas',
          description:
              'Tus imágenes están listas para enviarse a un servicio de verificación biométrica.',
          details: const [
            'La captura no confirma por sí sola que la INE sea auténtica.',
            'La comparación facial y la prueba de vida requieren proveedores configurados.',
          ],
          buttonLabel: 'Finalizar',
          onContinue: (ctx) => _finish(),
        );
    }
  }
}

class _CaptureStage extends StatelessWidget {
  const _CaptureStage({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.onCapture,
    required this.busy,
  });

  final String title;
  final String description;
  final IconData icon;
  final void Function(BuildContext) onCapture;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Spacer(),
          Icon(icon, size: 64, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 20),
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          Text(description, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text(
              'La cámara se abrirá en la siguiente pantalla. '
              'Alinea el documento dentro del marco y revisa la imagen antes de continuar.',
              textAlign: TextAlign.center,
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: busy ? null : () => onCapture(context),
              child: Text(busy ? 'Abriendo cámara…' : 'Abrir cámara'),
            ),
          ),
        ],
      ),
    );
  }
}
