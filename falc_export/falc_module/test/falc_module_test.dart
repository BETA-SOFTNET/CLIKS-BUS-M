import 'dart:convert';
import 'package:falc_module/falc_module.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CalculatorRegistry exposes all 46 calculators with valid definitions',
      () {
    final all = CalculatorRegistry.all;
    expect(all.length, greaterThanOrEqualTo(46));
    for (final calc in all) {
      expect(calc.id, isNotEmpty);
      expect(calc.title, isNotEmpty);
      expect(calc.fields, isNotEmpty);
    }
  });

  test('CalculatorReportService builds CSV and PDF bytes from EMI result',
      () async {
    final emiDef = CalculatorRegistry.all.firstWhere((c) => c.id == 'emi');
    final inputs = <String, String>{
      for (final f in emiDef.fields) f.key: f.initial ?? '10',
    };
    final attempt = const CalculatorEngine().evaluate(emiDef, inputs);
    expect(attempt.valid, isTrue);
    final result = attempt.result!;
    expect(result.values, isNotEmpty);

    const reportService = CalculatorReportService();
    final csvBytes = reportService.buildCsv(
      definition: emiDef,
      inputs: inputs,
      result: result,
    );
    final csvText = utf8.decode(csvBytes);
    expect(csvText, contains(emiDef.title));
    expect(csvText, contains('Results'));

    final pdfBytes = await reportService.buildPdf(
      definition: emiDef,
      inputs: inputs,
      result: result,
    );
    expect(pdfBytes.length, greaterThan(100));
  });

  testWidgets(
      'FalcPage renders header, category filters, search, and opens calculator dialog',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: FalcPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Falc'), findsOneWidget);
    expect(find.text('All Calculators'), findsOneWidget);
    expect(find.byKey(const ValueKey('falc-card-emi')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('falc-card-emi')));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);
  });
}
