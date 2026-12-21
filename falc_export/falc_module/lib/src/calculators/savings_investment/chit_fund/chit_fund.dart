
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/calculators_definition.dart';
import '../../../models/calculators.dart';

CalcResult calculateChitFund(Map<String, double> values) {
  final chitValue = values['chitValue']!;
  final months = values['months']!.toInt();
  final monthly = values['monthly']!;
  final discountPct = values['discount'] ?? 0;
  final commissionPct = values['commission'] ?? 0;
  final monthlyDividend = values['monthlyDividend'] ?? 0;

  final totalContribution = monthly * months;
  final estimatedDividend = monthlyDividend * months;
  final auctionDiscountAmount = chitValue * discountPct / 100;
  final foremanCommission = chitValue * commissionPct / 100;
  final estimatedNetPayout =
      (chitValue - auctionDiscountAmount) + estimatedDividend;
  final estimatedNetBenefit = estimatedNetPayout - totalContribution;

  return CalcResult(
    [
      CalcValue('Total Contribution', totalContribution),
      CalcValue('Estimated Dividend', estimatedDividend),
      CalcValue('Estimated Net Payout', estimatedNetPayout),
      CalcValue('Estimated Net Benefit', estimatedNetBenefit),
    ],
    breakdown: [
      CalcValue('Auction Discount Amount', auctionDiscountAmount),
      CalcValue('Foreman Commission (shown separately)', foremanCommission),
    ],
    explanation:
        'Simplified estimate: the entered monthly dividend is multiplied by the full duration and added to the chit payout after auction discount. Foreman commission is shown separately because schemes handle its collection and dividend treatment differently. Actual distributions vary by scheme and auction; payouts are not guaranteed.',
  );
}

final chitFundDefinition = CalculatorDefinition(
  id: 'chit_fund',
  title: 'Chit Fund Calculator',
  description:
      'Estimate chit contributions, dividend and payout '
      'using your assumptions.',
  category: CalculatorCategory.savingsInvestment,
  icon: LucideIcons.piggyBank,
  fields: [
    amount('chitValue', 'Chit Value', min: 0.01),
    count('months', 'Duration (Months)', min: 1, max: 120),
    amount('monthly', 'Monthly Contribution', min: 0.01),
    rate('discount', 'Auction Discount (%)', initial: '0'),
    rate('commission', 'Foreman Commission (%)', initial: '0'),
    amount(
      'monthlyDividend',
      'Estimated Monthly Dividend per Member',
      initial: '0',
    ),
  ],
  calculate: calculateChitFund,
  assumptions:
      'Simplified estimate: the entered monthly dividend is multiplied by the full duration and added to the chit payout after auction discount. Foreman commission is shown separately because schemes handle its collection and dividend treatment differently. Actual distributions vary by scheme and auction; payouts are not guaranteed.',
);
