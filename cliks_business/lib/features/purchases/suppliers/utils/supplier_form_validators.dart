import 'package:flutter/services.dart';

/// Converts typed or pasted text to uppercase while preserving cursor position.
class UpperCaseTextInputFormatter extends TextInputFormatter {
  const UpperCaseTextInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final upper = newValue.text.toUpperCase();
    if (upper == newValue.text) return newValue;
    return newValue.copyWith(
      text: upper,
      selection: newValue.selection,
      composing: TextRange.empty,
    );
  }
}

/// Restricts numeric input to valid decimal amounts (optionally signed)
/// with at most [decimalDigits] decimal places.
class DecimalTextInputFormatter extends TextInputFormatter {
  final bool allowNegative;
  final int decimalDigits;

  const DecimalTextInputFormatter({
    this.allowNegative = false,
    this.decimalDigits = 2,
  });

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;
    if (allowNegative && text == '-') return newValue;

    final signPrefix = allowNegative ? '-?' : '';
    final pattern = RegExp('^$signPrefix\\d*\\.?\\d{0,$decimalDigits}\$');
    if (pattern.hasMatch(text)) {
      return newValue;
    }
    return oldValue;
  }
}

/// Shared input formatters and live field validators for Add / Register Supplier forms.
class SupplierFormValidators {
  SupplierFormValidators._();

  // ── Input Formatters ───────────────────────────────────────────────────────

  static final List<TextInputFormatter> businessNameFormatters = [
    LengthLimitingTextInputFormatter(100),
  ];

  static final List<TextInputFormatter> contactPersonFormatters = [
    FilteringTextInputFormatter.allow(RegExp(r"[a-zA-Z\s\.\'\-]")),
    LengthLimitingTextInputFormatter(60),
  ];

  static final List<TextInputFormatter> phoneFormatters = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(15),
  ];

  static final List<TextInputFormatter> emailFormatters = [
    FilteringTextInputFormatter.deny(RegExp(r'\s')),
    LengthLimitingTextInputFormatter(100),
  ];

  static final List<TextInputFormatter> websiteFormatters = [
    FilteringTextInputFormatter.deny(RegExp(r'\s')),
    LengthLimitingTextInputFormatter(150),
  ];

  static final List<TextInputFormatter> gstinFormatters = [
    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
    const UpperCaseTextInputFormatter(),
    LengthLimitingTextInputFormatter(15),
  ];

  static final List<TextInputFormatter> panFormatters = [
    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
    const UpperCaseTextInputFormatter(),
    LengthLimitingTextInputFormatter(10),
  ];

  static final List<TextInputFormatter> addressFormatters = [
    LengthLimitingTextInputFormatter(250),
  ];

  static final List<TextInputFormatter> cityFormatters = [
    FilteringTextInputFormatter.allow(RegExp(r"[a-zA-Z\s\.\-]")),
    LengthLimitingTextInputFormatter(60),
  ];

  static final List<TextInputFormatter> pincodeFormatters = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(6),
  ];

  static final List<TextInputFormatter> bankAccountFormatters = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(18),
  ];

  static final List<TextInputFormatter> ifscFormatters = [
    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
    const UpperCaseTextInputFormatter(),
    LengthLimitingTextInputFormatter(11),
  ];

  static final List<TextInputFormatter> upiFormatters = [
    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9.\-_@]')),
    LengthLimitingTextInputFormatter(60),
  ];

  static final List<TextInputFormatter> openingBalanceFormatters = [
    const DecimalTextInputFormatter(allowNegative: true, decimalDigits: 2),
    LengthLimitingTextInputFormatter(15),
  ];

  static final List<TextInputFormatter> creditLimitFormatters = [
    const DecimalTextInputFormatter(allowNegative: false, decimalDigits: 2),
    LengthLimitingTextInputFormatter(15),
  ];

  // ── Field Validators ───────────────────────────────────────────────────────

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _websiteRegex = RegExp(
    r'^(https?:\/\/)?([a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}(\/.*)?$',
  );
  static final RegExp _gstinRegex = RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$',
  );
  static final RegExp _panRegex = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$');
  static final RegExp _ifscRegex = RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$');
  static final RegExp _upiRegex = RegExp(r'^[a-zA-Z0-9.\-_]{2,}@[a-zA-Z]{2,}$');

  static String? validateBusinessName(String raw) {
    final val = raw.trim();
    if (val.isEmpty) {
      return 'Supplier / Business Name is required.';
    }
    if (val.length < 2) {
      return 'Enter at least 2 characters.';
    }
    return null;
  }

  static String? validateContactPerson(String raw) {
    final val = raw.trim();
    if (val.isEmpty) return null;
    if (val.length < 2) {
      return 'Enter at least 2 characters.';
    }
    return null;
  }

  static String? validatePhone(String raw) {
    final val = raw.trim();
    if (val.isEmpty) return null;
    if (!RegExp(r'^[0-9]{7,15}$').hasMatch(val)) {
      return 'Enter a valid 7–15 digit phone number (${val.length} digits).';
    }
    return null;
  }

  static String? validateEmail(String raw) {
    final val = raw.trim();
    if (val.isEmpty) return null;
    if (!_emailRegex.hasMatch(val)) {
      return 'Enter a valid email address (e.g. supplier@company.com).';
    }
    return null;
  }

  static String? validateWebsite(String raw) {
    final val = raw.trim();
    if (val.isEmpty) return null;
    if (!_websiteRegex.hasMatch(val)) {
      return 'Enter a valid website URL (e.g. www.company.com).';
    }
    return null;
  }

  static String? validateGstin(String raw, {String? taxRegistration}) {
    final val = raw.trim().toUpperCase();
    if (val.isEmpty || val == 'UNREGISTERED') return null;
    if (taxRegistration == 'Unregistered') {
      return 'Leave GSTIN blank for unregistered suppliers.';
    }
    if (val.length < 15) {
      return 'GSTIN must be 15 characters (${val.length}/15) or leave blank.';
    }
    if (!_gstinRegex.hasMatch(val)) {
      return 'Invalid 15-character GSTIN format (e.g. 27AABCU9603R1ZN).';
    }
    return null;
  }

  static String? validatePan(String raw) {
    final val = raw.trim().toUpperCase();
    if (val.isEmpty) return null;
    if (val.length < 10) {
      return 'PAN must be 10 characters (${val.length}/10).';
    }
    if (!_panRegex.hasMatch(val)) {
      return 'Invalid PAN format (e.g. ABCDE1234F).';
    }
    return null;
  }

  static String? validateCity(String raw) {
    final val = raw.trim();
    if (val.isEmpty) return null;
    if (val.length < 2) {
      return 'Enter a valid city name.';
    }
    return null;
  }

  static String? validatePincode(String raw) {
    final val = raw.trim();
    if (val.isEmpty) return null;
    if (val.length != 6) {
      return 'Pincode must be 6 digits (${val.length}/6).';
    }
    return null;
  }

  static String? validateBankAccount(String raw) {
    final val = raw.trim();
    if (val.isEmpty) return null;
    if (val.length < 9 || val.length > 18) {
      return 'Account number must be 9–18 digits (${val.length}).';
    }
    return null;
  }

  static String? validateIfsc(String raw) {
    final val = raw.trim().toUpperCase();
    if (val.isEmpty) return null;
    if (val.length < 11) {
      return 'IFSC must be 11 characters (${val.length}/11).';
    }
    if (!_ifscRegex.hasMatch(val)) {
      return 'Invalid IFSC format (e.g. SBIN0001234).';
    }
    return null;
  }

  static String? validateUpi(String raw) {
    final val = raw.trim();
    if (val.isEmpty) return null;
    if (!_upiRegex.hasMatch(val)) {
      return 'Enter a valid UPI ID (e.g. vendor@upi).';
    }
    return null;
  }

  static String? validateOpeningBalance(String raw) {
    final val = raw.trim();
    if (val.isEmpty) {
      return 'Opening balance is required (enter 0 if none).';
    }
    if (double.tryParse(val) == null) {
      return 'Opening balance must be a valid number.';
    }
    return null;
  }

  static String? validateCreditLimit(String raw) {
    final val = raw.trim();
    if (val.isEmpty) {
      return 'Credit limit is required (enter 0 if none).';
    }
    final parsed = double.tryParse(val);
    if (parsed == null || parsed < 0) {
      return 'Credit limit must be a non-negative number.';
    }
    return null;
  }
}
