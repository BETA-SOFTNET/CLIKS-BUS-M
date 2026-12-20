import 'dart:async';

import 'package:clicks_business_frontend/features/billing/widgets/pos_barcode_scanner_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class _TestCamera extends MobileScannerPlatform {
  _TestCamera({required this.available});

  final bool available;
  final captures = StreamController<BarcodeCapture?>.broadcast();

  @override
  Stream<BarcodeCapture?> get barcodesStream => captures.stream;

  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();

  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();

  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) async {
    if (!available) {
      throw const MobileScannerException(
        errorCode: MobileScannerErrorCode.permissionDenied,
      );
    }
    return const MobileScannerViewAttributes(
      cameraDirection: CameraFacing.back,
      currentTorchMode: TorchState.off,
      size: Size(320, 240),
    );
  }

  @override
  Widget buildCameraView() => const ColoredBox(color: Colors.black);

  @override
  Future<void> updateScanWindow(Rect? window) async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  for (final cameraAvailable in [true, false]) {
    testWidgets(
      cameraAvailable
          ? 'scanner fits a small screen and submits a detected barcode'
          : 'scanner fits above the keyboard and supports manual entry',
      (tester) async {
        final originalPlatform = MobileScannerPlatform.instance;
        final camera = _TestCamera(available: cameraAvailable);
        MobileScannerPlatform.instance = camera;
        addTearDown(camera.captures.close);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 640);
        addTearDown(() {
          MobileScannerPlatform.instance = originalPlatform;
          tester.view.resetDevicePixelRatio();
          tester.view.resetPhysicalSize();
          tester.view.resetViewInsets();
        });

        final scanned = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(1.25)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) =>
                        PosBarcodeScannerDialog(onCodeScanned: scanned.add),
                  ),
                  child: const Text('Scan'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Scan'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(
          find.text('Press Enter or pull scanner trigger'),
          findsOneWidget,
        );

        if (cameraAvailable) {
          expect(find.text('Align QR Code / Barcode in frame'), findsOneWidget);
          camera.captures.add(
            const BarcodeCapture(barcodes: [Barcode(rawValue: '123456789')]),
          );
        } else {
          tester.view.viewInsets = const FakeViewPadding(bottom: 275);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          final field = find.byType(TextField);
          await tester.ensureVisible(field);
          await tester.enterText(field, ' 123456789 ');
          final addToCart = find.text('Add to Cart');
          await tester.ensureVisible(addToCart);
          await tester.tap(addToCart);
        }
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(scanned, ['123456789']);
        expect(find.byType(PosBarcodeScannerDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
