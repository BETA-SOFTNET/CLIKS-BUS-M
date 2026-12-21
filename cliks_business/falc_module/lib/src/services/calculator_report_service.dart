
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../calculators/core/calculators_definition.dart';

class CalculatorReportService {
  const CalculatorReportService();

  // Generate a safe file name
  String _fileName(CalculatorDefinition definition) {
    final id = definition.id.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );

    return 'falc_$id';
  }

  // Convert dropdown value into readable text
  String _fieldValue(CalcField field, String rawValue) {
    if (field.type != CalcFieldType.choice) {
      return rawValue;
    }

    final number = double.tryParse(rawValue);

    if (number == null) return rawValue;

    for (final option in field.options) {
      if (option.value == number) {
        return option.label;
      }
    }

    return rawValue;
  }

  // Validate report data
  void _validateResult(CalcResult result) {
    if (result.values.isEmpty) {
      throw StateError('No calculated result available.');
    }

    for (final value in [
      ...result.values,
      ...result.breakdown,
    ]) {
      if (!value.value.isFinite) {
        throw StateError('Invalid result value.');
      }
    }
  }

  // Protect CSV values from formula injection
  String _csvCell(String value) {
    var text = value
        .replaceAll('\r', ' ')
        .replaceAll('\n', ' ');

    if (RegExp(r'^\s*[=+\-@]').hasMatch(text)) {
      text = "'$text";
    }

    return '"${text.replaceAll('"', '""')}"';
  }

  // =========================================
  // GENERATE CSV
  // =========================================

  Uint8List buildCsv({
    required CalculatorDefinition definition,
    required Map<String, String> inputs,
    required CalcResult result,
  }) {
    _validateResult(result);

    final rows = <List<String>>[
      ['Calculator', definition.title],
      ['Section', 'Inputs'],
    ];

    for (final field in definition.fields) {
      final raw = inputs[field.key] ?? field.initial ?? '';

      rows.add([
        field.label,
        _fieldValue(field, raw),
      ]);
    }

    rows.add(['Section', 'Results']);

    for (final value in result.values) {
      rows.add([
        value.label,
        formatCalcValue(value),
      ]);
    }

    if (result.breakdown.isNotEmpty) {
      rows.add(['Section', 'Breakdown']);

      for (final item in result.breakdown) {
        rows.add([
          item.label,
          formatCalcValue(item),
        ]);
      }
    }

    rows.add(['Explanation', result.explanation]);
    rows.add(['Assumptions', definition.assumptions]);

    final csv = rows
        .map((row) => row.map(_csvCell).join(','))
        .join('\r\n');

    // UTF-8 BOM helps Excel recognize the ₹ symbol
    return Uint8List.fromList(
      utf8.encode('\uFEFF$csv\r\n'),
    );
  }

  // =========================================
  // EXPORT CSV
  // =========================================

  Future<void> saveCsv({
    required CalculatorDefinition definition,
    required Map<String, String> inputs,
    required CalcResult result,
  }) async {
    final bytes = buildCsv(
      definition: definition,
      inputs: inputs,
      result: result,
    );

    await FileSaver.instance.saveFile(
      name: _fileName(definition),
      bytes: bytes,
      fileExtension: 'csv',
      mimeType: MimeType.csv,
    );
  }

  // Built-in PDF fonts may not support ₹
  String _pdfText(String value) {
    return value
        .replaceAll('₹', 'INR ')
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('’', "'");
  }

  // =========================================
  // GENERATE PDF
  // =========================================

  Future<Uint8List> buildPdf({
    required CalculatorDefinition definition,
    required Map<String, String> inputs,
    required CalcResult result,
  }) async {
    _validateResult(result);

    final pdf = pw.Document();

    final headingStyle = pw.TextStyle(
      fontSize: 15,
      fontWeight: pw.FontWeight.bold,
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Text(
            'FALC - ${_pdfText(definition.title)}',
            style: pw.TextStyle(
              fontSize: 22,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.green900,
            ),
          ),

          pw.SizedBox(height: 8),

          pw.Text(
            'Generated: ${DateTime.now().toLocal()}',
          ),

          pw.SizedBox(height: 22),

          pw.Text('Input Details', style: headingStyle),
          pw.Divider(),

          ...definition.fields.map((field) {
            final raw =
                inputs[field.key] ?? field.initial ?? '';

            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Text(
                '${_pdfText(field.label)}: '
                '${_pdfText(_fieldValue(field, raw))}',
              ),
            );
          }),

          pw.SizedBox(height: 20),

          pw.Text('Calculated Results', style: headingStyle),
          pw.Divider(),

          ...result.values.map((value) {
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Text(
                '${_pdfText(value.label)}: '
                '${_pdfText(formatCalcValue(value))}',
              ),
            );
          }),

          if (result.breakdown.isNotEmpty) ...[
            pw.SizedBox(height: 20),
            pw.Text('Breakdown', style: headingStyle),
            pw.Divider(),

            ...result.breakdown.map((value) {
              return pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Text(
                  '${_pdfText(value.label)}: '
                  '${_pdfText(formatCalcValue(value))}',
                ),
              );
            }),
          ],

          pw.SizedBox(height: 20),

          if (result.explanation.isNotEmpty) ...[
            pw.Text('Explanation', style: headingStyle),
            pw.SizedBox(height: 6),
            pw.Text(_pdfText(result.explanation)),
            pw.SizedBox(height: 16),
          ],

          pw.Text('Assumptions', style: headingStyle),
          pw.SizedBox(height: 6),
          pw.Text(_pdfText(definition.assumptions)),
        ],
      ),
    );

    return pdf.save();
  }

  // =========================================
  // DOWNLOAD PDF
  // =========================================

  Future<void> savePdf({
    required CalculatorDefinition definition,
    required Map<String, String> inputs,
    required CalcResult result,
  }) async {
    final bytes = await buildPdf(
      definition: definition,
      inputs: inputs,
      result: result,
    );

    await FileSaver.instance.saveFile(
      name: _fileName(definition),
      bytes: bytes,
      fileExtension: 'pdf',
      mimeType: MimeType.pdf,
    );
  }

  // =========================================
  // PRINT REPORT
  // =========================================

  Future<bool> printReport({
    required CalculatorDefinition definition,
    required Map<String, String> inputs,
    required CalcResult result,
  }) async {
    final bytes = await buildPdf(
      definition: definition,
      inputs: inputs,
      result: result,
    );

    return Printing.layoutPdf(
      name: '${_fileName(definition)}.pdf',
      onLayout: (format) async => bytes,
    );
  }
}
