import '../core/calculators_definition.dart';

import 'income_tax/income_tax.dart';
import 'tax_regime/tax_regime.dart';
import 'gst/gst.dart';
import 'hra/hra.dart';
import 'salary/salary.dart';
import 'gratuity/gratuity.dart';
import 'tds/tds.dart';
import 'salary_hike/salary_hike.dart';
import 'leave_deduction/leave_deduction.dart';

final taxSalaryCalculators = <CalculatorDefinition>[
  incomeTaxDefinition,
  taxRegimeDefinition,
  gstDefinition,
  hraDefinition,
  salaryDefinition,
  gratuityDefinition,
  tdsDefinition,
  salaryHikeDefinition,
  leaveDeductionDefinition,
];