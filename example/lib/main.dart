import 'package:flutter/material.dart';
import 'package:identity_verification_kit/identity_verification_kit.dart';

import 'result_preview_screen.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Identity Kit Example',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true),
    home: Scaffold(
      appBar: AppBar(title: const Text('Identity Kit')),
      body: Center(
        child: Builder(
          builder:
              (context) => FilledButton(
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Iniciar verificación'),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder:
                          (_) => Scaffold(
                            body: IdentityVerificationFlow(
                              config: const IdentityVerificationConfig(
                                // Producción: sin debug ni barra de pasos.
                                autoCapture: true,
                                autoCropToOverlay: true,
                              ),
                              theme: const IdentityVerificationTheme(
                                primaryColor: Color(0xFFF5C600),
                                foregroundColor: Colors.black,
                              ),
                              onCompleted: (result) {
                                debugPrint(
                                  'Capturas recibidas: ${result.completedAt}',
                                );
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder:
                                        (_) =>
                                            ResultPreviewScreen(result: result),
                                  ),
                                );
                              },
                              onCancelled: () => Navigator.of(context).pop(),
                            ),
                          ),
                    ),
                  );
                },
              ),
        ),
      ),
    ),
  );
}
