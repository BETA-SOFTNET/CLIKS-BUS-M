import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/calculators_definition.dart';
import '../../core/math_utils.dart';
import '../../../models/calculators.dart';

CalcResult calculateRetirement(Map<String, double> v) {
  final age = v['age']!.toInt();
  final retire = v['retire']!.toInt();
  final duration = v['duration']!.toInt();
  if (retire <= age) {
    throw const CalculatorValidationException(
      'Retirement Age must be greater than Current Age.',
    );
  }
  final before = retire - age;
  final months = before * 12;
  final existing = v['current'] ?? 0;
  final monthly = v['monthly'] ?? 0;
  final preReturn = v['preReturn'] ?? 0;
  final inflation = v['inflation'] ?? 0;
  final postReturn = v['postReturn'] ?? 0;

  final expenseAtRet = v['expenses']! * power(1 + inflation / 100, before);
  // Required corpus assuming monthly withdrawals rising with inflation
  var needed = 0.0;
  final monthlyPostRate = postReturn / 1200;
  final monthlyInfRate = inflation / 1200;
  for (var m = 1; m <= duration * 12; m++) {
    final w = expenseAtRet * power(1 + monthlyInfRate, m - 1);
    needed += w / power(1 + monthlyPostRate, m);
  }

  final estimatedCorpus = futureValueMonthly(
    monthly,
    preReturn,
    months,
    opening: existing,
  );
  final totalInvested = existing + (monthly * months);
  final estimatedReturns = estimatedCorpus - totalInvested;
  final surplusOrShortfall = estimatedCorpus - needed;

  final fvExisting = existing * power(1 + preReturn / 1200, months);
  final gap = nonNegative(needed - fvExisting);
  double requiredMonthly = 0.0;
  if (gap > 0 && months > 0) {
    final r = preReturn / 1200;
    if (r <= 0) {
      requiredMonthly = gap / months;
    } else {
      requiredMonthly = gap * r / (power(1 + r, months) - 1);
    }
  }

  return CalcResult(
    [
      CalcValue(
        'Years Until Retirement',
        before.toDouble(),
        type: CalcValueType.integer,
      ),
      CalcValue('Estimated Retirement Corpus', estimatedCorpus),
      CalcValue('Required Retirement Corpus', needed),
      CalcValue('Total Invested Amount', totalInvested),
      CalcValue('Estimated Investment Returns', estimatedReturns),
      CalcValue(
        'Inflation-Adjusted Monthly Retirement Expenses',
        expenseAtRet,
      ),
      CalcValue(
        'Retirement Funding Surplus or Shortfall',
        surplusOrShortfall,
      ),
      CalcValue('Required Monthly Investment', requiredMonthly),
    ],
    explanation:
        'Projected returns are estimates, not guaranteed. Investments are made at month-end. Required corpus assumes monthly withdrawals from retirement that rise with inflation. Tax and fees are excluded.',
  );
}

final retirementDefinition = CalculatorDefinition(
  id: 'retirement',
  title: 'Retirement & Future Wealth Planner',
  description:
      'Project your retirement savings and estimate the corpus needed to fund retirement.',
  category: CalculatorCategory.financialPlanning,
  icon: LucideIcons.piggyBank,
  fields: [
    count('age', 'Current Age', min: 18, max: 90),
    count('retire', 'Retirement Age', min: 19, max: 95, initial: '60'),
    amount('current', 'Existing Retirement Savings', initial: '0'),
    amount('monthly', 'Monthly Investment', initial: '0'),
    rate(
      'preReturn',
      'Expected Annual Investment Return (%)',
      initial: '8',
    ),
    rate(
      'inflation',
      'Expected Annual Inflation Rate (%)',
      initial: '6',
    ),
    amount('expenses', 'Current Monthly Living Expenses', min: 0.01),
    count(
      'duration',
      'Expected Retirement Duration (Years)',
      min: 1,
      max: 60,
      initial: '25',
    ),
    rate(
      'postReturn',
      'Expected Post-Retirement Investment Return (%)',
      initial: '6',
    ),
  ],
  calculate: calculateRetirement,
  assumptions:
      'Projected returns are estimates, not guaranteed. Investments are made at month-end. Required corpus assumes monthly withdrawals from retirement that rise with inflation. Tax and fees are excluded.',
);