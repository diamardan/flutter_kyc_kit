import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:identity_verification_kit/src/core/models/capture_progress.dart';
import 'package:identity_verification_kit/src/features/widgets/capture_progress_bar.dart';

void main() {
  Widget wrap(CaptureProgress progress) => MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.black,
          body: Center(child: CaptureProgressBar(progress: progress)),
        ),
      );

  testWidgets('renderiza las 4 etapas con sus nombres', (tester) async {
    await tester.pumpWidget(wrap(CaptureProgress.inicial));

    expect(find.text('Revisar texto'), findsOneWidget);
    expect(find.text('Revisar rostro'), findsOneWidget);
    expect(find.text('Revisar encuadre'), findsOneWidget);
    expect(find.text('Capturar foto'), findsOneWidget);
    expect(find.text('Etapa actual: Revisar texto'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('muestra check en cada etapa completada', (tester) async {
    const progress = CaptureProgress(
      texto: CaptureStepState.completed,
      rostro: CaptureStepState.completed,
      encuadre: CaptureStepState.active,
      captura: CaptureStepState.pending,
    );
    await tester.pumpWidget(wrap(progress));

    expect(find.byIcon(Icons.check), findsNWidgets(2));
    expect(find.text('Etapa actual: Capturar foto'), findsNothing);
    expect(find.text('Etapa actual: Revisar encuadre'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('muestra el error de captura con mensaje comprensible',
      (tester) async {
    const progress = CaptureProgress(
      texto: CaptureStepState.completed,
      rostro: CaptureStepState.completed,
      encuadre: CaptureStepState.completed,
      captura: CaptureStepState.error,
    );
    await tester.pumpWidget(wrap(progress));

    expect(find.byIcon(Icons.priority_high), findsOneWidget);
    expect(
      find.text('No se pudo tomar la fotografía. Reintenta con el botón.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('indica la fotografía capturada solo al completar las 4',
      (tester) async {
    await tester.pumpWidget(wrap(CaptureProgress.inicial));
    expect(find.text('Fotografía capturada'), findsNothing);

    await tester.pumpWidget(wrap(_todasCompletadas));
    expect(find.byIcon(Icons.check), findsNWidgets(4));
    expect(find.text('Fotografía capturada'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

const _todasCompletadas = CaptureProgress(
  texto: CaptureStepState.completed,
  rostro: CaptureStepState.completed,
  encuadre: CaptureStepState.completed,
  captura: CaptureStepState.completed,
);
