import 'sip/sip.dart';
import 'lumpsum/lumpsum.dart';
import 'fd/fd.dart';
import 'rd/rd.dart';
import 'ppf/ppf.dart';
import 'epf/epf.dart';
import 'compound_interest/compound_interest.dart';
import 'simple_interest/simple_interest.dart';
import 'roi/roi.dart';
import 'cagr/cagr.dart';
import 'swp/swp.dart';
import 'nps/nps.dart';
import 'chit_fund/chit_fund.dart';
import '../core/calculators_definition.dart';

final savingsInvestmentCalculators = <CalculatorDefinition>[
  sipDefinition,
  lumpsumDefinition,
  fdDefinition,
  rdDefinition,
  ppfDefinition,
  epfDefinition,
  compoundInterestDefinition,
  simpleInterestDefinition,
  roiDefinition,
  cagrDefinition,
  swpDefinition,
  npsDefinition,
  chitFundDefinition,
];