import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/config/identity_verification_config.dart';
import '../../core/models/capture_progress.dart';
import '../../core/models/selfie_guidance.dart';
import '../../core/models/verification_enums.dart';
import '../../core/services/camera_coordinate_mapper.dart';
import '../../core/services/captured_photo_processor.dart';
import '../../core/services/ine_detector.dart';
import '../../core/theme/identity_verification_theme.dart';
import '../widgets/capture_progress_bar.dart';

/// Pantalla de captura de documento o selfie con detección en tiempo real.
///
/// Integra:
/// - [IneDetector] para análisis de frames (texto INE, rostro).
/// - [CameraCoordinateMapper] como única fuente de transformación de
///   coordenadas entre frame y preview.
/// - Overlay reactivo (ámbar / verde / rojo) según estado de detección.
/// - Captura automática por estabilidad temporal.
/// - Timer de captura manual tras [config.manualCaptureTimeout].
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
  CameraCoordinateMapper? _coordenadas;
  IneDetectionResult? _lastResultVisual;
  Size? _screenSize;
  bool _autoCaptured = false;
  bool _showManualCapture = false;

  /// Estado persistente del progreso lineal de 4 etapas (solo INE).
  /// No se deriva «por frame»: se mantiene mediante latch en
  /// [CaptureProgress.derivar] y solo cambia cuando cambia la validación.
  CaptureProgress _progreso = CaptureProgress.inicial;

  /// Bloqueo: la captura automática se dispara como máximo una vez por
  /// sesión de esta pantalla. Evita invocaciones repetidas durante el stream.
  bool _autoCaptureDisparada = false;

  /// `true` solo cuando `takePicture()` devolvió la ruta correctamente.
  bool _capturaCompletada = false;

  /// `true` cuando el último intento de captura falló. Se limpia al iniciar
  /// un nuevo intento (recuperación controlada).
  bool _capturaError = false;

  /// Estado de la linterna (torch) de la cámara.
  bool _flashOn = false;

  /// `false` cuando el hardware no soporta linterna (p. ej. cámara frontal):
  /// el botón se oculta tras el primer intento fallido.
  bool _flashSoportado = true;

  /// Guía visual de selfie: paso actual según el último frame.
  SelfieGuidanceStep _guiaSelfie = SelfieGuidanceStep.centrar;

  /// Cuenta regresiva de selfie en curso (deadline + timer de refresco).
  Timer? _countdownTimer;
  DateTime? _countdownEndsAt;

  /// Número visible de la cuenta (3 → 2 → 1); `null` sin cuenta activa.
  int? _countdownRestante;

  /// Centro del rostro (preview) al iniciar la cuenta: si se desplaza
  /// más que [_umbralMovimientoCuenta] la cuenta se aborta.
  Offset? _centroRostroAlIniciarCuenta;

  /// Desplazamiento máximo del centro del rostro durante la cuenta,
  /// como fracción del ancho de pantalla.
  static const double _umbralMovimientoCuenta = 0.06;

  /// `true` mientras la pantalla de selfie espera el delay inicial
  /// (2s) antes de comenzar la detección.
  bool _selfieEnEspera = false;
  Timer? _selfieDelayTimer;

  /// `true` durante la pausa de enfoque previa a la captura INE
  /// ("Enfocando, no mueva la cámara").
  bool _enfocando = false;
  Timer? _focusTimer;

  int imageWidth = 0;
  int imageHeight = 0;
  String? sensorOrientationInfo;

  bool get _isSelfie => widget.kind == CaptureKind.selfie;
  bool get _esIne =>
      widget.kind == CaptureKind.front || widget.kind == CaptureKind.back;

  /// Resultado reciente válido (usado para autorizar captura automática).
  /// Puede ser null si el resultado es obsoleto o no existe.
  IneDetectionResult? get _resultadoRecienteValido =>
      _detector?.resultadoRecienteValido;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _detector = IneDetector();
    _detector!.setTipoCaptura(_mapearTipoCapturaInterno(widget.kind));
    // El reverso valida QR + texto, no rostro: etapas con otros nombres.
    if (widget.kind == CaptureKind.back) {
      _progreso = CaptureProgress.inicialReverso;
    }
    // Selfie: delay inicial antes de comenzar la detección (ver
    // _startImageStream). La guía recién corre tras esa espera.
    _selfieEnEspera = _isSelfie;
    _requestPermissionAndInitialize();
    _manualTimeout = Timer(widget.config.manualCaptureTimeout, () {
      if (mounted && !_autoCaptured && !_showManualCapture) {
        setState(() => _showManualCapture = true);
      }
    });
  }

  TipoCaptura _mapearTipoCapturaInterno(CaptureKind k) {
    switch (k) {
      case CaptureKind.selfie:
        return TipoCaptura.selfie;
      case CaptureKind.front:
      case CaptureKind.back:
        return TipoCaptura.ine;
    }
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
      final desired =
          _isSelfie ? CameraLensDirection.front : CameraLensDirection.back;
      final camera = cameras.firstWhere(
        (item) => item.lensDirection == desired,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _initializing = false;
        imageWidth = 0;
        imageHeight = 0;
        sensorOrientationInfo = '${controller.description.sensorOrientation}°';
        // El nuevo controlador arranca con la linterna apagada.
        _flashOn = false;
      });

      // Configurar orientación del sensor en el detector.
      _detector?.setSensorOrientation(controller.description.sensorOrientation);

      // Crear mapeador de coordenadas (se actualizará con dimensiones del frame
      // en cada análisis).
      _actualizarMapeadorCoordenadas(
        frameWidth: controller.value.previewSize?.width ?? 0,
        frameHeight: controller.value.previewSize?.height ?? 0,
      );

      _startImageStream();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'No fue posible iniciar la cámara: $error';
      });
    }
  }

  /// Actualiza el mapeador de coordenadas con las dimensiones del frame actual.
  void _actualizarMapeadorCoordenadas({
    required double frameWidth,
    required double frameHeight,
  }) {
    if (_controller == null) return;

    final sensorOrientation = _controller!.description.sensorOrientation;
    final mlKitRotation = _rotacionMLKit(sensorOrientation);

    _coordenadas = CameraCoordinateMapper(
      frameSize: Size(frameWidth, frameHeight),
      sensorOrientation: sensorOrientation,
      mlKitRotation: mlKitRotation,
      isFrontCamera: _isSelfie,
    );
  }

  InputImageRotation _rotacionMLKit(int sensorOrientation) {
    switch (sensorOrientation % 360) {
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

  void _startImageStream() {
    // Selfie: 2s de espera antes de comenzar la detección, para que el
    // usuario se acomode. Recién después corren los pasos de la guía.
    if (_isSelfie && _selfieEnEspera) {
      _selfieDelayTimer?.cancel();
      _selfieDelayTimer = Timer(const Duration(seconds: 2), () {
        if (!mounted) return;
        setState(() => _selfieEnEspera = false);
        _startImageStream();
      });
      return;
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final detector = _detector;
    if (detector == null) return;

    controller.startImageStream((image) async {
      if (_capturing || _autoCaptured) return;

      // Actualizar dimensiones del frame para el mapeador.
      imageWidth = image.width;
      imageHeight = image.height;

      // Actualizar mapeador con dimensiones reales del frame.
      _actualizarMapeadorCoordenadas(
        frameWidth: image.width.toDouble(),
        frameHeight: image.height.toDouble(),
      );

      // Rectángulo del overlay en coordenadas de pantalla.
      // Usa el tamaño del widget en pantalla, no el tamaño del frame de cámara.
      if (_screenSize == null) {
        // No hay tamaño de pantalla disponible aún; no se puede procesar.
        return;
      }
      final overlayRectPreview = _overlayRectEnPreview(_screenSize!);

      try {
        final result = await detector.detect(
          image: image,
          tipoCaptura: widget.kind,
          overlayRectPreview: overlayRectPreview,
          coordenadas: _coordenadas!,
          previewSize: _screenSize!,
        );
        if (!mounted) return;
        final progresoSiguiente = _derivarProgreso(result);
        // Guía de selfie: clasifica el paso y arranca/aborta la cuenta.
        // Se resuelve antes del setState para publicar todo junto.
        final guia = _isSelfie ? _evaluarGuiaSelfie(result) : _guiaSelfie;
        setState(() {
          _lastResultVisual = result;
          // El progreso solo se reasigna cuando cambia: no hay trabajo
          // adicional «por frame» si la validación no cambió.
          if (progresoSiguiente != _progreso) _progreso = progresoSiguiente;
          if (_isSelfie && guia != _guiaSelfie) _guiaSelfie = guia;
        });
        _tryAutoCapture(result);
      } catch (_) {
        // Ignorar errores de frame individual.
      }
    });
  }

  /// Centro del rostro en coordenadas de preview, o null sin rostro/mapa.
  Offset? _centroRostroEnPreview(IneDetectionResult result) {
    final rostro = result.rostroRect;
    final coordenadas = _coordenadas;
    final screenSize = _screenSize;
    if (rostro == null || coordenadas == null || screenSize == null) {
      return null;
    }
    final rect = coordenadas.mapFrameRectToPreview(
      rostro.boundingBox,
      screenSize,
    );
    return rect.isEmpty ? null : rect.center;
  }

  /// Evalúa el paso de guía de selfie para [result] y gestiona la cuenta
  /// regresiva (arranque al entrar a «no moverse», aborto si se pierde
  /// el paso o el rostro se desplaza). Devuelve el paso actual.
  SelfieGuidanceStep _evaluarGuiaSelfie(IneDetectionResult result) {
    final screenSize = _screenSize;
    final centro = _centroRostroEnPreview(result);
    final centrado =
        centro != null &&
        screenSize != null &&
        _overlayRectParaRecorte(screenSize).contains(centro);

    final paso = SelfieGuidance.pasoActual(
      rostroDetectado: result.rostroDetectado,
      rostroCentrado: centrado,
      yaw: result.rostroYaw,
      pitch: result.rostroPitch,
    );

    // Aborto de la cuenta: paso perdido o desplazamiento del rostro.
    if (_countdownEndsAt != null) {
      final base = _centroRostroAlIniciarCuenta;
      final seMovio =
          base != null &&
          centro != null &&
          screenSize != null &&
          (centro - base).distance > screenSize.width * _umbralMovimientoCuenta;
      if (paso != SelfieGuidanceStep.noMoverse || seMovio || centro == null) {
        _cancelarCuenta();
      }
    }

    // Arranque de la cuenta: paso completo + autoCapture + sin captura.
    if (paso == SelfieGuidanceStep.noMoverse &&
        widget.config.autoCapture &&
        _countdownEndsAt == null &&
        !_capturing &&
        !_autoCaptured &&
        centro != null) {
      _iniciarCuenta(centro);
    }
    return paso;
  }

  /// Inicia la cuenta regresiva de selfie (duración `selfieCountdown`).
  void _iniciarCuenta(Offset centroRostro) {
    final duracion = widget.config.selfieCountdown;
    _centroRostroAlIniciarCuenta = centroRostro;
    _countdownEndsAt = DateTime.now().add(duracion);
    _countdownRestante = duracion.inSeconds;
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(
      const Duration(milliseconds: 200),
      (_) => _tickCuenta(),
    );
  }

  /// Cancela la cuenta sin capturar (paso perdido o desplazamiento).
  void _cancelarCuenta() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _countdownEndsAt = null;
    _countdownRestante = null;
    _centroRostroAlIniciarCuenta = null;
  }

  /// Refresco de la cuenta: actualiza el número visible (3→2→1) y al
  /// vencer captura, solo si la guía sigue en «no moverse» con un
  /// resultado reciente válido.
  void _tickCuenta() {
    final endsAt = _countdownEndsAt;
    if (endsAt == null) return;
    final restante = endsAt.difference(DateTime.now());
    if (restante > Duration.zero) {
      final n = (restante.inMilliseconds / 1000).ceil();
      if (n != _countdownRestante && mounted) {
        setState(() => _countdownRestante = n.clamp(1, 99));
      }
      return;
    }
    final puedeCapturar =
        _guiaSelfie == SelfieGuidanceStep.noMoverse &&
        _resultadoRecienteValido != null;
    _cancelarCuenta();
    if (!mounted) return;
    setState(() {});
    if (puedeCapturar && !_capturing && !_autoCaptured) {
      _takePicture();
    }
  }

  /// Deriva el siguiente estado de progreso a partir de un resultado de
  /// detección. Las etapas completadas se mantienen (latch) y la etapa de
  /// encuadre depende de la estabilidad real (`listoParaCapturar`).
  CaptureProgress _derivarProgreso(IneDetectionResult? result) {
    if (!_esIne) return _progreso;

    // El reverso no tiene rostro: la etapa 1 es «Revisar QRs» y la etapa 2
    // es «Revisar texto» (MRZ / cabecera), así que se reasignan las banderas.
    final esReverso = widget.kind == CaptureKind.back;
    return CaptureProgress.derivar(
      anterior: _progreso,
      textoAcumulado:
          esReverso
              ? (result?.qrAcumulado ?? false)
              : (result?.textoAcumulado ?? false),
      rostroAcumulado:
          esReverso
              ? (result?.textoAcumulado ?? false)
              : (result?.rostroAcumulado ?? false),
      encuadreEstable: result?.listoParaCapturar ?? false,
      capturaEnCurso: _capturing,
      capturaCompletada: _capturaCompletada,
      capturaError: _capturaError,
    );
  }

  /// Recalcula el progreso después de un cambio de estado de captura
  /// (éxito o error) y hace `setState` únicamente si algo cambió.
  void _sincronizarProgreso() {
    if (!_esIne || !mounted) return;
    final siguiente = _derivarProgreso(_lastResultVisual);
    if (siguiente == _progreso) return;
    setState(() => _progreso = siguiente);
  }

  /// Dispara la captura automática cuando el resultado estable lo autoriza.
  ///
  /// (anverso/reverso) y a selfie: el detector ya evalúa por tipo
  /// (`listoParaCapturar` exige estabilidad temporal en los tres).
  ///
  /// Condiciones (todas necesarias):
  /// - `config.autoCapture` habilitado.
  /// - Resultado estable: `result.listoParaCapturar` (tracker de estabilidad).
  /// - No hay captura en curso (`_capturing`) ni captura ya completada.
  /// - La captura automática no se disparó antes en esta sesión
  ///   (`_autoCaptureDisparada` es el bloqueo contra invocaciones repetidas
  ///   del stream de cámara).
  ///
  /// El bloqueo se libera si el intento falla (para permitir reintento
  /// manual), pero la captura automática **no** se vuelve a disparar sola:
  /// el usuario debe reintentar con el botón.
  void _tryAutoCapture(IneDetectionResult result) {
    if (!widget.config.autoCapture) return;
    // Selfie: la captura la dispara la cuenta regresiva de la guía
    // (centrar → mirar al frente → no moverse), no la estabilidad.
    if (_isSelfie) return;
    if (_capturing || _autoCaptured || _autoCaptureDisparada) return;
    if (!result.listoParaCapturar) return;

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    // Bloqueo: una sola invocación por sesión, aunque el stream siga
    // entregando resultados estables.
    _autoCaptureDisparada = true;
    // Pausa de enfoque: se muestra "Enfocando, no mueva la cámara"
    // mientras el AF asienta; al vencer solo se captura si la señal
    // sigue lista (si el usuario se movió, se rearma el bloqueo).
    setState(() => _enfocando = true);
    _focusTimer?.cancel();
    _focusTimer = Timer(widget.config.preCaptureFocusDelay, () {
      if (!mounted) return;
      final sigueListo =
          _resultadoRecienteValido?.listoParaCapturar ??
          _lastResultVisual?.listoParaCapturar ??
          false;
      setState(() => _enfocando = false);
      if (sigueListo) {
        _takePicture();
      } else {
        _autoCaptureDisparada = false;
      }
    });
  }

  /// Calcula el rectángulo del overlay en coordenadas de pantalla (pantalla).
  ///
  /// El overlay es un rectángulo central con proporciones fijas (88% x 56%
  /// del ancho para INE, 68% x 43% para selfie).
  /// Usa el tamaño del widget en pantalla, no el tamaño del frame de cámara.
  Rect _overlayRectEnPreview(Size screenSize) {
    if (_isSelfie) {
      final width = screenSize.width * 0.68;
      final height = screenSize.width * 0.43;
      return Rect.fromCenter(
        center: Offset(screenSize.width / 2, screenSize.height * 0.43),
        width: width,
        height: height,
      );
    } else {
      final width = screenSize.width * 0.88;
      final height = screenSize.width * 0.56;
      return Rect.fromCenter(
        center: Offset(screenSize.width / 2, screenSize.height * 0.45),
        width: width,
        height: height,
      );
    }
  }

  /// Toma la fotografía y devuelve la ruta con `Navigator.pop`.
  ///
  /// El bloqueo [_capturing] evita llamadas concurrentes y capturas
  /// duplicadas. En caso de error se libera el bloqueo, se marca la etapa de
  /// captura como error y se mantiene disponible la captura manual.
  Future<void> _takePicture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _capturing) {
      return;
    }
    // Nuevo intento: recupera la etapa de captura desde «error» a «en curso».
    _capturaError = false;
    setState(() => _capturing = true);
    _sincronizarProgreso();
    try {
      final image = await controller.takePicture();
      // Normaliza a vertical (EXIF a píxeles) y, si está activado,
      // recorta al área del overlay. Nunca lanza: ante un fallo devuelve
      // la ruta original.
      final processedPath = await _procesarFoto(image.path);
      // La captura solo se marca completada cuando la ruta existe.
      _capturaCompletada = true;
      _autoCaptured = true;
      if (!mounted) return;
      _sincronizarProgreso();
      Navigator.of(context).pop(processedPath);
    } catch (error) {
      // Liberar el bloqueo para permitir reintento manual.
      _capturaError = true;
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _error = 'No se pudo tomar la fotografía. Inténtalo nuevamente.';
      });
      _sincronizarProgreso();
    }
  }

  /// Procesa la foto tomada: EXIF a píxeles (siempre vertical) y recorte
  /// al overlay si [IdentityVerificationConfig.autoCropToOverlay].
  ///
  /// El rectángulo de recorte usa la geometría **visual** del painter
  /// (lo que el usuario ve), expresado en fracciones 0..1 de la imagen
  /// corregida vía el mapper inverso. Ante cualquier problema devuelve
  /// la ruta original: procesar nunca pierde la captura.
  Future<String> _procesarFoto(String sourcePath) async {
    Rect? fracciones;
    final coordenadas = _coordenadas;
    final screenSize = _screenSize;
    if (widget.config.autoCropToOverlay &&
        coordenadas != null &&
        screenSize != null) {
      fracciones = coordenadas.fraccionesDesdePreview(
        _overlayRectParaRecorte(screenSize),
        screenSize,
      );
      if (fracciones.isEmpty) {
        fracciones = null;
      } else {
        // Tolerancia fuera del marco visual. En selfie, extra abajo:
        // el óvalo corta barbilla/cuello (ML Kit llega a la barbilla,
        // no al cuello), así que se expande 20% del alto extra abajo.
        final margen = widget.config.autoCropMarginFraction;
        fracciones = CapturedPhotoProcessor.expandir(
          fracciones,
          margenHorizontal: margen,
          margenInferior: _isSelfie ? margen + 0.20 : margen,
        );
      }
    }
    return CapturedPhotoProcessor.procesar(
      sourcePath: sourcePath,
      fraccionesRecorte: fracciones,
      quality: widget.config.imageQuality,
    );
  }

  /// Rectángulo del overlay **visual** (el que pinta
  /// [_CaptureOverlayPainter]) en coordenadas de pantalla.
  ///
  /// Debe coincidir con el painter. Ojo: en selfie el painter usa
  /// 43% del **alto** de la pantalla, mientras el rect de validación
  /// ([_overlayRectEnPreview]) usa 43% del **ancho**; para recortar se
  /// usa el visual, que es lo que el usuario encuadra.
  Rect _overlayRectParaRecorte(Size screenSize) {
    if (_isSelfie) {
      return Rect.fromCenter(
        center: Offset(screenSize.width / 2, screenSize.height * 0.43),
        width: screenSize.width * 0.68,
        height: screenSize.height * 0.43,
      );
    }
    return Rect.fromCenter(
      center: Offset(screenSize.width / 2, screenSize.height * 0.45),
      width: screenSize.width * 0.88,
      height: screenSize.width * 0.56,
    );
  }

  void _onManualCapture() {
    _takePicture();
  }

  /// Enciende/apaga la linterna de la cámara.
  ///
  /// Si el hardware no la soporta, se oculta el botón para no mostrar un
  /// control que no responde.
  Future<void> _toggleFlash() async {
    // La selfie usa cámara frontal: sin linterna ni cambio de cámara.
    if (_isSelfie) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      await controller.setFlashMode(_flashOn ? FlashMode.off : FlashMode.torch);
      if (!mounted) return;
      setState(() => _flashOn = !_flashOn);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _flashSoportado = false;
        _flashOn = false;
      });
    }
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
    _countdownTimer?.cancel();
    _focusTimer?.cancel();
    _selfieDelayTimer?.cancel();
    _detector?.dispose();
    // Sin apagar la linterna aquí: esa llamada asíncrona competía con
    // el cierre del controller (origen del error "used after disposed"
    // de camera 0.11.4). Al liberar la cámara el torch muere solo.
    _controller?.dispose();
    super.dispose();
  }

  /// Color del overlay según estado de detección.
  ///
  /// Usa el resultado reciente válido para decidir el color, no el resultado
  /// visual que puede estar obsoleto durante throttle.
  Color _overlayColor() {
    final result = _resultadoRecienteValido;
    if (result == null) return const Color(0xFFF5A623); // Ámbar inicial
    if (result.listoParaCapturar) return Colors.green;
    if (result.indicadoresPresentes && !result.documentoDentroDelOverlay) {
      return Colors.red;
    }
    return const Color(0xFFF5A623); // Ámbar buscando
  }

  /// Mensaje de estado para mostrar arriba del overlay.
  ///
  /// Es un texto **estable**: no cambia frame a frame. Se deriva primero del
  /// estado de la captura y, si no hay captura en curso, de la guía gruesa
  /// del detector.
  ///
  /// «Listo para capturar» expresa una condición de validación estable; la
  /// fotografía solo se considera tomada cuando la etapa de captura del
  /// progreso está `completed` (aquí se muestra «Fotografía capturada»).
  String _statusMessage() {
    if (_capturaError) {
      return 'No se pudo tomar la fotografía. Reintenta con el botón.';
    }
    if (_capturing) return 'Capturando fotografía…';
    // Pausa de enfoque previa a la captura INE.
    if (_enfocando) return 'Enfocando, no mueva la cámara';
    if (_progreso.captura == CaptureStepState.completed) {
      return 'Fotografía capturada';
    }

    final result = _resultadoRecienteValido ?? _lastResultVisual;
    if (result == null) return 'Iniciando cámara…';
    return result.mensaje;
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    // Insets de la barra de navegación del sistema: sin esto, los botones
    // inferiores quedan ocultos detrás de los botones del sistema Android.
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_isSelfie ? 'Captura de selfie' : 'Captura de INE'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          _screenSize = constraints.biggest;

          if (_initializing) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_error != null && controller == null) {
            return _errorView();
          }
          if (controller == null) {
            return _errorView();
          }

          return Stack(
            fit: StackFit.expand,
            children: [
              CameraPreview(controller),

              // Rectángulo estimado de la credencial (solo si hay detección).
              // Este rectángulo es una estimación por OCR + rostro,
              // no un contorno físico detectado.
              // Solo en modo debug: en producción no se dibuja ninguna
              // bounding box (ni credencial, ni texto, ni rostro).
              if (widget.config.debugDetector &&
                  _lastResultVisual?.documentoRect != null &&
                  _coordenadas != null &&
                  _screenSize != null)
                CustomPaint(
                  painter: _DocumentoRectPainter(
                    documentoRect: _lastResultVisual!.documentoRect!,
                    coordenadas: _coordenadas!,
                  ),
                ),

              // Paths de debug: bloques de texto (cian) y rostro (magenta).
              // Solo en modo debug.
              if (widget.config.debugDetector &&
                  _lastResultVisual != null &&
                  _coordenadas != null &&
                  (_lastResultVisual!.textoBloques.isNotEmpty ||
                      _lastResultVisual!.rostroRect != null))
                CustomPaint(
                  painter: _DebugDetectionPainter(
                    textoBloques: _lastResultVisual!.textoBloques,
                    rostroRect: _lastResultVisual!.rostroRect,
                    coordenadas: _coordenadas!,
                  ),
                ),

              // Overlay principal (marco de alineación).
              CustomPaint(
                painter: _CaptureOverlayPainter(
                  isSelfie: _isSelfie,
                  color: _overlayColor(),
                  outsideColor: widget.config.overlayOutsideColor,
                ),
              ),

              // Mensaje de estado arriba.
              // INE: pill oscura con el mensaje del detector.
              // Selfie: texto NEGRO sobre el fondo claro del overlay
              // (guía por pasos + cuenta regresiva 3→2→1).
              if (_isSelfie)
                Positioned(
                  top: 24,
                  left: 24,
                  right: 24,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _capturing
                            ? 'Capturando fotografía…'
                            : _selfieEnEspera
                            ? 'Preparando la cámara…'
                            : SelfieGuidance.mensajePara(_guiaSelfie),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (_countdownRestante != null && !_capturing) ...[
                        const SizedBox(height: 4),
                        const Text(
                          'Capturando foto en',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '$_countdownRestante',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              else
                Positioned(
                  top: 24,
                  left: 24,
                  right: _flashSoportado ? 64 : 24,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _statusMessage(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),

              // Toggle de linterna (solo INE; selfie va sin linterna).
              if (!_isSelfie && _flashSoportado)
                Positioned(
                  top: 6,
                  right: 10,
                  child: IconButton(
                    onPressed: _toggleFlash,
                    tooltip: _flashOn ? 'Apagar linterna' : 'Encender linterna',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.35),
                      foregroundColor: _flashOn ? Colors.amber : Colors.white,
                    ),
                    icon: Icon(
                      _flashOn ? Icons.flash_on : Icons.flash_off,
                      size: 24,
                    ),
                  ),
                ),

              // Progreso lineal persistente de 4 etapas (solo INE).
              // Oculto por defecto: se muestra con
              // `config.showCaptureProgressBar`.
              // Estado derivado del flujo de captura, no por frame.
              if (_esIne && widget.config.showCaptureProgressBar)
                Positioned(
                  top: 56,
                  left: 24,
                  right: 24,
                  child: CaptureProgressBar(progress: _progreso),
                ),

              // Aviso y botón de captura manual tras el timeout.
              if (_showManualCapture && !_autoCaptured)
                Positioned(
                  bottom: 110 + bottomInset,
                  left: 20,
                  right: 20,
                  child: Text(
                    _isSelfie
                        ? 'No se detectó tu rostro automáticamente'
                        : 'No se detectó la credencial automáticamente',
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
                  bottom: 56 + bottomInset,
                  left: 24,
                  right: 24,
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _capturing ? null : _onManualCapture,
                      icon: const Icon(Icons.camera_alt),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Tomar foto manualmente'),
                      ),
                    ),
                  ),
                ),

              // Botón de captura normal (oculto si ya se mostró el manual).
              if (!_showManualCapture && !_autoCaptured)
                Positioned(
                  bottom: 28 + bottomInset,
                  left: 24,
                  right: 24,
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _capturing ? null : _takePicture,
                      icon: const Icon(Icons.camera_alt),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _capturing
                              ? 'Capturando…'
                              : _isSelfie
                              ? 'Mantener posición y capturar'
                              : 'Tomar fotografía',
                        ),
                      ),
                    ),
                  ),
                ),

              // Overlay de debug (solo modo debug).
              if (widget.config.debugDetector && _lastResultVisual != null)
                _buildDebugOverlay(),
            ],
          );
        },
      ),
    );
  }

  /// Panel de debug compacto (solo modo debug).
  ///
  /// Una sola lista con lo que sirve para diagnosticar en dispositivo:
  /// reglas de decisión, QR, acumulados, estabilidad y tiempos de frame.
  /// Todo lo demás (contadores de frames, breakdown de ms, coords) se omitió
  /// a propósito para que quepa en pantalla.
  Widget _buildDebugOverlay() {
    final result = _lastResultVisual!;
    final detector = _detector;
    final tipoStr =
        _esIne
            ? (widget.kind == CaptureKind.back ? "INE reverso" : "INE anverso")
            : "Selfie";
    final estilo = const TextStyle(color: Colors.white, fontSize: 10);
    return Positioned(
      top: 130,
      left: 12,
      right: 12,
      child: Container(
        padding: const EdgeInsets.all(8),
        color: Colors.black.withValues(alpha: 0.7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'DEBUG',
              style: TextStyle(
                color: Colors.yellow,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text('tipo: $tipoStr', style: estilo),
            // Reverso: la regla que decide la captura.
            Text(
              'QR: total=${result.qrDetectados} grandes=${result.qrGrandes} '
              'acum=${result.qrAcumulado} (${result.qrMs}ms)',
              style: const TextStyle(color: Colors.orange, fontSize: 10),
            ),
            if (result.qrRects.isNotEmpty)
              Text(
                'qrRects: ${result.qrRects.map((r) => '(${r.left.toStringAsFixed(0)},${r.top.toStringAsFixed(0)},${r.width.toStringAsFixed(0)}x${r.height.toStringAsFixed(0)})').join(' ')}',
                style: const TextStyle(color: Colors.orange, fontSize: 9),
              ),
            if (result.documentoRect != null)
              Text(
                'docRect: ${result.documentoRect!.width.toStringAsFixed(0)}'
                'x${result.documentoRect!.height.toStringAsFixed(0)}',
                style: const TextStyle(color: Colors.white, fontSize: 9),
              ),
            Text(
              'acum: txt=${result.textoAcumulado} '
              '(${detector?.msDesdeUltimoTextoDetectado ?? -1}ms) '
              'rostro=${result.rostroAcumulado}',
              style: estilo,
            ),
            Text(
              'dentro=${result.documentoDentroDelOverlay} '
              'listo=${result.listoParaCapturar} '
              'inst=${detector?.ultimoListoInstantaneo ?? false}',
              style: estilo,
            ),
            if (_isSelfie)
              Text(
                'guia=$_guiaSelfie cuenta=$_countdownRestante '
                'yaw=${result.rostroYaw?.toStringAsFixed(1)} '
                'pitch=${result.rostroPitch?.toStringAsFixed(1)}',
                style: const TextStyle(color: Colors.pinkAccent, fontSize: 10),
              ),
            // Estabilidad: por qué se reinició la ventana.
            if (detector != null)
              Text(
                'estab=${detector.tiempoAcumuladoEstabilidadMs}'
                '/${detector.tiempoRequeridoEstabilidadMs}ms '
                'motivo=${detector.motivoUltimoReinicio ?? "ninguno"} '
                'reinicios=no=${detector.reiniciosPorNoListo} '
                'obso=${detector.reiniciosPorObsoleto} '
                'int=${detector.reiniciosPorIntervalo}',
                style: estilo,
              ),
            Text(
              'proc=${result.procesamientoMs}ms fps='
              '${result.analisisFps.toStringAsFixed(1)} '
              'ocr=${result.ocrMs}ms',
              style: estilo,
            ),
            Text(
              'ocr: "${result.textoReconocido}"',
              style: const TextStyle(color: Colors.cyan, fontSize: 9),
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
          const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 48),
          const SizedBox(height: 16),
          Text(
            _error ?? 'Cámara no disponible',
            style: const TextStyle(color: Colors.white),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              setState(() {
                _error = null;
                _initializing = true;
              });
              _initialize();
            },
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Reintentar'),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Overlay principal (marco de alineación). Se dibuja siempre.
class _CaptureOverlayPainter extends CustomPainter {
  _CaptureOverlayPainter({
    required this.isSelfie,
    required this.color,
    required this.outsideColor,
  });

  final bool isSelfie;
  final Color color;

  /// Fondo de la zona fuera del marco (configurable; blanco por defecto).
  final Color outsideColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect =
        isSelfie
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
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3;
    canvas.drawRRect(rrect, paint);
    final shade = Paint()..color = outsideColor;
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
      oldDelegate.isSelfie != isSelfie ||
      oldDelegate.color != color ||
      oldDelegate.outsideColor != outsideColor;
}

/// Dibuja el rectángulo estimado de la credencial detectada sobre el preview.
///
/// Solo se activa en modo debug (`config.debugDetector`).
///
/// Este pintor recibe el [documentoRect] en coordenadas del frame y usa el
/// [CameraCoordinateMapper] para transformarlo a coordenadas de pantalla.
/// Es la ÚNICA fuente de transformación de coordenadas para este rectángulo.
class _DocumentoRectPainter extends CustomPainter {
  _DocumentoRectPainter({
    required this.documentoRect,
    required this.coordenadas,
  });

  /// Rectángulo estimado de la credencial en coordenadas del frame (imagen
  /// corregida por ML Kit, retrato).
  final Rect documentoRect;

  /// Mapeador de coordenadas (única fuente de transformación).
  final CameraCoordinateMapper coordenadas;

  @override
  void paint(Canvas canvas, Size size) {
    // Mapear el rectángulo del frame a coordenadas de preview usando el mapeador único,
    // pasando el tamaño real del widget obtenido durante el layout.
    final rectPreview = coordenadas.mapFrameRectToPreview(documentoRect, size);

    // Dibujar borde grueso del rectángulo de la credencial.
    final bordePaint =
        Paint()
          ..color = Colors.white.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4;
    canvas.drawRect(rectPreview, bordePaint);

    // Dibujar esquinas resaltadas (L en cada esquina).
    const esquinaSize = 24.0;
    final esquinaPaint =
        Paint()
          ..color = Colors.greenAccent.withValues(alpha: 1.0)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6;

    // Esquina superior izquierda
    canvas.drawLine(
      Offset(rectPreview.left, rectPreview.top),
      Offset(rectPreview.left + esquinaSize, rectPreview.top),
      esquinaPaint,
    );
    canvas.drawLine(
      Offset(rectPreview.left, rectPreview.top),
      Offset(rectPreview.left, rectPreview.top + esquinaSize),
      esquinaPaint,
    );

    // Esquina superior derecha
    canvas.drawLine(
      Offset(rectPreview.right, rectPreview.top),
      Offset(rectPreview.right - esquinaSize, rectPreview.top),
      esquinaPaint,
    );
    canvas.drawLine(
      Offset(rectPreview.right, rectPreview.top),
      Offset(rectPreview.right, rectPreview.top + esquinaSize),
      esquinaPaint,
    );

    // Esquina inferior izquierda
    canvas.drawLine(
      Offset(rectPreview.left, rectPreview.bottom),
      Offset(rectPreview.left + esquinaSize, rectPreview.bottom),
      esquinaPaint,
    );
    canvas.drawLine(
      Offset(rectPreview.left, rectPreview.bottom),
      Offset(rectPreview.left, rectPreview.bottom - esquinaSize),
      esquinaPaint,
    );

    // Esquina inferior derecha
    canvas.drawLine(
      Offset(rectPreview.right, rectPreview.bottom),
      Offset(rectPreview.right - esquinaSize, rectPreview.bottom),
      esquinaPaint,
    );
    canvas.drawLine(
      Offset(rectPreview.right, rectPreview.bottom),
      Offset(rectPreview.right, rectPreview.bottom - esquinaSize),
      esquinaPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _DocumentoRectPainter oldDelegate) =>
      oldDelegate.documentoRect != documentoRect;
}

/// Painter de debug que dibuja los paths individuales del rostro y de cada
/// bloque de texto detectado, en coordenadas de preview.
///
/// Solo se activa en modo debug (debugDetector).
class _DebugDetectionPainter extends CustomPainter {
  _DebugDetectionPainter({
    required this.textoBloques,
    required this.rostroRect,
    required this.coordenadas,
  });

  /// Bloques de texto detectados por ML Kit (bounding boxes en frame).
  final List<TextBlock> textoBloques;

  /// Rostro detectado por ML Kit (bounding box en frame).
  final Face? rostroRect;

  /// Mapeador de coordenadas (única fuente de transformación).
  final CameraCoordinateMapper coordenadas;

  @override
  void paint(Canvas canvas, Size size) {
    // Dibujar cada bloque de texto en cian.
    final textoPaint =
        Paint()
          ..color = Colors.cyanAccent.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;

    for (final block in textoBloques) {
      final rectPreview = coordenadas.mapFrameRectToPreview(
        block.boundingBox,
        size,
      );
      canvas.drawRect(rectPreview, textoPaint);
    }

    // Dibujar el rostro en magenta.
    if (rostroRect != null) {
      final rostroPaint =
          Paint()
            ..color = Colors.pinkAccent.withValues(alpha: 0.9)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3;
      final rectPreview = coordenadas.mapFrameRectToPreview(
        rostroRect!.boundingBox,
        size,
      );
      canvas.drawRect(rectPreview, rostroPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DebugDetectionPainter oldDelegate) =>
      oldDelegate.textoBloques != textoBloques ||
      oldDelegate.rostroRect != rostroRect;
}
