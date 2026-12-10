import 'package:flutter/material.dart';

import '../../core/models/capture_progress.dart';

/// Barra lineal de progreso de captura con 4 etapas.
///
/// **Widget puramente visual**: no lee la cámara, no usa temporizadores y no
/// calcula validación. Solo recibe un [CaptureProgress] ya derivado desde el
/// estado del flujo y lo pinta.
///
/// Estados diferenciados por color e ícono:
/// - [CaptureStepState.completed]: verde con check.
/// - [CaptureStepState.active]: ámbar con el número de etapa.
/// - [CaptureStepState.pending]: gris tenue con el número de etapa.
/// - [CaptureStepState.error]: rojo con `!`.
class CaptureProgressBar extends StatelessWidget {
  const CaptureProgressBar({super.key, required this.progress});

  final CaptureProgress progress;

  static const Color completado = Color(0xFF43A047);
  static const Color activo = Color(0xFFF5A623);
  static const Color pendiente = Color(0xFF9E9E9E);
  static const Color error = Color(0xFFE53935);
  static const Color lineaInactiva = Color(0x33FFFFFF);

  static Color colorDe(CaptureStepState estado) => switch (estado) {
        CaptureStepState.completed => completado,
        CaptureStepState.active => activo,
        CaptureStepState.error => error,
        CaptureStepState.pending => pendiente,
      };

  /// Texto bajo la barra: describe la etapa actual sin cambiar por frame.
  String get mensaje => switch (progress.captura) {
        CaptureStepState.error =>
          'No se pudo tomar la fotografía. Reintenta con el botón.',
        _ when progress.todasCompletadas => 'Fotografía capturada',
        _ => 'Etapa actual: ${progress.nombreEtapaActual ?? ''}',
      };

  @override
  Widget build(BuildContext context) {
    final pasos = progress.pasos;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < pasos.length; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                child: _EtapaWidget(
                  paso: pasos[i],
                  index: i,
                  colorIzquierdo: i > 0
                      ? _lineaDe(pasos[i - 1])
                      : null,
                  colorDerecho: i < pasos.length - 1
                      ? _lineaDe(pasos[i])
                      : null,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          mensaje,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            shadows: [Shadow(blurRadius: 6)],
          ),
        ),
      ],
    );
  }

  /// Una línea se pinta con el color de la etapa solo cuando esa etapa ya
  /// está completada; así el relleno lineal avanza con el progreso.
  static Color _lineaDe(CaptureStep paso) => paso.estado == CaptureStepState.completed
      ? completado
      : lineaInactiva;
}

class _EtapaWidget extends StatelessWidget {
  const _EtapaWidget({
    required this.paso,
    required this.index,
    required this.colorIzquierdo,
    required this.colorDerecho,
  });

  final CaptureStep paso;
  final int index;
  final Color? colorIzquierdo;
  final Color? colorDerecho;

  @override
  Widget build(BuildContext context) {
    final estado = paso.estado;
    final color = CaptureProgressBar.colorDe(estado);
    final esCompletado = estado == CaptureStepState.completed;
    final esError = estado == CaptureStepState.error;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (colorIzquierdo != null)
              Expanded(
                child: Container(
                  height: 3,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(
                    color: colorIzquierdo,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: esCompletado || esError ? color : Colors.transparent,
                border: Border.all(color: color, width: 2),
              ),
              child: esCompletado
                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                  : esError
                      ? const Icon(Icons.priority_high,
                          size: 16, color: Colors.white)
                      : Text(
                          '${index + 1}',
                          style: TextStyle(
                            color: color,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
            ),
            if (colorDerecho != null)
              Expanded(
                child: Container(
                  height: 3,
                  margin: const EdgeInsets.only(left: 4),
                  decoration: BoxDecoration(
                    color: colorDerecho,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        // FittedBox evita que el texto de la etapa se desborde en pantallas
        // angostas.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            paso.nombre,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: esCompletado || esError ? Colors.white : Colors.white70,
              fontSize: 10,
              fontWeight: estado == CaptureStepState.active
                  ? FontWeight.w700
                  : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
