import 'dart:convert';

class HrPayrollRecord {
  final String id;
  final String employeeId;
  final String employeeName;
  final String month;
  final String payslipRef;
  final double baseSalary;
  final double hra;
  final double specialAllowance;
  final double bonus;
  final double overtimePay;
  final double deductions;
  final double epf;
  final double esi;
  final double tds;
  final double professionalTax;
  final double netPay;
  final String status;
  final String bankName;
  final String maskedBankAccount;
  final String paymentMode;
  final String paymentDate;
  final String referenceNo;
  final bool hasPayslip;
  final String panNumber;
  final String uanNumber;
  final String esiNumber;
  final HrPayrollLoan? embeddedLoan;
  final HrPayrollAdvance? embeddedAdvance;

  const HrPayrollRecord({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.month,
    required this.payslipRef,
    required this.baseSalary,
    required this.hra,
    required this.specialAllowance,
    required this.bonus,
    required this.overtimePay,
    required this.deductions,
    required this.epf,
    required this.esi,
    required this.tds,
    required this.professionalTax,
    required this.netPay,
    required this.status,
    required this.bankName,
    required this.maskedBankAccount,
    required this.paymentMode,
    required this.paymentDate,
    required this.referenceNo,
    required this.hasPayslip,
    this.panNumber = '',
    this.uanNumber = '',
    this.esiNumber = '',
    this.embeddedLoan,
    this.embeddedAdvance,
  });

  double get otherEarnings => hra + specialAllowance + bonus + overtimePay;
  double get grossEarnings => baseSalary + otherEarnings;
  double get totalDeductions {
    final itemized = epf + esi + tds + professionalTax;
    return deductions > 0 ? deductions : itemized;
  }

  bool get isPaid => status.trim().toLowerCase() == 'paid';

  factory HrPayrollRecord.fromJson(Map<String, dynamic> json) {
    final idStr = _str(json['id'] ?? json['payroll_id'] ?? json['payrollId']);
    final empIdStr = _str(json['employee_id'] ?? json['employeeId']);
    final monthStr = _str(json['month'] ?? json['payroll_month'] ?? json['payrollMonth']);
    final payslipUrl = _str(json['payslip_url'] ?? json['payslipUrl']);
    final rawRef = _str(
      json['payslip_ref'] ??
          json['payslipRef'] ??
          json['payslip_number'] ??
          json['payslipNumber'] ??
          json['reference'] ??
          json['slip_no'],
    );
    final rawBankAcc = _str(
      json['bank_account'] ??
          json['bankAccount'] ??
          json['account_number'] ??
          json['accountNumber'],
    );

    final base = _num(json['base_salary'] ?? json['baseSalary'] ?? json['basic_salary']);
    final hraVal = _num(json['hra'] ?? json['hra_amount'] ?? json['hraAmount']);
    final specialVal = _num(json['special_allowance'] ?? json['specialAllowance']);
    final bonusVal = _num(json['bonus'] ?? json['bonus_amount'] ?? json['bonusAmount']);
    final overtimeVal = _num(json['overtime_pay'] ?? json['overtimePay'] ?? json['overtime']);
    final epfVal = _num(
      json['epf'] ??
          json['pf'] ??
          json['employee_pf'] ??
          json['pf_deduction'] ??
          json['pfDeduction'],
    );
    final esiVal = _num(
      json['esi'] ??
          json['employee_esi'] ??
          json['esi_deduction'] ??
          json['esiDeduction'],
    );
    final tdsVal = _num(json['tds'] ?? json['tds_deduction'] ?? json['tdsDeduction']);
    final ptVal = _num(json['professional_tax'] ?? json['professionalTax'] ?? json['pt']);
    final deductionsVal = _num(json['deductions'] ?? json['total_deductions']);
    final netVal = json['net_pay'] ?? json['netPay'] ?? json['net_salary'] ?? json['amount'];

    Map<String, dynamic>? decodeNested(dynamic raw) {
      if (raw is Map<String, dynamic>) return raw;
      if (raw is Map) return Map<String, dynamic>.from(raw);
      if (raw is String && raw.trim().startsWith('{')) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) return Map<String, dynamic>.from(decoded);
        } catch (_) {}
      }
      return null;
    }

    final empNameStr = _str(
      json['employee_name'] ?? json['employeeName'] ?? json['name'],
      fallback: empIdStr.isNotEmpty ? 'Employee #$empIdStr' : 'Unknown',
    );
    final loanMap = decodeNested(json['loans_data'] ?? json['loansData']);
    final parsedLoan = loanMap != null
        ? HrPayrollLoan.fromJson(
            {...loanMap, 'id': loanMap['id'] ?? 'loan_$idStr'},
            fallbackEmployeeName: empNameStr,
            fallbackEmployeeId: empIdStr,
          )
        : null;
    final advMap = decodeNested(json['advances_data'] ?? json['advancesData']);
    final parsedAdvance = advMap != null
        ? HrPayrollAdvance.fromJson(
            {...advMap, 'id': advMap['id'] ?? 'adv_$idStr'},
            fallbackEmployeeName: empNameStr,
            fallbackEmployeeId: empIdStr,
          )
        : null;

    final computedGross = base + hraVal + specialVal + bonusVal + overtimeVal;
    final effectiveDeductions =
        deductionsVal > 0 ? deductionsVal : (epfVal + esiVal + tdsVal + ptVal);
    final resolvedNet = netVal != null
        ? _num(netVal)
        : (computedGross - effectiveDeductions);

    return HrPayrollRecord(
      id: idStr,
      employeeId: empIdStr,
      employeeName: _str(
        json['employee_name'] ?? json['employeeName'] ?? json['name'],
        fallback: empIdStr.isNotEmpty ? 'Employee #$empIdStr' : 'Unknown',
      ),
      month: monthStr,
      payslipRef: rawRef.isNotEmpty ? rawRef : (idStr.isNotEmpty ? '#$idStr' : '—'),
      baseSalary: base,
      hra: hraVal,
      specialAllowance: specialVal,
      bonus: bonusVal,
      overtimePay: overtimeVal,
      deductions: deductionsVal,
      epf: epfVal,
      esi: esiVal,
      tds: tdsVal,
      professionalTax: ptVal,
      netPay: resolvedNet,
      status: _str(json['status'], fallback: 'pending'),
      bankName: _str(json['bank_name'] ?? json['bankName']),
      maskedBankAccount: _maskAccount(rawBankAcc),
      paymentMode: _str(json['payment_mode'] ?? json['paymentMode']),
      paymentDate: _str(json['payment_date'] ?? json['paymentDate']),
      referenceNo: _str(json['reference_no'] ?? json['referenceNo']),
      hasPayslip: rawRef.isNotEmpty ||
          payslipUrl.isNotEmpty ||
          json['payslip_generated'] == true,
      panNumber: _str(json['pan_number'] ?? json['panNumber']),
      uanNumber: _str(json['uan_number'] ?? json['uanNumber']),
      esiNumber: _str(json['esi_number'] ?? json['esiNumber']),
      embeddedLoan: parsedLoan,
      embeddedAdvance: parsedAdvance,
    );
  }

  HrPayrollRecord copyWith({
    String? status,
    double? bonus,
    double? deductions,
    double? netPay,
    String? paymentMode,
    String? paymentDate,
    String? referenceNo,
  }) {
    return HrPayrollRecord(
      id: id,
      employeeId: employeeId,
      employeeName: employeeName,
      month: month,
      payslipRef: payslipRef,
      baseSalary: baseSalary,
      hra: hra,
      specialAllowance: specialAllowance,
      bonus: bonus ?? this.bonus,
      overtimePay: overtimePay,
      deductions: deductions ?? this.deductions,
      epf: epf,
      esi: esi,
      tds: tds,
      professionalTax: professionalTax,
      netPay: netPay ?? this.netPay,
      status: status ?? this.status,
      bankName: bankName,
      maskedBankAccount: maskedBankAccount,
      paymentMode: paymentMode ?? this.paymentMode,
      paymentDate: paymentDate ?? this.paymentDate,
      referenceNo: referenceNo ?? this.referenceNo,
      hasPayslip: hasPayslip,
    );
  }
}

class HrPayrollProcessResult {
  final int processedCount;
  final List<HrPayrollRecord> records;

  const HrPayrollProcessResult({
    required this.processedCount,
    required this.records,
  });
}

class HrPayrollLoan {
  final String id;
  final String employeeId;
  final String employeeName;
  final double amount;
  final int emiMonths;
  final double interestRate;
  final double emiAmount;
  final double remainingBalance;
  final String status;

  const HrPayrollLoan({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.amount,
    required this.emiMonths,
    required this.interestRate,
    required this.emiAmount,
    required this.remainingBalance,
    required this.status,
  });

  factory HrPayrollLoan.fromJson(
    Map<String, dynamic> json, {
    String fallbackEmployeeName = '',
    String fallbackEmployeeId = '',
    int fallbackMonths = 0,
    double fallbackInterestRate = 0,
  }) {
    final amountVal = _num(json['amount'] ?? json['loan_amount']);
    final monthsVal = _int(
      json['emi_months'] ??
          json['emiMonths'] ??
          json['tenure_months'] ??
          json['deduction_months'],
    );
    final effectiveMonths = monthsVal > 0 ? monthsVal : fallbackMonths;
    final emiVal = _num(json['emi_amount'] ?? json['emiAmount'] ?? json['monthly_emi']);
    final remVal = json['remaining_balance'] ?? json['remainingBalance'];

    return HrPayrollLoan(
      id: _str(json['id'] ?? json['loan_id']),
      employeeId: _str(json['employee_id'] ?? json['employeeId'], fallback: fallbackEmployeeId),
      employeeName: _str(
        json['employee_name'] ?? json['employeeName'],
        fallback: fallbackEmployeeName,
      ),
      amount: amountVal,
      emiMonths: effectiveMonths,
      interestRate: json['interest_rate'] != null
          ? _num(json['interest_rate'])
          : fallbackInterestRate,
      emiAmount: emiVal,
      remainingBalance: remVal != null ? _num(remVal) : amountVal,
      status: _str(json['status'], fallback: 'Active'),
    );
  }
}

class HrPayrollAdvance {
  final String id;
  final String employeeId;
  final String employeeName;
  final double amount;
  final String reason;
  final String recoveryMonth;
  final DateTime disbursalDate;
  final String status;

  const HrPayrollAdvance({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.amount,
    required this.reason,
    required this.recoveryMonth,
    required this.disbursalDate,
    required this.status,
  });

  factory HrPayrollAdvance.fromJson(
    Map<String, dynamic> json, {
    String fallbackEmployeeName = '',
    String fallbackEmployeeId = '',
    String fallbackReason = '',
    String fallbackRecoveryMonth = '',
  }) {
    final rawDate = _str(
      json['disbursal_date'] ??
          json['disbursalDate'] ??
          json['created_at'] ??
          json['createdAt'],
    );
    final parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();

    return HrPayrollAdvance(
      id: _str(json['id'] ?? json['advance_id']),
      employeeId: _str(json['employee_id'] ?? json['employeeId'], fallback: fallbackEmployeeId),
      employeeName: _str(
        json['employee_name'] ?? json['employeeName'],
        fallback: fallbackEmployeeName,
      ),
      amount: _num(json['amount'] ?? json['advance_amount'] ?? json['advanceAmount']),
      reason: _str(json['reason'], fallback: fallbackReason),
      recoveryMonth: _str(
        json['recovery_month'] ?? json['recoveryMonth'],
        fallback: fallbackRecoveryMonth,
      ),
      disbursalDate: parsedDate,
      status: _str(json['status'], fallback: 'Disbursed'),
    );
  }
}

String _str(dynamic value, {String fallback = ''}) {
  if (value == null) return fallback;
  final s = value.toString().trim();
  return s.isEmpty ? fallback : s;
}

double _num(dynamic value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().trim()) ?? 0;
}

int _int(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim()) ?? 0;
}

String _maskAccount(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  if (trimmed.length <= 4) return 'XXXX$trimmed';
  return 'XXXX-${trimmed.substring(trimmed.length - 4)}';
}
