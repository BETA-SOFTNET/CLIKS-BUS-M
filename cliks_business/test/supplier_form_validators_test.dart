import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clicks_business_frontend/features/purchases/suppliers/utils/supplier_form_validators.dart';

void main() {
  group('UpperCaseTextInputFormatter', () {
    test('converts lowercase input to uppercase', () {
      const formatter = UpperCaseTextInputFormatter();
      final result = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(
          text: '27aabcu9603r1zn',
          selection: TextSelection.collapsed(offset: 15),
        ),
      );
      expect(result.text, '27AABCU9603R1ZN');
    });
  });

  group('DecimalTextInputFormatter', () {
    test('allows non-negative decimals up to 2 places when allowNegative=false', () {
      const formatter = DecimalTextInputFormatter(allowNegative: false, decimalDigits: 2);
      final valid = formatter.formatEditUpdate(
        const TextEditingValue(text: '120.'),
        const TextEditingValue(text: '120.55'),
      );
      expect(valid.text, '120.55');

      final negativeRejected = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(text: '-10'),
      );
      expect(negativeRejected.text, '');

      final thirdDecimalRejected = formatter.formatEditUpdate(
        const TextEditingValue(text: '120.55'),
        const TextEditingValue(text: '120.555'),
      );
      expect(thirdDecimalRejected.text, '120.55');
    });

    test('allows negative sign when allowNegative=true', () {
      const formatter = DecimalTextInputFormatter(allowNegative: true, decimalDigits: 2);
      final minusOnly = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(text: '-'),
      );
      expect(minusOnly.text, '-');

      final negAmount = formatter.formatEditUpdate(
        const TextEditingValue(text: '-'),
        const TextEditingValue(text: '-500.25'),
      );
      expect(negAmount.text, '-500.25');
    });
  });

  group('SupplierFormValidators', () {
    test('validates business name', () {
      expect(SupplierFormValidators.validateBusinessName(''), isNotNull);
      expect(SupplierFormValidators.validateBusinessName('A'), isNotNull);
      expect(SupplierFormValidators.validateBusinessName('TechCorp India'), isNull);
    });

    test('validates phone numbers (exactly 10 digits)', () {
      expect(SupplierFormValidators.validatePhone(''), isNull);
      expect(SupplierFormValidators.validatePhone('12345'), contains('10 digits (5/10)'));
      expect(SupplierFormValidators.validatePhone('12345678901'), contains('10 digits (11/10)'));
      expect(SupplierFormValidators.validatePhone('9876543210'), isNull);
    });

    test('validates email and website', () {
      expect(SupplierFormValidators.validateEmail(''), isNull);
      expect(SupplierFormValidators.validateEmail('invalid-email'), isNotNull);
      expect(SupplierFormValidators.validateEmail('vendor@company.com'), isNull);

      expect(SupplierFormValidators.validateWebsite(''), isNull);
      expect(SupplierFormValidators.validateWebsite('not_a_url'), isNotNull);
      expect(SupplierFormValidators.validateWebsite('www.company.com'), isNull);
    });

    test('validates GSTIN format, length, and Unregistered status', () {
      expect(SupplierFormValidators.validateGstin(''), isNull);
      expect(SupplierFormValidators.validateGstin('UNREGISTERED'), isNull);
      expect(SupplierFormValidators.validateGstin('27AABCU'), contains('15 characters (7/15)'));
      expect(SupplierFormValidators.validateGstin('INVALIDGSTIN123'), contains('Invalid 15-character GSTIN'));
      expect(SupplierFormValidators.validateGstin('27AABCU9603R1ZN'), isNull);
      expect(
        SupplierFormValidators.validateGstin('27AABCU9603R1ZN', taxRegistration: 'Unregistered'),
        contains('Leave GSTIN blank'),
      );
    });

    test('validates PAN, Pincode, Bank Account, IFSC, and UPI', () {
      expect(SupplierFormValidators.validatePan('ABCDE'), contains('10 characters (5/10)'));
      expect(SupplierFormValidators.validatePan('1234567890'), contains('Invalid PAN'));
      expect(SupplierFormValidators.validatePan('ABCDE1234F'), isNull);

      expect(SupplierFormValidators.validatePincode('60200'), contains('6 digits (5/6)'));
      expect(SupplierFormValidators.validatePincode('602001'), isNull);

      expect(SupplierFormValidators.validateBankAccount('123456'), contains('9–18 digits'));
      expect(SupplierFormValidators.validateBankAccount('912345678901'), isNull);

      expect(SupplierFormValidators.validateIfsc('SBIN000'), contains('11 characters (7/11)'));
      expect(SupplierFormValidators.validateIfsc('SBIN1001234'), contains('Invalid IFSC'));
      expect(SupplierFormValidators.validateIfsc('SBIN0001234'), isNull);

      expect(SupplierFormValidators.validateUpi('badupi'), contains('valid UPI ID'));
      expect(SupplierFormValidators.validateUpi('vendor@upi'), isNull);
    });

    test('validates opening balance and credit limit', () {
      expect(SupplierFormValidators.validateOpeningBalance(''), isNotNull);
      expect(SupplierFormValidators.validateOpeningBalance('-'), isNotNull);
      expect(SupplierFormValidators.validateOpeningBalance('-500.5'), isNull);

      expect(SupplierFormValidators.validateCreditLimit(''), isNotNull);
      expect(SupplierFormValidators.validateCreditLimit('-100'), isNotNull);
      expect(SupplierFormValidators.validateCreditLimit('200000'), isNull);
    });
  });
}
