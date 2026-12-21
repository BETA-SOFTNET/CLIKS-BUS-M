
import 'dart:math' as math;

class EmiScheduleException implements Exception {
  final String message;

  const EmiScheduleException(this.message);

  @override
  String toString() => message;
}

class EmiPaymentRow {
  final int month;
  final double emi;
  final double principalPaid;
  final double interestPaid;
  final double remainingBalance;

  const EmiPaymentRow({
    required this.month,
    required this.emi,
    required this.principalPaid,
    required this.interestPaid,
    required this.remainingBalance,
  });
}

class EmiSchedule {
  final int months;
  final double monthlyEmi;
  final double totalInterest;
  final double totalRepayment;
  final List<EmiPaymentRow> rows;

  const EmiSchedule({
    required this.months,
    required this.monthlyEmi,
    required this.totalInterest,
    required this.totalRepayment,
    required this.rows,
  });
}

class EmiScheduleService {
  const EmiScheduleService();

  // unit:
  // 0 = Months
  // 1 = Years

  static int monthsFromTenure(
    double tenure,
    double unit,
  ) {
    if (!tenure.isFinite || (unit != 0 && unit != 1)) {
      throw const EmiScheduleException(
        'Enter a valid loan tenure and unit.',
      );
    }

    final double rawMonths =
        unit == 1 ? tenure * 12 : tenure;

    if (!rawMonths.isFinite ||
        rawMonths < 1 ||
        rawMonths > 600) {
      throw const EmiScheduleException(
        'Loan tenure must be between 1 and 600 months.',
      );
    }

    final int months = rawMonths.round();

    if ((rawMonths - months).abs() > 0.00001) {
      throw const EmiScheduleException(
        'Tenure must represent whole months. '
        'Example: 5.5 years = 66 months.',
      );
    }

    return months;
  }

  EmiSchedule calculate({
    required double principal,
    required double annualRate,
    required double tenure,
    required double unit,
  }) {
    // Validate loan amount
    if (!principal.isFinite ||
        principal <= 0 ||
        principal > 1e12) {
      throw const EmiScheduleException(
        'Loan amount must be greater than zero '
        'and within supported limits.',
      );
    }

    // Validate annual interest rate
    if (!annualRate.isFinite ||
        annualRate < 0 ||
        annualRate > 100) {
      throw const EmiScheduleException(
        'Interest rate must be between 0% and 100%.',
      );
    }

    // Convert entered tenure into months
    final int months = monthsFromTenure(
      tenure,
      unit,
    );

    final double monthlyRate = annualRate / 1200;

    double monthlyEmi;

    // Calculate fixed monthly EMI
    if (monthlyRate == 0) {
      monthlyEmi = principal / months;
    } else {
      final double discount = math.pow(
        1 + monthlyRate,
        -months,
      ).toDouble();

      final double denominator = 1 - discount;

      // Handle extremely small rates safely
      if (denominator <= 1e-12) {
        monthlyEmi = principal / months;
      } else {
        monthlyEmi =
            principal * monthlyRate / denominator;
      }
    }

    if (!monthlyEmi.isFinite || monthlyEmi <= 0) {
      throw const EmiScheduleException(
        'Unable to calculate EMI. Check your inputs.',
      );
    }

    double remainingBalance = principal;
    double totalInterest = 0;
    double totalRepayment = 0;

    final List<EmiPaymentRow> paymentRows = [];

    // Generate ALL monthly payments
    for (int month = 1; month <= months; month++) {
      final double interestPaid =
          remainingBalance * monthlyRate;

      final double amountDue =
          remainingBalance + interestPaid;

      // Final EMI clears the remaining loan balance
      final double emi = month == months
          ? amountDue
          : math.min(monthlyEmi, amountDue);

      final double principalPaid = math.max(
        0.0,
        emi - interestPaid,
      );

      remainingBalance = math.max(
        0.0,
        remainingBalance - principalPaid,
      );

      // Clear tiny floating-point residuals
      if (remainingBalance < 1e-8) {
        remainingBalance = 0;
      }

      totalInterest += interestPaid;
      totalRepayment += emi;

      if (!remainingBalance.isFinite ||
          !totalInterest.isFinite ||
          !totalRepayment.isFinite) {
        throw const EmiScheduleException(
          'Calculation exceeded supported limits.',
        );
      }

      paymentRows.add(
        EmiPaymentRow(
          month: month,
          emi: emi,
          principalPaid: principalPaid,
          interestPaid: interestPaid,
          remainingBalance: remainingBalance,
        ),
      );
    }

    return EmiSchedule(
      months: months,
      monthlyEmi: monthlyEmi,
      totalInterest: totalInterest,
      totalRepayment: totalRepayment,
      rows: List<EmiPaymentRow>.unmodifiable(
        paymentRows,
      ),
    );
  }

  // Read values from your Riverpod form state
  EmiSchedule fromInputs(
    Map<String, String> inputs,
  ) {
    double read(String key, {String? fallback}) {
      final String raw = inputs[key] ?? fallback ?? '';

      final double? value = double.tryParse(
        raw.trim().replaceAll(',', ''),
      );

      if (value == null || !value.isFinite) {
        throw EmiScheduleException(
          'Enter a valid value for $key.',
        );
      }

      return value;
    }

    return calculate(
      principal: read('principal'),
      annualRate: read('apr'),
      tenure: read('tenure'),
      unit: read('unit', fallback: '1'),
    );
  }
}
