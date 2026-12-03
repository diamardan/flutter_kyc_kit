import 'package:flutter/material.dart';
import 'package:identity_verification_kit/identity_verification_kit.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Identity Kit Example',
        theme: ThemeData(useMaterial3: true),
        home: Scaffold(
          appBar: AppBar(title: const Text('Identity Kit')),
          body: Center(
            child: Builder(
              builder: (context) => FilledButton(
                child: const Text('Iniciar verificación'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        body: IdentityVerificationFlow(
                          config: const IdentityVerificationConfig(
                        debugDetector: true,
                      ),
                          theme: const IdentityVerificationTheme(
                            primaryColor: Color(0xFFF5C600),
                            foregroundColor: Colors.black,
                          ),
                          onCompleted: (result) {
                            debugPrint('Capturas recibidas: ${result.completedAt}');
                            Navigator.of(context).pop();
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
