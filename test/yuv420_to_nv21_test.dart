import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import '../lib/src/core/services/ine_detector.dart';

void main() {
  group('convertYuv420ToNv21 — conversión YUV_420_888 a NV21', () {
    test('bytesPerPixel = 1, dimensiones pares, strides contiguos', () {
      final width = 4;
      final height = 4;
      final uvWidth = 2;
      final uvHeight = 2;

      // Plano Y: 4x4 = 16 bytes, valores 10-25
      final yBytes = Uint8List.fromList(
        List.generate(16, (i) => 10 + i),
      );
      // Plano U: 2x2 = 4 bytes, valores 100-103
      final uBytes = Uint8List.fromList([100, 101, 102, 103]);
      // Plano V: 2x2 = 4 bytes, valores 200-203
      final vBytes = Uint8List.fromList([200, 201, 202, 203]);

      final nv21 = IneDetector.convertYuv420ToNv21(
        yBytes: yBytes,
        yBytesPerRow: 4,
        yBytesPerPixel: 1,
        uBytes: uBytes,
        uBytesPerRow: 2,
        uBytesPerPixel: 1,
        vBytes: vBytes,
        vBytesPerRow: 2,
        vBytesPerPixel: 1,
        width: width,
        height: height,
      );

      // NV21: Y (16 bytes) + UV (2*2*2 = 8 bytes) = 24 bytes
      expect(nv21, isNotNull);
      expect(nv21!.length, 24);

      // Verificar plano Y (primeros 16 bytes)
      for (var i = 0; i < 16; i++) {
        expect(nv21[i], 10 + i);
      }

      // Verificar plano UV (últimos 8 bytes, orden VU)
      // fila 0: V[0]=200, U[0]=100, V[1]=201, U[1]=101
      // fila 1: V[2]=202, U[2]=102, V[3]=203, U[3]=103
      expect(nv21[16], 200);
      expect(nv21[17], 100);
      expect(nv21[18], 201);
      expect(nv21[19], 101);
      expect(nv21[20], 202);
      expect(nv21[21], 102);
      expect(nv21[22], 203);
      expect(nv21[23], 103);
    });

    test('bytesPerPixel = 2 en planos cromáticos, strides diferentes', () {
      final width = 4;
      final height = 4;
      final uvWidth = 2;
      final uvHeight = 2;

      // Plano Y: 4x4, bpp=1, stride=4
      final yBytes = Uint8List.fromList(
        List.generate(16, (i) => 10 + i),
      );
      // Plano U: 2x2, bpp=2, stride=4 (cada píxel ocupa 2 bytes)
      // u[0]=100,u[1]=101 en fila 0; u[2]=102,u[3]=103 en fila 1
      final uBytes = Uint8List.fromList([100, 0, 101, 0, 102, 0, 103, 0]);
      // Plano V: 2x2, bpp=2, stride=4
      final vBytes = Uint8List.fromList([200, 0, 201, 0, 202, 0, 203, 0]);

      final nv21 = IneDetector.convertYuv420ToNv21(
        yBytes: yBytes,
        yBytesPerRow: 4,
        yBytesPerPixel: 1,
        uBytes: uBytes,
        uBytesPerRow: 4,
        uBytesPerPixel: 2,
        vBytes: vBytes,
        vBytesPerRow: 4,
        vBytesPerPixel: 2,
        width: width,
        height: height,
      );

      expect(nv21, isNotNull);
      expect(nv21!.length, 24);

      // Verificar plano Y
      for (var i = 0; i < 16; i++) {
        expect(nv21[i], 10 + i);
      }

      // Verificar UV con bpp=2: índice = rowOffset + x*2
      // fila 0: V[0]=uBytes[0]=200, U[0]=uBytes[0]=100... espera, V y U son buffers separados
      // vBuffer[0]=200, uBuffer[0]=100 → nv21[16]=200, nv21[17]=100
      expect(nv21[16], 200);
      expect(nv21[17], 100);
      expect(nv21[18], 201);
      expect(nv21[19], 101);
    });

    test('bytesPerRow con padding en plano Y', () {
      final width = 2;
      final height = 2;
      final uvWidth = 1;
      final uvHeight = 1;

      // Plano Y: stride de 4 (padding de 2 bytes al final de cada fila)
      // fila 0: [10, 11, _, _], fila 1: [12, 13, _, _]
      final yBytes = Uint8List.fromList([10, 11, 99, 99, 12, 13, 99, 99]);
      final uBytes = Uint8List.fromList([100]);
      final vBytes = Uint8List.fromList([200]);

      final nv21 = IneDetector.convertYuv420ToNv21(
        yBytes: yBytes,
        yBytesPerRow: 4,
        yBytesPerPixel: 1,
        uBytes: uBytes,
        uBytesPerRow: 1,
        uBytesPerPixel: 1,
        vBytes: vBytes,
        vBytesPerRow: 1,
        vBytesPerPixel: 1,
        width: width,
        height: height,
      );

      expect(nv21, isNotNull);
      // NV21 para 2x2: Y=4 bytes + UV=1*1*2=2 bytes = 6 bytes total
      expect(nv21!.length, 6);

      // Verificar Y ignora padding: [10, 11, 12, 13]
      expect(nv21[0], 10);
      expect(nv21[1], 11);
      expect(nv21[2], 12);
      expect(nv21[3], 13);

      // Verificar UV: V[0]=200, U[0]=100
      expect(nv21[4], 200);
      expect(nv21[5], 100);
    });

    test('dimensiones impares: 3x3', () {
      final width = 3;
      final height = 3;
      final uvWidth = 2; // (3+1)~/2 = 2
      final uvHeight = 2; // (3+1)~/2 = 2

      final yBytes = Uint8List.fromList(List.generate(9, (i) => i + 1));
      final uBytes = Uint8List.fromList(List.generate(4, (i) => 100 + i));
      final vBytes = Uint8List.fromList(List.generate(4, (i) => 200 + i));

      final nv21 = IneDetector.convertYuv420ToNv21(
        yBytes: yBytes,
        yBytesPerRow: 3,
        yBytesPerPixel: 1,
        uBytes: uBytes,
        uBytesPerRow: 2,
        uBytesPerPixel: 1,
        vBytes: vBytes,
        vBytesPerRow: 2,
        vBytesPerPixel: 1,
        width: width,
        height: height,
      );

      expect(nv21, isNotNull);
      // Y: 3*3=9, UV: 2*2*2=8, total 17
      expect(nv21!.length, 17);

      // Verificar Y
      for (var i = 0; i < 9; i++) {
        expect(nv21[i], i + 1);
      }

      // Verificar UV (orden VU)
      expect(nv21[9], 200);
      expect(nv21[10], 100);
      expect(nv21[11], 201);
      expect(nv21[12], 101);
      expect(nv21[13], 202);
      expect(nv21[14], 102);
      expect(nv21[15], 203);
      expect(nv21[16], 103);
    });

    test('bytesPerPixel nulo en Y retorna null', () {
      final nv21 = IneDetector.convertYuv420ToNv21(
        yBytes: Uint8List(4),
        yBytesPerRow: 2,
        yBytesPerPixel: null,
        uBytes: Uint8List(1),
        uBytesPerRow: 1,
        uBytesPerPixel: 1,
        vBytes: Uint8List(1),
        vBytesPerRow: 1,
        vBytesPerPixel: 1,
        width: 2,
        height: 2,
      );
      expect(nv21, isNull);
    });

    test('bytesPerPixel cero en U retorna null', () {
      final nv21 = IneDetector.convertYuv420ToNv21(
        yBytes: Uint8List(4),
        yBytesPerRow: 2,
        yBytesPerPixel: 1,
        uBytes: Uint8List(1),
        uBytesPerRow: 1,
        uBytesPerPixel: 0,
        vBytes: Uint8List(1),
        vBytesPerRow: 1,
        vBytesPerPixel: 1,
        width: 2,
        height: 2,
      );
      expect(nv21, isNull);
    });

    test('buffer Y insuficiente retorna null', () {
      final nv21 = IneDetector.convertYuv420ToNv21(
        yBytes: Uint8List(2), // solo 2 bytes, se necesitan 4 (2x2 con stride 2)
        yBytesPerRow: 2,
        yBytesPerPixel: 1,
        uBytes: Uint8List(1),
        uBytesPerRow: 1,
        uBytesPerPixel: 1,
        vBytes: Uint8List(1),
        vBytesPerRow: 1,
        vBytesPerPixel: 1,
        width: 2,
        height: 2,
      );
      expect(nv21, isNull);
    });

    test('buffer U insuficiente retorna null', () {
      final nv21 = IneDetector.convertYuv420ToNv21(
        yBytes: Uint8List(4),
        yBytesPerRow: 2,
        yBytesPerPixel: 1,
        uBytes: Uint8List(0), // vacío
        uBytesPerRow: 1,
        uBytesPerPixel: 1,
        vBytes: Uint8List(1),
        vBytesPerRow: 1,
        vBytesPerPixel: 1,
        width: 2,
        height: 2,
      );
      expect(nv21, isNull);
    });
  });
}
