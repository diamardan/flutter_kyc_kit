import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/identity_verification_config.dart';
import '../../core/models/identity_verification_result.dart';
import '../../core/models/verification_enums.dart';
import '../../core/theme/identity_verification_theme.dart';
import '../screens/camera_capture_screen.dart';
import '../screens/instructions_screen.dart';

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
  String? _frontPath;
  String? _backPath;
  String? _selfiePath;
  bool _busy = false;

  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = GoRouter(
      routes: [
        ShellRoute(
          builder: (context, state, child) {
            return Scaffold(
              appBar: AppBar(
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: widget.onCancelled,
                  tooltip: 'Cancelar',
                ),
                title: const Text('Verificación de identidad'),
                centerTitle: true,
                bottom: widget.config.showProgressIndicator
                    ? PreferredSize(
                        preferredSize: const Size.fromHeight(4),
                        child: LinearProgressIndicator(
                          value: _progress(state.matchedLocation) / 4,
                        ),
                      )
                    : null,
              ),
              body: SafeArea(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: child,
                ),
              ),
            );
          },
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => _buildOnboarding(context),
            ),
            GoRoute(
              path: '/front',
              builder: (context, state) => _buildFrontCapture(context),
            ),
            GoRoute(
              path: '/camera/:kind',
              builder: (context, state) {
                final kind = _parseKind(state.pathParameters['kind']!);
                return CameraCaptureScreen(
                  kind: kind,
                  config: widget.config,
                  theme: widget.theme,
                );
              },
            ),
            GoRoute(
              path: '/back',
              builder: (context, state) => _buildBackCapture(context),
            ),
            GoRoute(
              path: '/selfie-instructions',
              builder: (context, state) => _buildSelfieInstructions(context),
            ),
            GoRoute(
              path: '/selfie',
              builder: (context, state) => _buildSelfieCapture(context),
            ),
            GoRoute(
              path: '/completed',
              builder: (context, state) => _buildCompleted(context),
            ),
          ],
        ),
      ],
    );
  }

  CaptureKind _parseKind(String kind) {
    switch (kind) {
      case 'front':
        return CaptureKind.front;
      case 'back':
        return CaptureKind.back;
      case 'selfie':
        return CaptureKind.selfie;
      default:
        return CaptureKind.front;
    }
  }

  int _progress(String location) {
    switch (location) {
      case '/':
        return 0;
      case '/front':
        return 1;
      case '/back':
        return 2;
      case '/selfie-instructions':
      case '/selfie':
        return 3;
      case '/completed':
        return 4;
      default:
        return 0;
    }
  }

  Future<void> _capture(BuildContext context, CaptureKind kind) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final path = await context.push<String>('/camera/${kind.name}');
      if (!mounted) return;
      if (path == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      switch (kind) {
        case CaptureKind.front:
          _frontPath = path;
          context.pushReplacement('/back');
        case CaptureKind.back:
          _backPath = path;
          context.pushReplacement('/selfie-instructions');
        case CaptureKind.selfie:
          _selfiePath = path;
          context.pushReplacement('/completed');
      }
      if (mounted) setState(() => _busy = false);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      widget.onError?.call(error);
    }
  }

  void _finish(BuildContext context) {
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
    context.pop();
  }

  XFile _file(String path) => XFile(path);

  Widget _buildOnboarding(BuildContext context) {
    final config = widget.config;
    return InstructionsScreen(
      key: const ValueKey('onboarding'),
      icon: Icons.verified_user_outlined,
      title: config.onboardingTitle,
      description: config.onboardingDescription,
      details: [
        'Fotografía del anverso de tu INE.',
        'Fotografía del reverso de tu INE.',
        'Una selfie para validar tu identidad.',
        config.privacyNotice,
      ],
      buttonLabel: 'Comenzar',
      onContinue: (ctx) => ctx.push('/front'),
    );
  }

  Widget _buildFrontCapture(BuildContext context) {
    return _CaptureStage(
      key: const ValueKey('front'),
      title: 'Anverso de tu INE',
      description: widget.config.frontInstructions,
      icon: Icons.credit_card,
      busy: _busy,
      onCapture: (ctx) => _capture(ctx, CaptureKind.front),
    );
  }

  Widget _buildBackCapture(BuildContext context) {
    return _CaptureStage(
      key: const ValueKey('back'),
      title: 'Reverso de tu INE',
      description: widget.config.backInstructions,
      icon: Icons.flip,
      busy: _busy,
      onCapture: (ctx) => _capture(ctx, CaptureKind.back),
    );
  }

  Widget _buildSelfieInstructions(BuildContext context) {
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
      onContinue: (ctx) => ctx.push('/selfie'),
    );
  }

  Widget _buildSelfieCapture(BuildContext context) {
    return _CaptureStage(
      key: const ValueKey('selfie'),
      title: 'Toma tu selfie',
      description: 'Coloca tu rostro al centro y mira a la cámara.',
      icon: Icons.face,
      busy: _busy,
      onCapture: (ctx) => _capture(ctx, CaptureKind.selfie),
    );
  }

  Widget _buildCompleted(BuildContext context) {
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
      onContinue: _finish,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Router(
      routerDelegate: _router.routerDelegate,
      backButtonDispatcher: RootBackButtonDispatcher(),
    );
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
