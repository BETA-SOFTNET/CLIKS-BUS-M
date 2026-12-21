
import 'package:flutter/material.dart';

enum CalculatorCategory {
  loanDebt,
  savingsInvestment,
  taxSalary,
  financialPlanning,
  dailyFinance,
}

extension CalculatorCategoryExtension on CalculatorCategory {
  String get title {
    switch (this) {
      case CalculatorCategory.loanDebt:
        return 'Loan & Debt';
      case CalculatorCategory.savingsInvestment:
        return 'Savings & Investment';
      case CalculatorCategory.taxSalary:
        return 'Tax & Salary';
      case CalculatorCategory.financialPlanning:
        return 'Financial Planning';
      case CalculatorCategory.dailyFinance:
        return 'Daily Finance';
    }
  }
}

class CalculatorTopic {
  final String id;
  final String title;
  final String description;
  final CalculatorCategory category;
  final IconData icon;

  const CalculatorTopic({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.icon,
  });
}
