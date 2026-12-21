
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../services/calculator_report_service.dart';
import '../calculators/core/calculators_definition.dart';
import '../calculators/core/calculator_registry.dart';
import '../calculators/core/calculator_empty_results.dart';
import '../calculators/core/math_utils.dart';
import '../viewmodels/calculator_form_view_model.dart';
import '../calculators/loan_debt/emi/emi_schedule_service.dart';
import '../calculators/loan_debt/emi/emi_schedule_table.dart';

const _green = Color(0xFF166534);
const _darkGreen = Color(0xFF064E3B);
const _lightGreen = Color(0xFFF0FDF4);
const _border = Color(0xFFE2E8F0);

// ========================================
// OPEN CALCULATOR
// ========================================

Future<void> showFalcCalculator(
  BuildContext context,
  String calculatorId,
) async {
  final definition = CalculatorRegistry.byId(calculatorId);

  if (definition == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('This calculator is not available.'),
      ),
    );
    return;
  }

  await showDialog<void>(
    context: context,
    builder: (_) => CalculatorDialog(
      definition: definition,
    ),
  );
}

// ========================================
// CALCULATOR DIALOG
// ========================================

class CalculatorDialog extends ConsumerStatefulWidget {
  const CalculatorDialog({
    super.key,
    required this.definition,
  });

  final CalculatorDefinition definition;

  @override
  ConsumerState<CalculatorDialog> createState() =>
      _CalculatorDialogState();
}

class _CalculatorDialogState
    extends ConsumerState<CalculatorDialog> {
  final _controllers = <String, TextEditingController>{};

  final _reportService = const CalculatorReportService();

  bool _busy = false;

  // ========================================
  // INITIALIZATION
  // ========================================

  @override
  void initState() {
    super.initState();

    for (final field in widget.definition.fields) {
      if (field.type != CalcFieldType.choice) {
        _controllers[field.key] = TextEditingController(
          text: field.initial ?? '',
        );
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  // ========================================
  // RESET
  // ========================================

  void _reset() {
    if (_busy) return;

    ref
        .read(
          calculatorFormProvider(
            widget.definition.id,
          ).notifier,
        )
        .reset();

    for (final field in widget.definition.fields) {
      _controllers[field.key]?.text = field.initial ?? '';
    }
  }

  // ========================================
  // REPORT ACTION HANDLING
  // ========================================

  Future<void> _runReportAction(
    Future<String> Function() action,
  ) async {
    if (_busy) return;

    setState(() {
      _busy = true;
    });

    try {
      final feedback = await action();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(feedback)),
      );
    } catch (error) {
      debugPrint('Falc report export failed: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to export or print the report. '
            'Please try again.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ========================================
  // MAIN UI
  // ========================================

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      calculatorFormProvider(widget.definition.id),
    );

    final notifier = ref.read(
      calculatorFormProvider(widget.definition.id).notifier,
    );

    final screen = MediaQuery.sizeOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final isMobile = screen.width < 760;
    final maxMobileHeight =
        (screen.height - viewInsets.bottom - 24).clamp(220.0, screen.height * 0.92);

    final bodyContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
                      // ==================================
                      // INPUT FORM + CONDITIONAL RESULTS
                      // ==================================

                      LayoutBuilder(
                        builder: (context, constraints) {
                          final left = _inputForm(
                            state,
                            notifier,
                          );

                          // All 46 calculators always show metric cards.
                          // Zero preview is display-only, not a calculation.
                          final right = _resultPanel(state);

                          // MOBILE LAYOUT
                          if (constraints.maxWidth < 760) {
                            return Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.stretch,
                              children: [
                                left,
                                const SizedBox(height: 20),
                                right,
                              ],
                            );
                          }

                          // DESKTOP LAYOUT
                          return Row(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Expanded(child: left),
                              const SizedBox(width: 26),
                              Expanded(child: right),
                            ],
                          );
                        },
                      ),

                      // ==================================
                      // EMI FULL REPAYMENT SCHEDULE
                      // ==================================

                      if (widget.definition.id == 'emi' ||
                          widget.definition.id == 'vehicle_loan' ||
                          widget.definition.id == 'home_loan') ...[
                        const SizedBox(height: 24),

                        EmiScheduleTable(
                          inputs: state.inputs,
                        ),
                      ],

                      // ==================================
                      // RETIREMENT YEAR-BY-YEAR PROJECTION
                      // ==================================

                      if (widget.definition.id == 'retirement') ...[
                        const SizedBox(height: 24),
                        _RetirementProjectionTable(
                          inputs: state.inputs,
                          hasResult: state.result != null,
                        ),
                      ],

                      // ==================================
                      // FINANCIAL SIMULATOR COMPARISON TABLE
                      // ==================================

                      if (widget.definition.id == 'financial_simulator') ...[
                        const SizedBox(height: 24),
                        _FinancialSimulatorComparisonTable(
                          inputs: state.inputs,
                          hasResult: state.result != null,
                        ),
                      ],

                      // ==================================
                      // FD YEAR-BY-YEAR PROJECTION TABLE
                      // ==================================

                      if (widget.definition.id == 'fd' ||
                          widget.definition.id == 'compound_interest' ||
                          widget.definition.id == 'lumpsum') ...[
                        const SizedBox(height: 24),
                        _FdProjectionTable(
                          inputs: state.inputs,
                          hasResult: state.result != null,
                          defaultFrequency:
                              widget.definition.id == 'lumpsum' ? 1 : 4,
                        ),
                      ],

                      // ==================================
                      // RD PROJECTION TABLE
                      // ==================================

                      if (widget.definition.id == 'rd') ...[
                        const SizedBox(height: 24),
                        _RdProjectionTable(
                          inputs: state.inputs,
                          hasResult: state.result != null,
                        ),
                      ],

                      // ==================================
                      // NPS PROJECTION TABLE
                      // ==================================

                      if (widget.definition.id == 'nps') ...[
                        const SizedBox(height: 24),
                        _NpsProjectionTable(
                          inputs: state.inputs,
                          hasResult: state.result != null,
                        ),
                      ],

                      // ==================================
                      // EPF PROJECTION TABLE
                      // ==================================

                      if (widget.definition.id == 'epf') ...[
                        const SizedBox(height: 24),
                        _EpfProjectionTable(
                          inputs: state.inputs,
                          hasResult: state.result != null,
                        ),
                      ],

                      // ==================================
                      // LOAN PREPAYMENT REPAYMENT SCHEDULE
                      // ==================================

                      if (widget.definition.id == 'loan_prepayment') ...[
                        const SizedBox(height: 24),
                        _LoanPrepaymentScheduleTable(
                          inputs: state.inputs,
                          hasResult: state.result != null,
                        ),
                      ],

                      // ==================================
                      // SIP PROJECTION TABLE
                      // ==================================

                      if (widget.definition.id == 'sip') ...[
                        const SizedBox(height: 24),
                        _SipProjectionTable(
                          inputs: state.inputs,
                          hasResult: state.result != null,
                        ),
                      ],

                      // ==================================
                      // PPF PROJECTION TABLE
                      // ==================================

                      if (widget.definition.id == 'ppf') ...[
                        const SizedBox(height: 24),
                        _PpfProjectionTable(
                          inputs: state.inputs,
                          hasResult: state.result != null,
                        ),
                      ],
      ],
    );

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 12,
        vertical: isMobile ? 10 : 12,
      ),
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 1080,
          maxHeight: isMobile ? maxMobileHeight : screen.height * 0.92,
        ),
        child: isMobile
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _header(),
                  const Divider(height: 1),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: bodyContent,
                          ),
                          const Divider(height: 1),
                          _footer(state),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : SizedBox(
                height: screen.height * 0.92,
                child: Column(
                  children: [
                    _header(),
                    const Divider(height: 1),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(22),
                        child: bodyContent,
                      ),
                    ),
                    const Divider(height: 1),
                    _footer(state),
                  ],
                ),
              ),
      ),
    );
  }

  // ========================================
  // HEADER
  // ========================================

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 22,
        vertical: 19,
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFDCF2E4),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              widget.definition.icon,
              color: _green,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.definition.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: _darkGreen,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.definition.description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),

          IconButton(
            tooltip: 'Close',
            onPressed: _busy
                ? null
                : () => Navigator.of(context).pop(),
            icon: const Icon(
              LucideIcons.x,
              color: _darkGreen,
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // INPUT FORM
  // ========================================

  List<Widget> _buildFormFields(
    CalculatorFormState state,
    CalculatorFormNotifier notifier,
  ) {
    final fields = widget.definition.fields;
    final widgets = <Widget>[];
    final isSim = widget.definition.id == 'financial_simulator';
    final isSimEmi = isSim &&
        (double.tryParse(state.inputs['paymentMethod'] ?? '0') ?? 0) >= 0.5;
    for (var i = 0; i < fields.length; i++) {
      final field = fields[i];
      if (isSim &&
          !isSimEmi &&
          (field.key == 'down' ||
              field.key == 'apr' ||
              field.key == 'months')) {
        continue;
      }
      if (isSim && field.key == 'cash') {
        widgets.add(
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              'Financial Baseline',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _darkGreen,
              ),
            ),
          ),
        );
      }
      final nextField = i + 1 < fields.length ? fields[i + 1] : null;
      final isPairedUnit = nextField != null &&
          nextField.type == CalcFieldType.choice &&
          (nextField.key == 'unit' ||
              nextField.key == 'tenureUnit' ||
              nextField.key == 'unitA' ||
              nextField.key == 'unitB');

      widgets.add(
        Text(
          field.label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _darkGreen,
          ),
        ),
      );
      widgets.add(const SizedBox(height: 8));

      if (isPairedUnit) {
        i++;
        final unitVal = double.tryParse(
          state.inputs[nextField.key] ?? nextField.initial ?? '',
        );
        final isYears =
            (nextField.key == 'unit' && unitVal == 1) ||
            (nextField.key != 'unit' && unitVal == 12);
        widgets.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  enabled: !_busy,
                  controller: _controllers[field.key],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: _inputDecoration(
                    isYears ? 'Enter years' : 'Enter months',
                    state.errors[field.key],
                  ),
                  onChanged: (value) {
                    notifier.setInput(field.key, value);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<double>(
                  isExpanded: true,
                  key: ValueKey(
                    '${widget.definition.id}_${nextField.key}_${state.inputs[nextField.key]}',
                  ),
                  value: unitVal,
                  decoration: _inputDecoration(
                    null,
                    state.errors[nextField.key],
                  ),
                  items: [
                    for (final option in nextField.options)
                      DropdownMenuItem<double>(
                        value: option.value,
                        child: Text(
                          option.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) {
                          if (value != null) {
                            notifier.setInput(
                              nextField.key,
                              value.toString(),
                            );
                          }
                        },
                ),
              ),
            ],
          ),
        );
      } else if (field.type == CalcFieldType.choice) {
        widgets.add(
          DropdownButtonFormField<double>(
            isExpanded: true,
            key: ValueKey(
              '${widget.definition.id}_${field.key}_${state.inputs[field.key]}',
            ),
            value: double.tryParse(
              state.inputs[field.key] ?? field.initial ?? '',
            ),
            decoration: _inputDecoration(
              null,
              state.errors[field.key],
            ),
            items: [
              for (final option in field.options)
                DropdownMenuItem<double>(
                  value: option.value,
                  child: Text(
                    option.label,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) {
                      notifier.setInput(field.key, value.toString());
                    }
                  },
          ),
        );
      } else {
        widgets.add(
          TextField(
            enabled: !_busy,
            controller: _controllers[field.key],
            keyboardType: field.type == CalcFieldType.text
                ? TextInputType.text
                : const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
            decoration: _inputDecoration(
              field.hint ?? 'Enter a value',
              state.errors[field.key],
            ),
            onChanged: (value) {
              notifier.setInput(field.key, value);
            },
          ),
        );
      }
      widgets.add(const SizedBox(height: 18));
    }
    return widgets;
  }

  Widget _inputForm(
    CalculatorFormState state,
    CalculatorFormNotifier notifier,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _lightGreen,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFDCF2E4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._buildFormFields(state, notifier),

          if (widget.definition.id == 'financial_simulator') ...[
            SizedBox(
              height: 44,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: _busy
                    ? null
                    : () {
                        FocusScope.of(context).unfocus();
                        notifier.setInput(
                          'paymentMethod',
                          state.inputs['paymentMethod'] ?? '0',
                        );
                      },
                child: const Text('Run Simulation'),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Field validation errors remain supported.
          if (state.message != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                state.message!,
                style: const TextStyle(
                  color: Color(0xFFB91C1C),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ========================================
  // INPUT DECORATION
  // ========================================

  InputDecoration _inputDecoration(
    String? hint,
    String? error,
  ) {
    OutlineInputBorder outline(Color color) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color),
      );
    }

    return InputDecoration(
      hintText: hint ?? 'Select an option',
      hintStyle: const TextStyle(
        color: Color(0xFF94A3B8),
        fontSize: 13,
      ),
      errorText: error,
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 15,
      ),
      border: outline(_border),
      enabledBorder: outline(_border),
      focusedBorder: outline(_green),
    );
  }

  // ========================================
  // RESULT PANEL
  // ========================================

  Widget _resultPanel(CalculatorFormState state) {
    final isPreview = state.result == null;
    final result = state.result ??
        CalculatorEmptyResults.forId(widget.definition.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final tileWidth = constraints.maxWidth > 420
                ? (constraints.maxWidth - 12) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (var i = 0;
                    i < result.values.length;
                    i++)
                  SizedBox(
                    width: tileWidth,
                    child: _metricTile(
                      result.values[i],
                      highlighted: widget.definition.id == 'financial_simulator'
                          ? i == 5
                          : i == 0,
                      isPreview: isPreview,
                    ),
                  ),
              ],
            );
          },
        ),

        if (widget.definition.id == 'net_worth' ||
            widget.definition.id == 'monthly_budget' ||
            widget.definition.id == 'fd' ||
            widget.definition.id == 'rd' ||
            widget.definition.id == 'emi' ||
            widget.definition.id == 'vehicle_loan' ||
            widget.definition.id == 'home_loan' ||
            widget.definition.id == 'loan_interest' ||
            widget.definition.id == 'loan_prepayment' ||
            widget.definition.id == 'loan_comparison' ||
            widget.definition.id == 'sip' ||
            widget.definition.id == 'lumpsum' ||
            widget.definition.id == 'ppf' ||
            widget.definition.id == 'tax_regime') ...[
          const SizedBox(height: 18),
          _visualBreakdownCard(state, isPreview: isPreview),
        ],

        if (result.breakdown.isNotEmpty) ...[
          const SizedBox(height: 18),
          _breakdown(result.breakdown, isPreview: isPreview),
        ],

        // Additional details for EMI, Vehicle Loan & Home Loan.
        if (widget.definition.id == 'emi' ||
            widget.definition.id == 'vehicle_loan' ||
            widget.definition.id == 'home_loan') ...[
          const SizedBox(height: 18),
          isPreview ? _emptyEmiDetails() : _emiDetails(state),
        ],

        if (widget.definition.id == 'financial_simulator') ...[
          const SizedBox(height: 16),
          _simulatorChartsSection(state, isPreview: isPreview),
        ],

        if (!isPreview && result.explanation.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            result.explanation,
            style: const TextStyle(
              color: Color(0xFF475569),
              fontStyle: FontStyle.italic,
              fontSize: 12,
            ),
          ),
        ],

        const SizedBox(height: 10),

        Text(
          widget.definition.assumptions,
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _simulatorChartsSection(
    CalculatorFormState state, {
    required bool isPreview,
  }) {
    String money(double v) => formatCalcValue(CalcValue('', v));

    final price = double.tryParse(state.inputs['price']?.trim() ?? '') ?? 0;
    final cash = double.tryParse(state.inputs['cash']?.trim() ?? '') ?? 0;
    final inflow = double.tryParse(state.inputs['inflow']?.trim() ?? '') ?? 0;
    final bills = double.tryParse(state.inputs['bills']?.trim() ?? '') ?? 0;
    final existingEmis =
        double.tryParse(state.inputs['existingEmis']?.trim() ?? '') ?? 0;
    final plannedSavings =
        double.tryParse(state.inputs['plannedSavings']?.trim() ?? '') ?? 0;
    final down = (double.tryParse(state.inputs['down']?.trim() ?? '') ?? 0)
        .clamp(0.0, price);
    final apr = double.tryParse(state.inputs['apr']?.trim() ?? '') ?? 12;
    final months =
        (int.tryParse(state.inputs['months']?.trim() ?? '') ?? 12).clamp(1, 600);

    final principal = (price - down).clamp(0.0, double.infinity);
    final monthlyRate = apr / 1200;
    final emi = principal <= 0
        ? 0.0
        : monthlyRate == 0
            ? principal / months
            : (principal * monthlyRate * math.pow(1 + monthlyRate, months)) /
                (math.pow(1 + monthlyRate, months) - 1);
    final emiLifetime = down + (emi * months);
    final immediatePayment =
        !isPreview && state.result != null && state.result!.values.length > 1
            ? state.result!.values[1].value
            : 0.0;
    final afterPurchaseCash = cash - immediatePayment;
    final base = cash + inflow - bills - existingEmis - plannedSavings;
    final cash30Day = base - price;
    final emi30Day = base - down - emi;

    Widget chartCard(
      String title,
      List<({String label, double value, Color color})> bars,
    ) {
      final maxAbs = bars.fold<double>(
        0.0,
        (m, b) => math.max(m, b.value.abs()),
      );
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: _darkGreen,
              ),
            ),
            const SizedBox(height: 8),
            if (isPreview)
              const Text(
                'No results to chart yet.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              )
            else
              for (final bar in bars) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        bar.label,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                    Text(
                      money(bar.value),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: bar.color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: maxAbs <= 0
                        ? 0
                        : (bar.value.abs() / maxAbs).clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation<Color>(bar.color),
                  ),
                ),
                const SizedBox(height: 8),
              ],
          ],
        ),
      );
    }

    return Column(
      children: [
        chartCard('Cash vs EMI Lifetime Cost', [
          (label: 'Cash Purchase', value: price, color: const Color(0xFF166534)),
          (label: 'EMI Purchase', value: emiLifetime, color: const Color(0xFF2563EB)),
        ]),
        const SizedBox(height: 10),
        chartCard('Cash Balance Before and Immediately After Purchase', [
          (label: 'Before Purchase', value: cash, color: const Color(0xFF166534)),
          (
            label: 'Immediately After',
            value: afterPurchaseCash,
            color: afterPurchaseCash < 0
                ? const Color(0xFFDC2626)
                : const Color(0xFF059669),
          ),
        ]),
        const SizedBox(height: 10),
        chartCard('Projected 30-Day Cash Flow', [
          (
            label: 'Cash Scenario',
            value: cash30Day,
            color: cash30Day < 0
                ? const Color(0xFFDC2626)
                : const Color(0xFF166534),
          ),
          (
            label: 'EMI Scenario',
            value: emi30Day,
            color: emi30Day < 0
                ? const Color(0xFFDC2626)
                : const Color(0xFF2563EB),
          ),
        ]),
      ],
    );
  }

  // ========================================
  Widget _visualBreakdownCard(
    CalculatorFormState state, {
    required bool isPreview,
  }) {
    String money(double v) => formatCalcValue(CalcValue('', v));
    final List<({String label, double value, Color color})> segments;
    if (widget.definition.id == 'fd') {
      final principal = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 1
              ? state.result!.values[1].value
              : 0.0;
      final interest = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 2
              ? state.result!.values[2].value
              : 0.0;
      segments = [
        (label: 'Principal', value: principal, color: const Color(0xFF166534)),
        (label: 'Interest', value: interest, color: const Color(0xFF10B981)),
      ];
    } else if (widget.definition.id == 'rd') {
      final deposited = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 1
              ? state.result!.values[1].value
              : 0.0;
      final interest = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 2
              ? state.result!.values[2].value
              : 0.0;
      segments = [
        (label: 'Deposited', value: deposited, color: const Color(0xFF2563EB)),
        (label: 'Interest', value: interest, color: const Color(0xFF166534)),
      ];
    } else if (widget.definition.id == 'emi' ||
        widget.definition.id == 'vehicle_loan' ||
        widget.definition.id == 'home_loan') {
      final principal = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 1
              ? state.result!.values[1].value
              : 0.0;
      final totalInterest = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 2
              ? state.result!.values[2].value
              : 0.0;
      segments = [
        (label: 'Principal', value: principal, color: const Color(0xFF166534)),
        (
          label: 'Total Interest',
          value: totalInterest,
          color: const Color(0xFFD97706),
        ),
      ];
    } else if (widget.definition.id == 'loan_interest') {
      final principal = isPreview
          ? 0.0
          : (double.tryParse(state.inputs['principal']?.trim() ?? '') ?? 0.0);
      final interest = isPreview
          ? 0.0
          : (state.result?.values.isNotEmpty ?? false)
              ? state.result!.values[0].value
              : 0.0;
      segments = [
        (label: 'Principal', value: principal, color: const Color(0xFF166534)),
        (label: 'Interest', value: interest, color: const Color(0xFFDC2626)),
      ];
    } else if (widget.definition.id == 'tax_regime') {
      final newTax = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 2
              ? state.result!.values[2].value
              : 0.0;
      final oldTax = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 3
              ? state.result!.values[3].value
              : 0.0;
      segments = [
        (label: 'New Regime', value: newTax, color: const Color(0xFF166534)),
        (label: 'Old Regime', value: oldTax, color: const Color(0xFF2563EB)),
      ];
    } else if (widget.definition.id == 'loan_prepayment') {
      final originalInterest = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 2
              ? state.result!.values[2].value
              : 0.0;
      final newInterest = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 3
              ? state.result!.values[3].value
              : 0.0;
      segments = [
        (
          label: 'Original Interest',
          value: originalInterest,
          color: const Color(0xFFDC2626),
        ),
        (
          label: 'With Prepayment',
          value: newInterest,
          color: const Color(0xFF166534),
        ),
      ];
    } else if (widget.definition.id == 'loan_comparison') {
      final loanATotal = isPreview
          ? 0.0
          : (state.result?.breakdown.length ?? 0) > 4
              ? state.result!.breakdown[4].value
              : 0.0;
      final loanBTotal = isPreview
          ? 0.0
          : (state.result?.breakdown.length ?? 0) > 5
              ? state.result!.breakdown[5].value
              : 0.0;
      segments = [
        (
          label: 'Loan A Total',
          value: loanATotal,
          color: const Color(0xFF166534),
        ),
        (
          label: 'Loan B Total',
          value: loanBTotal,
          color: const Color(0xFF2563EB),
        ),
      ];
    } else if (widget.definition.id == 'sip' ||
        widget.definition.id == 'lumpsum') {
      final invested = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 1
              ? state.result!.values[1].value
              : 0.0;
      final returns = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 2
              ? state.result!.values[2].value
              : 0.0;
      segments = [
        (label: 'Invested', value: invested, color: const Color(0xFF2563EB)),
        (
          label: widget.definition.id == 'ppf' ? 'Interest' : 'Est. Returns',
          value: returns,
          color: const Color(0xFF166534),
        ),
      ];
    } else if (widget.definition.id == 'ppf') {
      final invested = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 1
              ? state.result!.values[1].value
              : 0.0;
      final interest = isPreview
          ? 0.0
          : (state.result?.values.length ?? 0) > 2
              ? state.result!.values[2].value
              : 0.0;
      segments = [
        (label: 'Invested', value: invested, color: const Color(0xFF2563EB)),
        (label: 'Interest', value: interest, color: const Color(0xFF166534)),
      ];
    } else if (widget.definition.id == 'net_worth') {
      final assets = isPreview
          ? 0.0
          : ((double.tryParse(state.inputs['cash']?.trim() ?? '') ?? 0) +
                (double.tryParse(state.inputs['investments']?.trim() ?? '') ??
                    0) +
                (double.tryParse(state.inputs['property']?.trim() ?? '') ?? 0));
      final liabilities = isPreview
          ? 0.0
          : ((double.tryParse(state.inputs['loans']?.trim() ?? '') ?? 0) +
                (double.tryParse(state.inputs['other']?.trim() ?? '') ?? 0));
      segments = [
        (label: 'Total Assets', value: assets, color: const Color(0xFF166534)),
        (
          label: 'Total Liabilities',
          value: liabilities,
          color: const Color(0xFFDC2626),
        ),
      ];
    } else {
      final needs = isPreview
          ? 0.0
          : (double.tryParse(state.inputs['needs']?.trim() ?? '') ?? 0);
      final wants = isPreview
          ? 0.0
          : (double.tryParse(state.inputs['wants']?.trim() ?? '') ?? 0);
      final savings = isPreview
          ? 0.0
          : (double.tryParse(state.inputs['savings']?.trim() ?? '') ?? 0);
      segments = [
        (label: 'Needs', value: needs, color: const Color(0xFFDC2626)),
        (label: 'Wants', value: wants, color: const Color(0xFFD97706)),
        (label: 'Savings', value: savings, color: const Color(0xFF166534)),
      ];
    }

    final total = segments.fold<double>(0.0, (s, e) => s + (e.value > 0 ? e.value : 0));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Visual Breakdown',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: _darkGreen,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 8,
              width: double.infinity,
              child: total <= 0
                  ? Container(color: const Color(0xFFE2E8F0))
                  : Row(
                      children: [
                        for (final seg in segments)
                          if (seg.value > 0)
                            Expanded(
                              flex: math.max(1, (seg.value * 100 / total).round()),
                              child: Container(color: seg.color),
                            ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final seg in segments)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: seg.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${seg.label}: ${money(seg.value)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF334155),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  // EMI DETAILS
  // ========================================

  // Zero values are for display only. They are never exported.
  String _displayValue(CalcValue value, {bool isPreview = false}) {
    if (!isPreview) return formatCalcValue(value);
    switch (value.type) {
      case CalcValueType.currency:
        return '₹0';
      case CalcValueType.percent:
        return '0%';
      case CalcValueType.months:
        return '0 months';
      case CalcValueType.integer:
      case CalcValueType.decimal:
        return '0';
    }
  }

  // The EMI calculator also has a loan-detail summary card.
  Widget _emptyEmiDetails() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        children: [
          _detailRow('Loan Tenure', '0 months'),
          const Divider(height: 1),
          _detailRow('Interest Rate (p.a.)', '0%'),
          const Divider(height: 1),
          _detailRow('Interest Share', '0%'),
        ],
      ),
    );
  }

  Widget _emiDetails(CalculatorFormState state) {
    try {
      final schedule =
          const EmiScheduleService().fromInputs(
        state.inputs,
      );

      final tenure = double.parse(
        state.inputs['tenure']!,
      );

      final annualRate = double.parse(
        state.inputs['apr']!,
      );

      final unit = double.parse(
        state.inputs['unit'] ?? '1',
      );

      final tenureText =
          tenure == tenure.roundToDouble()
              ? tenure.toStringAsFixed(0)
              : tenure.toString();

      final tenureLabel = unit == 1
          ? '$tenureText years (${schedule.months} months)'
          : '${schedule.months} months';

      final share = schedule.totalRepayment == 0
          ? 0.0
          : 100 *
              schedule.totalInterest /
              schedule.totalRepayment;

      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _border),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          children: [
            _detailRow(
              'Loan Tenure',
              tenureLabel,
            ),

            const Divider(height: 1),

            _detailRow(
              'Interest Rate (p.a.)',
              '${annualRate.toStringAsFixed(2)}%',
            ),

            const Divider(height: 1),

            _detailRow(
              'Interest Share',
              '${share.toStringAsFixed(1)}%',
            ),
          ],
        ),
      );
    } on EmiScheduleException {
      return const SizedBox.shrink();
    } on FormatException {
      return const SizedBox.shrink();
    }
  }

  Widget _detailRow(
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 12,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF64748B),
              ),
            ),
          ),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _darkGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // RESULT METRIC CARD
  // ========================================

  Widget _metricTile(
    CalcValue value, {
    bool highlighted = false,
    bool isPreview = false,
  }) {
    return Container(
      constraints: const BoxConstraints(
        minHeight: 98,
      ),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: highlighted
            ? const Color(0xFFECFDF5)
            : Colors.white,
        border: Border.all(
          color: highlighted ? _green : _border,
        ),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value.label.toUpperCase(),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 10,
              color: Color(0xFF64748B),
            ),
          ),

          const SizedBox(height: 10),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _displayValue(value, isPreview: isPreview),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 21,
                color: _darkGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // VISUAL BREAKDOWN
  // ========================================

  Widget _breakdown(
    List<CalcValue> pieces, {
    bool isPreview = false,
  }) {
    final positive = pieces
        .where(
          (item) =>
              item.value > 0 && item.value.isFinite,
        )
        .toList();

    final total = positive.fold<double>(
      0,
      (sum, item) => sum + item.value,
    );

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Visual Breakdown',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: _darkGreen,
            ),
          ),

          const SizedBox(height: 12),

          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: Row(
                children: [
                  if (total == 0)
                    Expanded(
                      child: Container(color: _border),
                    ),

                  if (total > 0)
                    for (var i = 0;
                        i < positive.length;
                        i++)
                      Expanded(
                        flex: (
                          (positive[i].value / total) * 10000
                        )
                            .round()
                            .clamp(1, 10000)
                            .toInt(),
                        child: Container(
                          color: i.isEven
                              ? _green
                              : const Color(0xFFE68A00),
                        ),
                      ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              for (final item in pieces)
                Text(
                  '${item.label}: ${_displayValue(item, isPreview: isPreview)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: _darkGreen,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ========================================
  // FOOTER — ALL 46 CALCULATORS
  // ========================================

  Widget _footer(CalculatorFormState state) {
    final result = state.result;

    final canExport = result != null && !_busy;

    final definition = widget.definition;

    final inputs = Map<String, String>.of(
      state.inputs,
    );

    final buttons = <Widget>[
      // RESET
      OutlinedButton.icon(
        onPressed: _busy ? null : _reset,
        icon: const Icon(
          LucideIcons.refreshCw,
          size: 16,
        ),
        label: const Text('Reset'),
      ),

      // EXPORT CSV
      OutlinedButton.icon(
        onPressed: !canExport
            ? null
            : () => _runReportAction(() async {
                  await _reportService.saveCsv(
                    definition: definition,
                    inputs: inputs,
                    result: result,
                  );
                  return 'CSV export completed.';
                }),
        icon: const Icon(
          LucideIcons.fileText,
          size: 16,
        ),
        label: const Text('Export CSV'),
      ),

      // DOWNLOAD PDF
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: _green,
          foregroundColor: Colors.white,
        ),
        onPressed: !canExport
            ? null
            : () => _runReportAction(() async {
                  await _reportService.savePdf(
                    definition: definition,
                    inputs: inputs,
                    result: result,
                  );
                  return 'PDF export completed.';
                }),
        icon: const Icon(
          LucideIcons.download,
          size: 16,
        ),
        label: const Text('Download PDF'),
      ),

      // PRINT
      OutlinedButton.icon(
        onPressed: !canExport
            ? null
            : () => _runReportAction(() async {
                  final accepted =
                      await _reportService.printReport(
                    definition: definition,
                    inputs: inputs,
                    result: result,
                  );

                  return accepted
                      ? 'Print request accepted.'
                      : 'Printing cancelled.';
                }),
        icon: const Icon(
          LucideIcons.printer,
          size: 16,
        ),
        label: const Text('Print'),
      ),
    ];

    // CLOSE
    final close = OutlinedButton(
      onPressed: _busy
          ? null
          : () => Navigator.of(context).pop(),
      child: const Text('Close'),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 12,
      ),
      decoration: const BoxDecoration(
        color: _lightGreen,
        border: Border(
          top: BorderSide(color: _border),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // DESKTOP
          if (constraints.maxWidth >= 710) {
            return Row(
              children: [
                for (final button in buttons) ...[
                  button,
                  const SizedBox(width: 8),
                ],
                const Spacer(),
                close,
              ],
            );
          }

          // MOBILE
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment:
                WrapCrossAlignment.center,
            children: [
              ...buttons,
              close,
            ],
          );
        },
      ),
    );
  }
}

class _FinancialSimulatorComparisonTable extends StatelessWidget {
  const _FinancialSimulatorComparisonTable({
    required this.inputs,
    required this.hasResult,
  });

  final Map<String, String> inputs;
  final bool hasResult;

  String _money(double value) => formatCalcValue(CalcValue('', value));

  @override
  Widget build(BuildContext context) {
    final price = double.tryParse(inputs['price']?.trim() ?? '');
    final cash = double.tryParse(inputs['cash']?.trim() ?? '') ?? 0;
    final inflow = double.tryParse(inputs['inflow']?.trim() ?? '') ?? 0;
    final bills = double.tryParse(inputs['bills']?.trim() ?? '') ?? 0;
    final existingEmis =
        double.tryParse(inputs['existingEmis']?.trim() ?? '') ?? 0;
    final plannedSavings =
        double.tryParse(inputs['plannedSavings']?.trim() ?? '') ?? 0;
    final reserve = double.tryParse(inputs['reserve']?.trim() ?? '') ?? 0;
    final down = (double.tryParse(inputs['down']?.trim() ?? '') ?? 0)
        .clamp(0.0, price ?? 0.0);
    final apr = double.tryParse(inputs['apr']?.trim() ?? '') ?? 12;
    final months =
        (int.tryParse(inputs['months']?.trim() ?? '') ?? 12).clamp(1, 600);

    final rows = <({
      String label,
      double cashVal,
      double emiVal,
    })>[];

    if (hasResult && price != null && price > 0) {
      final principal = (price - down).clamp(0.0, double.infinity);
      final emi = principal > 0 ? loanEmi(principal, apr, months) : 0.0;
      final totalInterest =
          ((emi * months) - principal).clamp(0.0, double.infinity);
      final emiTotalCost = down + (emi * months);
      final base = cash + inflow - bills - existingEmis - plannedSavings;
      final cash30 = base - price;
      final emi30 = base - down - emi;
      rows.addAll([
        (label: 'Immediate Payment', cashVal: price, emiVal: down),
        (label: 'Monthly EMI', cashVal: 0.0, emiVal: emi),
        (label: 'Total Loan Interest', cashVal: 0.0, emiVal: totalInterest),
        (label: 'Total Purchase Cost', cashVal: price, emiVal: emiTotalCost),
        (label: 'Projected Balance (30 Days)', cashVal: cash30, emiVal: emi30),
        (
          label: 'Remaining Available (After Reserve)',
          cashVal: cash30 - reserve,
          emiVal: emi30 - reserve,
        ),
      ]);
    }

    const headerStyle = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: _green,
      letterSpacing: 0.4,
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 760),
          child: SizedBox(
            width: 960,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  color: _lightGreen,
                  child: const Row(
                    children: [
                      Expanded(flex: 3, child: Text('PARTICULARS', style: headerStyle)),
                      Expanded(flex: 2, child: Text('CASH PURCHASE', style: headerStyle)),
                      Expanded(flex: 2, child: Text('EMI PURCHASE', style: headerStyle)),
                      Expanded(flex: 2, child: Text('DIFFERENCE', style: headerStyle)),
                    ],
                  ),
                ),
                if (rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                    child: Text(
                      'Run a simulation to compare purchase costs and cash flow.',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                    ),
                  )
                else
                  for (final row in rows)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: _border)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(
                              row.label,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              _money(row.cashVal),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              _money(row.emiVal),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              _money(row.emiVal - row.cashVal),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _darkGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RetirementProjectionTable extends StatelessWidget {
  const _RetirementProjectionTable({
    required this.inputs,
    required this.hasResult,
  });

  final Map<String, String> inputs;
  final bool hasResult;

  String _money(double value) => formatCalcValue(CalcValue('', value));

  @override
  Widget build(BuildContext context) {
    final age = int.tryParse(inputs['age']?.trim() ?? '');
    final retire = int.tryParse(inputs['retire']?.trim() ?? '');
    final existing = double.tryParse(inputs['current']?.trim() ?? '') ?? 0;
    final monthly = double.tryParse(inputs['monthly']?.trim() ?? '') ?? 0;
    final preReturn = double.tryParse(inputs['preReturn']?.trim() ?? '') ?? 0;

    final rows = <({
      int year,
      int age,
      double opening,
      double annualInv,
      double cumInv,
      double annualRet,
      double closing,
    })>[];

    if (hasResult && age != null && retire != null && retire > age) {
      final years = retire - age;
      final monthlyRate = preReturn / 1200;
      var balance = existing;
      var cumInv = existing;
      for (var y = 1; y <= years; y++) {
        final opening = balance;
        var annualRet = 0.0;
        for (var m = 0; m < 12; m++) {
          final interest = balance * monthlyRate;
          annualRet += interest;
          balance = balance + interest + monthly;
        }
        final annualInv = monthly * 12;
        cumInv += annualInv;
        rows.add((
          year: y,
          age: age + y,
          opening: opening,
          annualInv: annualInv,
          cumInv: cumInv,
          annualRet: annualRet,
          closing: balance,
        ));
      }
    }

    const headerStyle = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: _green,
      letterSpacing: 0.4,
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 960,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    color: _lightGreen,
                    child: const Row(
                      children: [
                        SizedBox(width: 60, child: Text('YEAR', style: headerStyle)),
                        SizedBox(width: 60, child: Text('AGE', style: headerStyle)),
                        Expanded(child: Text('OPENING BALANCE', style: headerStyle)),
                        Expanded(child: Text('ANNUAL INVESTMENT', style: headerStyle)),
                        Expanded(child: Text('CUMULATIVE INVESTMENT', style: headerStyle)),
                        Expanded(child: Text('ANNUAL RETURNS', style: headerStyle)),
                        Expanded(child: Text('CLOSING CORPUS', style: headerStyle)),
                      ],
                    ),
                  ),
                  if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                      child: Text(
                        'Enter retirement assumptions to see the projection.',
                        style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                      ),
                    )
                  else
                    for (final row in rows)
                      Container(
                        width: 960,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: const BoxDecoration(
                          border: Border(top: BorderSide(color: _border)),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 60,
                              child: Text(
                                '${row.year}',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            SizedBox(
                              width: 60,
                              child: Text(
                                '${row.age}',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.opening),
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.annualInv),
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.cumInv),
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.annualRet),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: _green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.closing),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: _darkGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FdProjectionTable extends StatelessWidget {
  const _FdProjectionTable({
    required this.inputs,
    required this.hasResult,
    this.defaultFrequency = 4,
  });

  final Map<String, String> inputs;
  final bool hasResult;
  final double defaultFrequency;

  String _money(double value) => formatCalcValue(CalcValue('', value));

  @override
  Widget build(BuildContext context) {
    final principal = double.tryParse(inputs['principal']?.trim() ?? '');
    final rate = double.tryParse(
      (inputs['rate'] ?? inputs['return'])?.trim() ?? '',
    );
    final years = int.tryParse(inputs['years']?.trim() ?? '');
    final frequency =
        double.tryParse(inputs['frequency']?.trim() ?? '') ?? defaultFrequency;

    final rows = <({
      int year,
      double contribution,
      double interest,
      double balance,
    })>[];

    if (hasResult &&
        principal != null &&
        principal > 0 &&
        rate != null &&
        rate >= 0 &&
        years != null &&
        years > 0) {
      var prevBalance = principal;
      for (var y = 1; y <= years; y++) {
        final balance =
            principal * math.pow(1 + rate / (100 * frequency), frequency * y);
        final yearInterest = balance - prevBalance;
        rows.add((
          year: y,
          contribution: y == 1 ? principal : 0.0,
          interest: yearInterest,
          balance: balance,
        ));
        prevBalance = balance;
      }
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(14),
                        topRight: Radius.circular(14),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Expanded(
                          child: Text(
                            'PERIOD ENDING',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'CONTRIBUTION',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'INTEREST / RETURNS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'ACCUMULATED BALANCE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      child: Text(
                        'No investment projections to display.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    )
                  else
                    for (final row in rows)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: const BoxDecoration(
                          border: Border(top: BorderSide(color: _border)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Year ${row.year}',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.contribution),
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.interest),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: _green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.balance),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: _darkGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RdProjectionTable extends StatelessWidget {
  const _RdProjectionTable({
    required this.inputs,
    required this.hasResult,
  });

  final Map<String, String> inputs;
  final bool hasResult;

  String _money(double value) => formatCalcValue(CalcValue('', value));

  @override
  Widget build(BuildContext context) {
    final monthly = double.tryParse(inputs['monthly']?.trim() ?? '');
    final rate = double.tryParse(inputs['rate']?.trim() ?? '');
    final months = int.tryParse(inputs['months']?.trim() ?? '');

    final rows = <({
      int month,
      double contribution,
      double interest,
      double balance,
    })>[];

    if (hasResult &&
        monthly != null &&
        monthly > 0 &&
        rate != null &&
        rate >= 0 &&
        months != null &&
        months > 0) {
      final qRate = rate / 400;
      for (var cp = 1; cp <= months; cp++) {
        if (cp % 12 != 0 && cp != months) continue;
        var balance = 0.0;
        for (var m = 1; m <= cp; m++) {
          balance += monthly * math.pow(1 + qRate, 4 * (m / 12));
        }
        final contribution = monthly * cp;
        rows.add((
          month: cp,
          contribution: contribution,
          interest: balance - contribution,
          balance: balance,
        ));
      }
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(14),
                        topRight: Radius.circular(14),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Expanded(
                          child: Text(
                            'PERIOD ENDING',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'CONTRIBUTION',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'INTEREST / RETURNS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'ACCUMULATED BALANCE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      child: Text(
                        'No investment projections to display.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    )
                  else
                    for (final row in rows)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: const BoxDecoration(
                          border: Border(top: BorderSide(color: _border)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Month ${row.month}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.contribution),
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.interest),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: _green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.balance),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: _darkGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NpsProjectionTable extends StatelessWidget {
  const _NpsProjectionTable({
    required this.inputs,
    required this.hasResult,
  });

  final Map<String, String> inputs;
  final bool hasResult;

  String _money(double value) => formatCalcValue(CalcValue('', value));

  @override
  Widget build(BuildContext context) {
    final monthly = double.tryParse(inputs['monthly']?.trim() ?? '');
    final age = int.tryParse(inputs['age']?.trim() ?? '');
    final retireAge = int.tryParse(inputs['retireAge']?.trim() ?? '');
    final expectedReturn = double.tryParse(inputs['return']?.trim() ?? '');

    final rows = <({
      int year,
      double contribution,
      double interest,
      double balance,
    })>[];

    if (hasResult &&
        monthly != null &&
        monthly > 0 &&
        age != null &&
        retireAge != null &&
        retireAge > age &&
        expectedReturn != null &&
        expectedReturn >= 0) {
      final years = retireAge - age;
      final monthlyRate = expectedReturn / 1200;
      var balance = 0.0;
      for (var y = 1; y <= years; y++) {
        var annualInterest = 0.0;
        for (var m = 0; m < 12; m++) {
          final interest = balance * monthlyRate;
          annualInterest += interest;
          balance = balance + interest + monthly;
        }
        rows.add((
          year: y,
          contribution: monthly * 12,
          interest: annualInterest,
          balance: balance,
        ));
      }
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(14),
                        topRight: Radius.circular(14),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Expanded(
                          child: Text(
                            'PERIOD ENDING',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'CONTRIBUTION',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'INTEREST / RETURNS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'ACCUMULATED BALANCE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      child: Text(
                        'No investment projections to display.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    )
                  else
                    for (final row in rows)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: const BoxDecoration(
                          border: Border(top: BorderSide(color: _border)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Year ${row.year}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.contribution),
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.interest),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: _green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.balance),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: _darkGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoanPrepaymentScheduleTable extends StatelessWidget {
  const _LoanPrepaymentScheduleTable({
    required this.inputs,
    required this.hasResult,
  });

  final Map<String, String> inputs;
  final bool hasResult;

  String _money(double value) => formatCalcValue(CalcValue('', value));

  @override
  Widget build(BuildContext context) {
    final principal = double.tryParse(inputs['principal']?.trim() ?? '');
    final apr = double.tryParse(inputs['apr']?.trim() ?? '');
    final tenure = double.tryParse(inputs['tenure']?.trim() ?? '');
    final unit = int.tryParse(inputs['unit']?.trim() ?? '') ?? 12;
    final extra = double.tryParse(inputs['extra']?.trim() ?? '') ?? 0;

    final rows = <({
      int month,
      double payment,
      double principalPaid,
      double interestPaid,
      double balance,
    })>[];

    if (hasResult &&
        principal != null &&
        principal > 0 &&
        apr != null &&
        apr >= 0 &&
        tenure != null &&
        tenure > 0) {
      final totalMonths = (tenure * unit).round().clamp(1, 600);
      final monthlyRate = apr / 1200;
      final regularEmi = monthlyRate == 0
          ? principal / totalMonths
          : (principal *
                  monthlyRate *
                  math.pow(1 + monthlyRate, totalMonths)) /
              (math.pow(1 + monthlyRate, totalMonths) - 1);

      var balance = principal;
      var month = 0;
      while (balance > 0.01 && month < 600) {
        month++;
        final interestPaid = balance * monthlyRate;
        var payment = regularEmi + extra;
        if (payment >= balance + interestPaid) {
          payment = balance + interestPaid;
        }
        final principalPaid = payment - interestPaid;
        balance = (balance - principalPaid).clamp(0.0, double.infinity);
        rows.add((
          month: month,
          payment: payment,
          principalPaid: principalPaid,
          interestPaid: interestPaid,
          balance: balance,
        ));
      }
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(14),
                    topRight: Radius.circular(14),
                  ),
                ),
                child: const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'MONTH',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'PAYMENT',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'PRINCIPAL PAID',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'INTEREST PAID',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'BALANCE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  child: Text(
                    'No repayments to display.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                )
              else
                for (final row in rows)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: _border)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${row.month}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _money(row.payment),
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _money(row.principalPaid),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: _green,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _money(row.interestPaid),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFFD97706),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _money(row.balance),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PpfProjectionTable extends StatelessWidget {
  const _PpfProjectionTable({
    required this.inputs,
    required this.hasResult,
  });

  final Map<String, String> inputs;
  final bool hasResult;

  String _money(double value) => formatCalcValue(CalcValue('', value));

  @override
  Widget build(BuildContext context) {
    final annualRaw = double.tryParse(inputs['annual']?.trim() ?? '');
    final rate = double.tryParse(inputs['rate']?.trim() ?? '');
    final years = int.tryParse(inputs['years']?.trim() ?? '');

    final rows = <({
      int year,
      double contribution,
      double interest,
      double balance,
    })>[];

    if (hasResult &&
        annualRaw != null &&
        annualRaw > 0 &&
        rate != null &&
        rate >= 0 &&
        years != null &&
        years >= 15) {
      final annual = annualRaw.clamp(0.0, 150000.0);
      var balance = 0.0;
      for (var y = 1; y <= years; y++) {
        final interest = (balance + annual) * (rate / 100);
        balance = (balance + annual) + interest;
        rows.add((
          year: y,
          contribution: annual,
          interest: interest,
          balance: balance,
        ));
      }
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(14),
                    topRight: Radius.circular(14),
                  ),
                ),
                child: const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'PERIOD ENDING',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'CONTRIBUTION',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'INTEREST / RETURNS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'ACCUMULATED BALANCE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  child: Text(
                    'No investment projections to display.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                )
              else
                for (final row in rows)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: _border)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Year ${row.year}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _money(row.contribution),
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _money(row.interest),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: _green,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _money(row.balance),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SipProjectionTable extends StatelessWidget {
  const _SipProjectionTable({
    required this.inputs,
    required this.hasResult,
  });

  final Map<String, String> inputs;
  final bool hasResult;

  String _money(double value) => formatCalcValue(CalcValue('', value));

  @override
  Widget build(BuildContext context) {
    final monthly = double.tryParse(inputs['monthly']?.trim() ?? '');
    final annualRate = double.tryParse(inputs['return']?.trim() ?? '');
    final years = int.tryParse(inputs['years']?.trim() ?? '');

    final rows = <({
      int year,
      double contribution,
      double interest,
      double balance,
    })>[];

    if (hasResult &&
        monthly != null &&
        monthly > 0 &&
        annualRate != null &&
        annualRate >= 0 &&
        years != null &&
        years > 0) {
      final monthlyRate = annualRate / 1200;
      var balance = 0.0;
      for (var y = 1; y <= years; y++) {
        var annualInterest = 0.0;
        for (var m = 0; m < 12; m++) {
          final interest = balance * monthlyRate;
          annualInterest += interest;
          balance = balance + interest + monthly;
        }
        rows.add((
          year: y,
          contribution: monthly * 12,
          interest: annualInterest,
          balance: balance,
        ));
      }
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(14),
                    topRight: Radius.circular(14),
                  ),
                ),
                child: const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'PERIOD ENDING',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'CONTRIBUTION',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'INTEREST / RETURNS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'ACCUMULATED BALANCE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  child: Text(
                    'No investment projections to display.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                )
              else
                for (final row in rows)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: _border)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Year ${row.year}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _money(row.contribution),
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _money(row.interest),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: _green,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _money(row.balance),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EpfProjectionTable extends StatelessWidget {
  const _EpfProjectionTable({
    required this.inputs,
    required this.hasResult,
  });

  final Map<String, String> inputs;
  final bool hasResult;

  String _money(double value) => formatCalcValue(CalcValue('', value));

  @override
  Widget build(BuildContext context) {
    final basic = double.tryParse(inputs['basic']?.trim() ?? '');
    final employeePct = double.tryParse(inputs['employeePct']?.trim() ?? '');
    final employerPct = double.tryParse(inputs['employerPct']?.trim() ?? '');
    final rate = double.tryParse(inputs['rate']?.trim() ?? '');
    final years = int.tryParse(inputs['years']?.trim() ?? '');

    final rows = <({
      int year,
      double contribution,
      double interest,
      double balance,
    })>[];

    if (hasResult &&
        basic != null &&
        basic > 0 &&
        employeePct != null &&
        employerPct != null &&
        rate != null &&
        rate >= 0 &&
        years != null &&
        years > 0) {
      final monthlyContribution = basic * (employeePct + employerPct) / 100;
      final monthlyRate = rate / 1200;
      var balance = 0.0;
      for (var y = 1; y <= years; y++) {
        var annualInterest = 0.0;
        for (var m = 0; m < 12; m++) {
          final interest = (balance + monthlyContribution) * monthlyRate;
          annualInterest += interest;
          balance = (balance + monthlyContribution) * (1 + monthlyRate);
        }
        rows.add((
          year: y,
          contribution: monthlyContribution * 12,
          interest: annualInterest,
          balance: balance,
        ));
      }
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(14),
                        topRight: Radius.circular(14),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Expanded(
                          child: Text(
                            'PERIOD ENDING',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'CONTRIBUTION',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'INTEREST / RETURNS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'ACCUMULATED BALANCE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      child: Text(
                        'No investment projections to display.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    )
                  else
                    for (final row in rows)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: const BoxDecoration(
                          border: Border(top: BorderSide(color: _border)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Year ${row.year}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.contribution),
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.interest),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: _green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _money(row.balance),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: _darkGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
