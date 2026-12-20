import '../models/expenses_models.dart';
import '../services/expenses_api_service.dart';

/// Repository mapping all 18 documented Books -> Finance -> Expenses endpoints.
class ExpensesRepository {
  final ExpensesApiService _api;

  ExpensesRepository({ExpensesApiService? apiService})
      : _api = apiService ?? ExpensesApiService();

  // A. Expenses Registry
  Future<List<ExpenseApiRecord>> getExpenses({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/expenses',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractExpensesJsonList(
      data,
      const ['expenses', 'items', 'records', 'rows'],
    ).map(ExpenseApiRecord.fromJson).toList();
  }

  Future<ExpenseApiRecord> createExpense({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/expenses',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return ExpenseApiRecord.fromJson(data);
    }
    return ExpenseApiRecord.fromJson(payload);
  }

  // B. Department Budgets
  Future<List<ExpenseBudgetModel>> getBudgets({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/expenses/budgets',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractExpensesJsonList(
      data,
      const ['budgets', 'items', 'records', 'rows'],
    ).map(ExpenseBudgetModel.fromJson).toList();
  }

  Future<ExpenseBudgetModel> createBudget({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/expenses/budgets',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return ExpenseBudgetModel.fromJson(data);
    }
    return ExpenseBudgetModel.fromJson(payload);
  }

  Future<ExpenseBudgetModel> updateBudget({
    required String budgetId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.put(
      '/expenses/budgets/$budgetId',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return ExpenseBudgetModel.fromJson(data);
    }
    return ExpenseBudgetModel.fromJson(payload);
  }

  Future<void> deleteBudget({
    required String budgetId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.delete(
      '/expenses/budgets/$budgetId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // C. Staff Reimbursement Claims
  Future<List<ExpenseClaimModel>> getClaims({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/expenses/reimbursements',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractExpensesJsonList(
      data,
      const ['reimbursements', 'claims', 'items', 'records', 'rows'],
    ).map(ExpenseClaimModel.fromJson).toList();
  }

  Future<ExpenseClaimModel> createClaim({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    dynamic data;
    try {
      data = await _api.post(
        '/expenses/reimburse',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    } on ExpensesApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      data = await _api.post(
        '/expenses/reimbursements',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
    }
    if (data is Map<String, dynamic>) {
      return ExpenseClaimModel.fromJson(data);
    }
    return ExpenseClaimModel.fromJson(payload);
  }

  Future<void> approveClaim({
    required String claimId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.post(
      '/expenses/claims/$claimId/approve',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<void> rejectClaim({
    required String claimId,
    required String reason,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.post(
      '/expenses/claims/$claimId/reject',
      body: {'reason': reason},
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<void> payClaim({
    required String claimId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.post(
      '/expenses/claims/$claimId/pay',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<void> deleteClaim({
    required String claimId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.delete(
      '/expenses/claims/$claimId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // D. Recurring Subscriptions
  Future<List<RecurringExpenseModel>> getRecurring({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/expenses/recurring',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractExpensesJsonList(
      data,
      const ['recurring', 'subscriptions', 'items', 'records', 'rows'],
    ).map(RecurringExpenseModel.fromJson).toList();
  }

  Future<RecurringExpenseModel> createRecurring({
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/expenses/recurring',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return RecurringExpenseModel.fromJson(data);
    }
    return RecurringExpenseModel.fromJson(payload);
  }

  Future<RecurringExpenseModel> updateRecurring({
    required String recurringId,
    required Map<String, dynamic> payload,
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.put(
      '/expenses/recurring/$recurringId',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic>) {
      return RecurringExpenseModel.fromJson(data);
    }
    return RecurringExpenseModel.fromJson(payload);
  }

  Future<void> deleteRecurring({
    required String recurringId,
    String? accountEmail,
    String? branchId,
  }) async {
    await _api.delete(
      '/expenses/recurring/$recurringId',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<String> sendRecurringReminder({
    required String recurringId,
    String channel = 'whatsapp',
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.post(
      '/expenses/recurring/$recurringId/send-reminder',
      body: {'channel': channel},
      accountEmail: accountEmail,
      branchId: branchId,
    );
    if (data is Map<String, dynamic> && data['message'] != null) {
      return data['message'].toString();
    }
    return 'Reminder sent via $channel';
  }

  // E. Employees
  Future<List<StaffEmployeeModel>> getEmployees({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _api.get(
      '/staffing/employees',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return extractExpensesJsonList(
      data,
      const ['employees', 'staff', 'items', 'records', 'rows'],
    ).map(StaffEmployeeModel.fromJson).toList();
  }
}
