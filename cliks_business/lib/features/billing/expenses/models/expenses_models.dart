// Expenses-specific data models mapped strictly from backend API contracts.
// No hardcoded or dummy financial values are generated anywhere in these models.

import 'dart:convert';

double _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9.-]'), '');
    return double.tryParse(cleaned) ?? 0.0;
  }
  return 0.0;
}

String _toStr(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString();
}

double? _parseNumericOrNull(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        trimmed.toLowerCase() == 'null' ||
        trimmed.toLowerCase() == 'true' ||
        trimmed.toLowerCase() == 'false') {
      return null;
    }
    final cleaned = trimmed.replaceAll(RegExp(r'[^0-9.-]'), '');
    if (cleaned.isEmpty || cleaned == '-' || cleaned == '.') return null;
    return double.tryParse(cleaned);
  }
  return null;
}

String _firstNonEmpty(List<dynamic> values, [String fallback = '']) {
  for (final v in values) {
    if (v == null) continue;
    final s = v.toString().trim();
    if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
  }
  return fallback;
}

String _currentMonthLabel() {
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final now = DateTime.now();
  return '${months[now.month - 1]} ${now.year}';
}

List<Map<String, dynamic>> extractExpensesJsonList(
  dynamic data, [
  List<String> keys = const ['items', 'records', 'rows', 'list', 'data'],
]) {
  if (data is List) {
    return data.whereType<Map<String, dynamic>>().toList();
  }
  if (data is Map<String, dynamic>) {
    for (final key in keys) {
      final v = data[key];
      if (v is List) {
        return v.whereType<Map<String, dynamic>>().toList();
      }
    }
  }
  return const [];
}

class ExpenseApiRecord {
  final String id;
  final String voucherNo;
  final String date;
  final String category;
  final String title;
  final String description;
  final String payee;
  final double subtotal;
  final String gstRate;
  final double gstAmount;
  final double itcClaim;
  final double totalPaid;
  final String paymentMode;
  final String ref;
  final String status;

  const ExpenseApiRecord({
    required this.id,
    required this.voucherNo,
    required this.date,
    required this.category,
    required this.title,
    required this.description,
    required this.payee,
    required this.subtotal,
    required this.gstRate,
    required this.gstAmount,
    required this.itcClaim,
    required this.totalPaid,
    required this.paymentMode,
    required this.ref,
    this.status = 'Completed',
  });

  factory ExpenseApiRecord.fromJson(Map<String, dynamic> json) {
    final idStr = _toStr(json['id'] ?? json['_id']);
    final amountVal = _toDouble(
      json['total_paid'] ??
          json['totalPaid'] ??
          json['total_amount'] ??
          json['totalAmount'] ??
          json['amount'] ??
          json['expense_amount'] ??
          json['expenseAmount'] ??
          json['net_amount'],
    );
    final hasSubtotal = json.containsKey('subtotal') ||
        json.containsKey('gst_subtotal') ||
        json.containsKey('base_amount') ||
        json.containsKey('baseAmount');
    final subtotalVal = hasSubtotal
        ? _toDouble(
            json['subtotal'] ??
                json['gst_subtotal'] ??
                json['base_amount'] ??
                json['baseAmount'],
          )
        : amountVal;
    final gstAmt = _toDouble(
      json['gst_amount'] ??
          json['gstAmount'] ??
          json['tax_amount'] ??
          json['taxAmount'],
    );
    final rawItcEligible = json['itc_eligible'] ?? json['is_itc_eligible'];
    final isItcEligible = rawItcEligible == true ||
        rawItcEligible?.toString().toLowerCase() == 'true' ||
        rawItcEligible == 1;
    final rawItcVal = _toDouble(
      json['itc_claim'] ??
          json['itcClaim'] ??
          json['itc_claimable'] ??
          json['itc_amount'] ??
          json['itc'],
    );
    final itcVal = rawItcVal > 0
        ? rawItcVal
        : (isItcEligible && gstAmt > 0 ? gstAmt : 0.0);
    final totalVal = json.containsKey('total_paid') ||
            json.containsKey('totalPaid') ||
            json.containsKey('total_amount') ||
            json.containsKey('totalAmount')
        ? _toDouble(
            json['total_paid'] ??
                json['totalPaid'] ??
                json['total_amount'] ??
                json['totalAmount'],
          )
        : (amountVal > 0 ? amountVal : subtotalVal + gstAmt);

    final rawTitle = _toStr(
      json['title'] ?? json['name'] ?? json['subcategory'],
    );
    final rawDesc = _toStr(
      json['description'] ??
          json['expense_description'] ??
          json['notes'] ??
          json['subcategory'],
      rawTitle,
    );
    final rawVoucher = _toStr(
      json['voucher_no'] ?? json['voucherNo'] ?? json['voucher_number'],
      idStr.isNotEmpty ? 'EXP-$idStr' : '',
    );
    final rawCat = _toStr(
      json['category'] ?? json['category_name'] ?? json['expense_category'],
      'General',
    );
    final rawPayee = _toStr(
      json['payee'] ??
          json['payee_name'] ??
          json['merchant'] ??
          json['merchant_name'] ??
          json['vendor'] ??
          json['vendor_name'] ??
          json['party_name'],
      '—',
    );

    return ExpenseApiRecord(
      id: idStr,
      voucherNo: rawVoucher,
      date: _toStr(json['date'] ?? json['expense_date'] ?? json['created_at']),
      category: rawCat.isNotEmpty ? rawCat : 'General',
      title: rawTitle.isNotEmpty ? rawTitle : rawDesc,
      description: rawDesc,
      payee: rawPayee.isNotEmpty ? rawPayee : '—',
      subtotal: subtotalVal,
      gstRate: _toStr(
        json['gst_rate'] ?? json['gstRate'] ?? json['gst_treatment'],
        isItcEligible ? 'Eligible' : '0% Excluded',
      ),
      gstAmount: gstAmt,
      itcClaim: itcVal,
      totalPaid: totalVal,
      paymentMode: _toStr(
        json['payment_mode'] ??
            json['paymentMode'] ??
            json['payment_method'] ??
            json['mode'],
        'UPI',
      ),
      ref: _toStr(
        json['reference'] ?? json['ref'] ?? json['upi_ref'] ?? json['upi_reference'],
      ),
      status: _toStr(json['status'], 'Completed'),
    );
  }
}

class RecurringExpenseModel {
  final String id;
  final String title;
  final String vendor;
  final String category;
  final String frequency;
  final String nextDueDate;
  final String status;
  final String autoPost;
  final double amount;

  const RecurringExpenseModel({
    required this.id,
    required this.title,
    required this.vendor,
    required this.category,
    required this.frequency,
    required this.nextDueDate,
    required this.status,
    required this.autoPost,
    required this.amount,
  });

  bool get isActiveMonthly =>
      status.toLowerCase() == 'active' && frequency.toLowerCase() == 'monthly';

  factory RecurringExpenseModel.fromJson(Map<String, dynamic> json) {
    final autoRaw =
        json['auto_create'] ?? json['auto_post'] ?? json['autoPost'];
    final autoStr = autoRaw is bool
        ? (autoRaw ? 'ACTIVE' : 'MANUAL')
        : _firstNonEmpty([autoRaw], 'ACTIVE');

    final parsedExpenseAmt = _parseNumericOrNull(json['expense_amount']);
    final parsedAmt = _parseNumericOrNull(
      json['amount'] ?? json['cost'] ?? json['recurring_cost'],
    );
    final resolvedAmount = (parsedExpenseAmt != null && parsedExpenseAmt > 0)
        ? parsedExpenseAmt
        : (parsedAmt ?? parsedExpenseAmt ?? 0.0);

    return RecurringExpenseModel(
      id: _toStr(json['id'] ?? json['_id']),
      title: _firstNonEmpty(
        [json['subscription_name'], json['title'], json['name']],
        'Subscription',
      ),
      vendor: _firstNonEmpty(
        [json['payee_name'], json['vendor'], json['merchant'], json['payee']],
        '—',
      ),
      category: _firstNonEmpty(
        [json['category_name'], json['category']],
        'General',
      ),
      frequency: _firstNonEmpty(
        [json['recurring_type'], json['frequency']],
        'monthly',
      ),
      nextDueDate: _firstNonEmpty(
        [json['next_due_date'], json['nextDueDate']],
      ),
      status: _firstNonEmpty(
        [json['recurring_status'], json['status']],
        'ACTIVE',
      ).toUpperCase(),
      autoPost: autoStr.toUpperCase(),
      amount: resolvedAmount,
    );
  }
}

class BudgetTeamMemberModel {
  final String employeeId;
  final String name;
  final double? salary;
  final double quota;
  final double allocatedBudget;
  final double spent;

  const BudgetTeamMemberModel({
    this.employeeId = '',
    required this.name,
    this.salary,
    this.quota = 0.0,
    this.allocatedBudget = 0.0,
    this.spent = 0.0,
  });

  factory BudgetTeamMemberModel.fromJson(Map<String, dynamic> json) {
    final quotaVal = _toDouble(
      json['quota'] ?? json['allocated_budget'] ?? json['allocatedBudget'],
    );
    final allocVal = _toDouble(
      json['allocated_budget'] ?? json['allocatedBudget'] ?? json['quota'],
    );
    return BudgetTeamMemberModel(
      employeeId: _firstNonEmpty(
        [json['employee_id'], json['employeeId'], json['id']],
      ),
      name: _firstNonEmpty(
        [json['name'], json['employee_name'], json['employeeName']],
        'Member',
      ),
      salary: _parseNumericOrNull(json['salary']),
      quota: quotaVal > 0 ? quotaVal : allocVal,
      allocatedBudget: allocVal > 0 ? allocVal : quotaVal,
      spent: _toDouble(
        json['spent'] ?? json['spent_amount'] ?? json['actual_spent'],
      ),
    );
  }

  Map<String, dynamic> toJson({double? overrideQuota}) {
    final q = overrideQuota ?? (allocatedBudget > 0 ? allocatedBudget : quota);
    return {
      if (employeeId.isNotEmpty) 'employee_id': employeeId,
      'name': name,
      if (salary != null) 'salary': salary,
      'quota': q,
      'allocated_budget': q,
      'spent': spent,
    };
  }
}

class ExpenseBudgetModel {
  final String id;
  final String categoryGroup;
  final String budgetMonth;
  final String period;
  final String teamMembers;
  final List<BudgetTeamMemberModel> members;
  final double monthlyBudget;
  final double carriedForward;
  final bool carryForward;
  final double effectiveLimit;
  final double actualSpent;
  final double remainingBalance;
  final String status;

  const ExpenseBudgetModel({
    required this.id,
    required this.categoryGroup,
    required this.budgetMonth,
    required this.period,
    required this.teamMembers,
    this.members = const [],
    required this.monthlyBudget,
    required this.carriedForward,
    this.carryForward = false,
    required this.effectiveLimit,
    required this.actualSpent,
    required this.remainingBalance,
    required this.status,
  });

  factory ExpenseBudgetModel.fromJson(Map<String, dynamic> json) {
    final limit = _toDouble(
      json['limit_amount'] ??
          json['monthly_budget'] ??
          json['monthlyBudget'] ??
          json['budget_limit'] ??
          json['budgetLimit'] ??
          json['limit'] ??
          json['amount'],
    );
    final carried = _parseNumericOrNull(
          json['carried_forward'] ??
              json['carriedForward'] ??
              json['carried_forward_amount'] ??
              json['rollover_amount'],
        ) ??
        0.0;
    final cfRaw = json['carry_forward'] ?? json['carryForward'];
    final carryForwardFlag = cfRaw == true ||
        cfRaw == 1 ||
        cfRaw?.toString().trim().toLowerCase() == 'true' ||
        cfRaw?.toString().trim() == '1';

    final explicitEffective = _parseNumericOrNull(
      json['effective_limit'] ??
          json['effectiveLimit'] ??
          json['effective_balance'] ??
          json['effectiveBalance'],
    );
    final effective = (explicitEffective != null &&
            (explicitEffective > 0 || limit == 0))
        ? explicitEffective
        : (limit + carried);

    final spent = _toDouble(
      json['actual_spent'] ??
          json['actualSpent'] ??
          json['spent_amount'] ??
          json['spentAmount'] ??
          json['utilized_amount'] ??
          json['spent'],
    );

    final explicitRemaining = _parseNumericOrNull(
      json['remaining_balance'] ??
          json['remainingBalance'] ??
          json['remaining_budget'] ??
          json['remainingBudget'],
    );
    final remaining = explicitRemaining ??
        (effective - spent).clamp(0.0, double.infinity);

    final rawMembers = json['team_members'] ?? json['teamMembers'];
    final parsedMembers = <BudgetTeamMemberModel>[];
    String teamMembersSummary = '';
    if (rawMembers is List) {
      for (final item in rawMembers) {
        if (item is Map<String, dynamic>) {
          parsedMembers.add(BudgetTeamMemberModel.fromJson(item));
        } else if (item is Map) {
          parsedMembers.add(
            BudgetTeamMemberModel.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
      if (parsedMembers.isNotEmpty) {
        teamMembersSummary = parsedMembers.map((m) => m.name).join(', ');
      }
    } else if (rawMembers is String) {
      final trimmed = rawMembers.trim();
      if (trimmed.startsWith('[')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is List) {
            for (final item in decoded.whereType<Map>()) {
              parsedMembers.add(
                BudgetTeamMemberModel.fromJson(Map<String, dynamic>.from(item)),
              );
            }
          }
        } catch (_) {}
      }
      teamMembersSummary = parsedMembers.isNotEmpty
          ? parsedMembers.map((m) => m.name).join(', ')
          : (trimmed.toLowerCase() == 'null' ? '' : trimmed);
    }

    final rawPeriod = _firstNonEmpty([json['period']], 'monthly');
    final rawMonth = _firstNonEmpty([
      json['budget_month'],
      json['budgetMonth'],
      if (rawPeriod.toLowerCase() != 'monthly') rawPeriod,
    ], _currentMonthLabel());

    return ExpenseBudgetModel(
      id: _firstNonEmpty([json['id'], json['_id']]),
      categoryGroup: _firstNonEmpty(
        [
          json['category_name'],
          json['categoryName'],
          json['category'],
          json['category_group'],
          json['categoryGroup'],
          json['department'],
          json['team_name'],
        ],
        'General',
      ),
      budgetMonth: rawMonth,
      period: rawPeriod,
      teamMembers: teamMembersSummary,
      members: parsedMembers,
      monthlyBudget: limit,
      carriedForward: carried,
      carryForward: carryForwardFlag,
      effectiveLimit: effective,
      actualSpent: spent,
      remainingBalance: remaining,
      status: _firstNonEmpty(
        [json['alert_status'], json['alertStatus'], json['status']],
        spent > effective && effective > 0 ? 'EXCEEDED' : 'OPTIMAL',
      ).toUpperCase(),
    );
  }
}

class ExpenseClaimModel {
  final String id;
  final String claimId;
  final String employeeId;
  final String employeeName;
  final String description;
  final String date;
  final String time;
  final double amount;
  final String receipt;
  final String status;

  const ExpenseClaimModel({
    required this.id,
    required this.claimId,
    required this.employeeId,
    required this.employeeName,
    required this.description,
    required this.date,
    required this.time,
    required this.amount,
    required this.receipt,
    required this.status,
  });

  factory ExpenseClaimModel.fromJson(Map<String, dynamic> json) {
    final idStr = _toStr(json['id'] ?? json['_id']);
    final empObj = json['employee'];
    final empName = empObj is Map<String, dynamic>
        ? _toStr(empObj['name'] ?? empObj['full_name'], 'Employee')
        : _toStr(json['employee_name'] ?? json['employeeName'] ?? json['employee'], 'Employee');
    final empId = _toStr(
      json['employee_id'] ??
          json['employeeId'] ??
          json['employee_code'] ??
          (empObj is Map ? empObj['id'] : null),
    );
    final travelExp = _toStr(json['travel_expense']);
    final descFallback =
        _toStr(json['description'] ?? json['purpose'] ?? json['title']);

    return ExpenseClaimModel(
      id: idStr,
      claimId: _toStr(json['claim_id'] ?? json['claimId'], idStr),
      employeeId: empId,
      employeeName: empName,
      description: travelExp.isNotEmpty ? travelExp : descFallback,
      date: _toStr(
        json['date'] ??
            json['expense_date'] ??
            json['lodge_date'] ??
            json['created_at'],
      ),
      time: _toStr(json['time']),
      amount: _toDouble(json['claim_amount'] ?? json['amount']),
      receipt: _toStr(
        json['receipt'] ??
            json['proof_file_name'] ??
            json['supporting_documents'] ??
            json['receipt_ref'],
      ),
      status: _toStr(
        json['status'] ?? json['reimbursement_status'],
        'PENDING APPROVAL',
      ).toUpperCase(),
    );
  }
}

class StaffEmployeeModel {
  final String id;
  final String name;
  final String role;
  final String email;
  final String phone;

  const StaffEmployeeModel({
    required this.id,
    required this.name,
    this.role = '',
    this.email = '',
    this.phone = '',
  });

  factory StaffEmployeeModel.fromJson(Map<String, dynamic> json) {
    return StaffEmployeeModel(
      id: _toStr(json['id'] ?? json['_id'] ?? json['employee_id']),
      name: _toStr(json['name'] ?? json['full_name'] ?? json['employee_name'], 'Employee'),
      role: _toStr(json['role'] ?? json['designation'] ?? json['department']),
      email: _toStr(json['email']),
      phone: _toStr(json['phone'] ?? json['mobile']),
    );
  }
}
