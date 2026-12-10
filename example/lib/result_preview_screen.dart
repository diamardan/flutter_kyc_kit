import 'dart:io';

import 'package:flutter/material.dart';

import 'package:identity_verification_kit/identity_verification_kit.dart';

/// Pantalla de revisión (solo ejemplo) que muestra las imágenes capturadas
/// por el flujo: anverso, reverso y selfie.
///
/// Existe para inspeccionar en dispositivo qué capturó realmente la cámara
/// (encuadre, recorte y contenido). No forma parte de la librería.
class ResultPreviewScreen extends StatelessWidget {
  const ResultPreviewScreen({super.key, required this.result});

  final IdentityVerificationResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Imágenes capturadas')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _tarjeta(context, 'Anverso de la INE', result.front.path),
          _tarjeta(context, 'Reverso de la INE', result.back.path),
          _tarjeta(context, 'Selfie', result.selfie.path),
          const SizedBox(height: 8),
          Text(
            'Estado: ${result.status.name}\n'
            'Capturado: ${result.completedAt}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 80),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
                icon: const Icon(Icons.replay),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Repetir verificación'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjeta(BuildContext context, String titulo, String ruta) {
    final theme = Theme.of(context);
    final file = File(ruta);
    final existe = file.existsSync();

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (!existe)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                color: theme.colorScheme.errorContainer,
                child: Text(
                  'Archivo no encontrado:\n$ruta',
                  style: theme.textTheme.bodySmall,
                ),
              )
            else
              GestureDetector(
                onTap: () => _verImagenCompleta(context, titulo, file),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      file,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Center(
                        child: Icon(Icons.broken_image_outlined, size: 40),
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              ruta,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                fontSize: 10,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (existe)
              Text(
                'Toca la imagen para verla a pantalla completa',
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }

  void _verImagenCompleta(BuildContext context, String titulo, File file) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(titulo,
                  style: Theme.of(dialogContext).textTheme.titleMedium),
            ),
            Flexible(
              child: InteractiveViewer(
                maxScale: 5,
                child: Image.file(file),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Cerrar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
