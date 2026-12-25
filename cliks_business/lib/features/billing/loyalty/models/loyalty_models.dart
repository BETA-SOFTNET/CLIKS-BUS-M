import 'package:flutter/foundation.dart';

double _loyDouble(dynamic v, [double fallback = 0.0]) {
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  final cleaned = v.toString().replaceAll(',', '').replaceAll('₹', '').trim();
  if (cleaned.isEmpty) return fallback;
  return double.tryParse(cleaned) ?? fallback;
}

int? _tryLoyInt(Map<String, dynamic> json, List<String> keys) {
  for (final k in keys) {
    final v = json[k];
    if (v != null && v.toString().trim().isNotEmpty && v.toString().trim().toLowerCase() != 'null') {
      return _loyInt(v);
    }
  }
  return null;
}

double? _tryLoyDouble(Map<String, dynamic> json, List<String> keys) {
  for (final k in keys) {
    final v = json[k];
    if (v != null && v.toString().trim().isNotEmpty && v.toString().trim().toLowerCase() != 'null') {
      return _loyDouble(v);
    }
  }
  return null;
}

bool _loyBool(dynamic v, [bool fallback = false]) {
  if (v == null) return fallback;
  if (v is bool) return v;
  final s = v.toString().trim().toLowerCase();
  if (s == 'true' || s == '1' || s == 'yes') return true;
  if (s == 'false' || s == '0' || s == 'no') return false;
  return fallback;
}

String _loyStr(Map<String, dynamic> map, List<String> keys, [String fallback = '']) {
  for (final k in keys) {
    final v = map[k];
    if (v != null) {
      final s = v.toString().trim();
      if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
    }
  }
  return fallback;
}

List<Map<String, dynamic>> extractLoyaltyJsonList(dynamic payload) {
  if (payload == null) return const [];
  if (payload is List) {
    return payload
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
  if (payload is Map) {
    final map = Map<String, dynamic>.from(payload);
    for (final k in const [
      'customers',
      'transactions',
      'tiers',
      'items',
      'rows',
      'records',
      'results',
      'data',
    ]) {
      final candidate = map[k];
      if (candidate is List) {
        return candidate
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      if (candidate is Map) {
        final nested = extractLoyaltyJsonList(candidate);
        if (nested.isNotEmpty) return nested;
      }
    }
  }
  return const [];
}

String formatCommaNumber(num value) {
  if (value.isNaN || value.isInfinite) return '0';
  final negative = value < 0;
  final s = value.abs().truncate().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final posFromEnd = s.length - i;
    buf.write(s[i]);
    if (posFromEnd > 1 && posFromEnd % 3 == 1) {
      buf.write(',');
    }
  }
  return '${negative ? '-' : ''}${buf.toString()}';
}

String formatIndianNumber(num value, {int decimals = 0}) {
  if (value.isNaN || value.isInfinite) return '0';
  final negative = value < 0;
  final absVal = value.abs();
  final fixed = decimals > 0
      ? absVal.toStringAsFixed(decimals)
      : absVal.truncateToDouble().toStringAsFixed(0);
  final parts = fixed.split('.');
  final intPart = parts[0];
  String formattedInt;
  if (intPart.length <= 3) {
    formattedInt = intPart;
  } else {
    final last3 = intPart.substring(intPart.length - 3);
    var rest = intPart.substring(0, intPart.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    formattedInt = '${groups.join(',')},$last3';
  }
  final decPart = parts.length > 1 ? '.${parts[1]}' : '';
  return '${negative ? '-' : ''}$formattedInt$decPart';
}

String formatLoyaltyCurrency(double value, {bool decimals = true}) {
  return '₹${formatIndianNumber(value, decimals: decimals ? 2 : 0)}';
}

@immutable
class LoyaltyTierModel {
  final String id;
  final String name;
  final double minLifetimeSpend;
  final double multiplier;
  final String perks;

  const LoyaltyTierModel({
    this.id = '',
    required this.name,
    this.minLifetimeSpend = 0.0,
    this.multiplier = 1.0,
    this.perks = '',
  });

  factory LoyaltyTierModel.fromJson(Map<String, dynamic> json) {
    return LoyaltyTierModel(
      id: _loyStr(json, ['id', 'tier_id']),
      name: _loyStr(json, ['name', 'tier_name', 'title'], 'Tier'),
      minLifetimeSpend: _loyDouble(
        json['min_lifetime_spend'] ?? json['minLifetimeSpend'] ?? json['min_spend'],
      ),
      multiplier: _loyDouble(
        json['multiplier'] ?? json['points_multiplier'] ?? json['pointsMultiplier'],
        1.0,
      ),
      perks: _loyStr(json, ['perks', 'privileges', 'description']),
    );
  }
}

@immutable
class LoyaltyProgramSettingsModel {
  final bool loyaltyEnabled;
  final String customProgramName;
  final double loyaltyRsPer1Point;
  final double pointValueCurrency;
  final int minPointsToRedeem;
  final int maxPointsPerOrder;
  final double loyaltyMaxClaimPercent;
  final bool enableTiers;
  final bool excludeTaxFromPoints;
  final int birthdayBonusPoints;

  // Optional fields inspected from backend schema if present
  final double? minInvoiceSpend;
  final bool? roundDownPoints;
  final int? pointsExpiryMonths;
  final int? welcomeBonusPoints;
  final String? expiryPolicy;
  final bool? printBalanceOnReceipt;
  final bool? printEarnedOnInvoice;
  final bool? smsWhatsAppAlerts;
  final List<LoyaltyTierModel> tiers;

  const LoyaltyProgramSettingsModel({
    this.loyaltyEnabled = false,
    this.customProgramName = '',
    this.loyaltyRsPer1Point = 100.0,
    this.pointValueCurrency = 1.0,
    this.minPointsToRedeem = 0,
    this.maxPointsPerOrder = 0,
    this.loyaltyMaxClaimPercent = 0.0,
    this.enableTiers = false,
    this.excludeTaxFromPoints = true,
    this.birthdayBonusPoints = 0,
    this.minInvoiceSpend,
    this.roundDownPoints,
    this.pointsExpiryMonths,
    this.welcomeBonusPoints,
    this.expiryPolicy,
    this.printBalanceOnReceipt,
    this.printEarnedOnInvoice,
    this.smsWhatsAppAlerts,
    this.tiers = const [],
  });

  bool get supportsMinInvoiceSpend => minInvoiceSpend != null;
  bool get supportsExpiryPolicy =>
      expiryPolicy != null || pointsExpiryMonths != null;
  bool get supportsReceiptFlags =>
      printBalanceOnReceipt != null || printEarnedOnInvoice != null;
  bool get supportsSmsAlerts => smsWhatsAppAlerts != null;
  bool get supportsCustomTiers => tiers.isNotEmpty;

  factory LoyaltyProgramSettingsModel.fromJson(Map<String, dynamic> json) {
    final rawTiers = extractLoyaltyJsonList(
      json['tierConfig'] ??
          json['tier_config'] ??
          json['tiers'] ??
          json['loyaltyTiers'] ??
          json['vipTiers'],
    );
    final rawExpiryMonths = _tryLoyInt(
      json,
      ['pointsExpiryMonths', 'points_expiry_months'],
    );
    final rawExpiryStr = _loyStr(json, ['expiryPolicy', 'expiry_policy']);
    final derivedExpiryPolicy = rawExpiryStr.isNotEmpty
        ? rawExpiryStr
        : (rawExpiryMonths != null
            ? switch (rawExpiryMonths) {
                0 => 'Never Expire (Lifetime validity)',
                3 => '3 Months from invoice date',
                6 => '6 Months from invoice date',
                12 => '1 Year (12 Months)',
                24 => '2 Years (24 Months)',
                _ => 'Never Expire (Lifetime validity)',
              }
            : null);

    final rawMinSpend = _tryLoyDouble(
      json,
      ['minOrderSpend', 'min_order_spend', 'minInvoiceSpend', 'min_invoice_spend'],
    );
    final rawPrintLoyalty =
        json['printShowLoyalty'] ??
        json['print_show_loyalty'] ??
        json['printBalanceOnReceipt'] ??
        json['print_balance_on_receipt'];
    final rawPrintEarned =
        json['printShowPointsEarned'] ??
        json['print_show_points_earned'] ??
        json['printEarnedOnInvoice'] ??
        json['print_earned_on_invoice'];
    final rawSmsAlerts =
        json['smsNotificationsEnabled'] ??
        json['sms_notifications_enabled'] ??
        json['smsWhatsAppAlerts'] ??
        json['sms_whatsapp_alerts'];

    return LoyaltyProgramSettingsModel(
      loyaltyEnabled: _loyBool(
        json['loyaltyEnabled'] ?? json['loyalty_enabled'] ?? json['loyalty'],
        false,
      ),
      customProgramName: _loyStr(
        json,
        ['customProgramName', 'custom_program_name', 'program_name'],
      ),
      loyaltyRsPer1Point: _loyDouble(
        json['loyaltyRsPer1Point'] ??
            json['loyalty_rs_per_1_point'] ??
            json['pointsPerRs'],
        100.0,
      ),
      pointValueCurrency: _loyDouble(
        json['pointValueCurrency'] ?? json['point_value_currency'],
        1.0,
      ),
      minPointsToRedeem: _loyInt(
        json['minPointsToRedeem'] ?? json['min_points_to_redeem'],
      ),
      maxPointsPerOrder: _loyInt(
        json['maxPointsPerOrder'] ?? json['max_points_per_order'],
      ),
      loyaltyMaxClaimPercent: _loyDouble(
        json['loyaltyMaxClaimPercent'] ?? json['loyalty_max_claim_percent'],
      ),
      enableTiers: _loyBool(json['enableTiers'] ?? json['enable_tiers']),
      excludeTaxFromPoints: _loyBool(
        json['excludeTaxFromPoints'] ?? json['exclude_tax_from_points'],
        true,
      ),
      birthdayBonusPoints: _loyInt(
        json['birthdayBonusPoints'] ?? json['birthday_bonus_points'],
      ),
      minInvoiceSpend: rawMinSpend,
      roundDownPoints: (json['roundDownPoints'] ?? json['round_down_points']) != null
          ? _loyBool(json['roundDownPoints'] ?? json['round_down_points'], true)
          : null,
      pointsExpiryMonths: rawExpiryMonths,
      welcomeBonusPoints: _tryLoyInt(
        json,
        ['welcomeBonusPoints', 'welcome_bonus_points'],
      ),
      expiryPolicy: derivedExpiryPolicy,
      printBalanceOnReceipt:
          rawPrintLoyalty != null ? _loyBool(rawPrintLoyalty) : null,
      printEarnedOnInvoice:
          rawPrintEarned != null ? _loyBool(rawPrintEarned) : null,
      smsWhatsAppAlerts:
          rawSmsAlerts != null ? _loyBool(rawSmsAlerts) : null,
      tiers: rawTiers.map(LoyaltyTierModel.fromJson).toList(),
    );
  }

  Map<String, dynamic> toPatchPayload() {
    return <String, dynamic>{
      'loyaltyEnabled': loyaltyEnabled,
      'customProgramName': customProgramName,
      'loyaltyRsPer1Point': loyaltyRsPer1Point,
      'pointValueCurrency': pointValueCurrency,
      'minPointsToRedeem': minPointsToRedeem,
      'maxPointsPerOrder': maxPointsPerOrder,
      'loyaltyMaxClaimPercent': loyaltyMaxClaimPercent,
      'enableTiers': enableTiers,
      'excludeTaxFromPoints': excludeTaxFromPoints,
      'birthdayBonusPoints': birthdayBonusPoints,
      if (minInvoiceSpend != null) 'minOrderSpend': minInvoiceSpend,
      if (roundDownPoints != null) 'roundDownPoints': roundDownPoints,
      if (pointsExpiryMonths != null) 'pointsExpiryMonths': pointsExpiryMonths,
      if (printBalanceOnReceipt != null)
        'printShowLoyalty': printBalanceOnReceipt,
      if (printEarnedOnInvoice != null)
        'printShowPointsEarned': printEarnedOnInvoice,
      if (smsWhatsAppAlerts != null)
        'smsNotificationsEnabled': smsWhatsAppAlerts,
    };
  }

  LoyaltyProgramSettingsModel copyWith({
    bool? loyaltyEnabled,
    String? customProgramName,
    double? loyaltyRsPer1Point,
    double? pointValueCurrency,
    int? minPointsToRedeem,
    int? maxPointsPerOrder,
    double? loyaltyMaxClaimPercent,
    bool? enableTiers,
    bool? excludeTaxFromPoints,
    int? birthdayBonusPoints,
    double? minInvoiceSpend,
    bool? roundDownPoints,
    bool? printBalanceOnReceipt,
    bool? printEarnedOnInvoice,
    bool? smsWhatsAppAlerts,
  }) {
    return LoyaltyProgramSettingsModel(
      loyaltyEnabled: loyaltyEnabled ?? this.loyaltyEnabled,
      customProgramName: customProgramName ?? this.customProgramName,
      loyaltyRsPer1Point: loyaltyRsPer1Point ?? this.loyaltyRsPer1Point,
      pointValueCurrency: pointValueCurrency ?? this.pointValueCurrency,
      minPointsToRedeem: minPointsToRedeem ?? this.minPointsToRedeem,
      maxPointsPerOrder: maxPointsPerOrder ?? this.maxPointsPerOrder,
      loyaltyMaxClaimPercent:
          loyaltyMaxClaimPercent ?? this.loyaltyMaxClaimPercent,
      enableTiers: enableTiers ?? this.enableTiers,
      excludeTaxFromPoints: excludeTaxFromPoints ?? this.excludeTaxFromPoints,
      birthdayBonusPoints: birthdayBonusPoints ?? this.birthdayBonusPoints,
      minInvoiceSpend: minInvoiceSpend ?? this.minInvoiceSpend,
      roundDownPoints: roundDownPoints ?? this.roundDownPoints,
      expiryPolicy: expiryPolicy,
      printBalanceOnReceipt:
          printBalanceOnReceipt ?? this.printBalanceOnReceipt,
      printEarnedOnInvoice: printEarnedOnInvoice ?? this.printEarnedOnInvoice,
      smsWhatsAppAlerts: smsWhatsAppAlerts ?? this.smsWhatsAppAlerts,
      tiers: tiers,
    );
  }
}

@immutable
class LoyaltyStatsModel {
  final int totalMembers;
  final int totalPointsIssued;
  final int totalPointsRedeemed;
  final int activeTiers;

  const LoyaltyStatsModel({
    this.totalMembers = 0,
    this.totalPointsIssued = 0,
    this.totalPointsRedeemed = 0,
    this.activeTiers = 0,
  });

  factory LoyaltyStatsModel.fromJson(Map<String, dynamic> json) {
    return LoyaltyStatsModel(
      totalMembers: _loyInt(json['total_members'] ?? json['totalMembers']),
      totalPointsIssued: _loyInt(
        json['total_points_issued'] ?? json['totalPointsIssued'],
      ),
      totalPointsRedeemed: _loyInt(
        json['total_points_redeemed'] ?? json['totalPointsRedeemed'],
      ),
      activeTiers: _loyInt(json['active_tiers'] ?? json['activeTiers']),
    );
  }
}

int _loyInt(dynamic v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.round();
  final cleaned = v.toString().replaceAll(',', '').trim();
  if (cleaned.isEmpty) return fallback;
  return int.tryParse(cleaned) ?? double.tryParse(cleaned)?.round() ?? fallback;
}

@immutable
class LoyaltyCustomerModel {
  final String customerId;
  final String name;
  final String phone;
  final String email;
  final String tier;
  final String tierBadgeBgHex;
  final String tierBadgeTextHex;
  final int pointsBalance;
  final int lifetimePoints;
  final double? lifetimeSpend;

  const LoyaltyCustomerModel({
    required this.customerId,
    required this.name,
    this.phone = '',
    this.email = '',
    this.tier = '',
    this.tierBadgeBgHex = '',
    this.tierBadgeTextHex = '',
    this.pointsBalance = 0,
    this.lifetimePoints = 0,
    this.lifetimeSpend,
  });

  double currencyValue(double pointValueCurrency) =>
      pointsBalance * pointValueCurrency;

  LoyaltyCustomerModel copyWith({int? pointsBalance}) {
    return LoyaltyCustomerModel(
      customerId: customerId,
      name: name,
      phone: phone,
      email: email,
      tier: tier,
      tierBadgeBgHex: tierBadgeBgHex,
      tierBadgeTextHex: tierBadgeTextHex,
      pointsBalance: pointsBalance ?? this.pointsBalance,
      lifetimePoints: lifetimePoints,
      lifetimeSpend: lifetimeSpend,
    );
  }

  factory LoyaltyCustomerModel.fromJson(Map<String, dynamic> json) {
    final rawTier = json['tier'] ?? json['vip_tier'] ?? json['membership_tier'];
    String tierDisplay = '';
    String badgeBg = '';
    String badgeText = '';
    if (rawTier is Map) {
      final tMap = Map<String, dynamic>.from(rawTier);
      final tName = _loyStr(tMap, ['name', 'tier_name', 'title']);
      final multRaw = tMap['multiplier'] ?? tMap['points_multiplier'];
      final multStr = multRaw != null ? multRaw.toString().trim() : '';
      tierDisplay = tName.isNotEmpty
          ? (multStr.isNotEmpty && !tName.contains('(')
              ? '$tName (${multStr}x)'
              : tName)
          : '';
      badgeBg = _loyStr(tMap, ['badge_bg', 'badgeBg']);
      badgeText = _loyStr(tMap, ['badge_text', 'badgeText']);
    } else if (rawTier != null) {
      final s = rawTier.toString().trim();
      if (s.isNotEmpty && s.toLowerCase() != 'null') {
        tierDisplay = s;
      }
    }

    final pts = _tryLoyInt(json, [
          'points_balance',
          'pointsBalance',
          'loyalty_points',
          'loyaltyPoints',
          'current_points',
          'currentPoints',
          'available_points',
          'availablePoints',
          'balance',
          'points',
          'reward_points',
          'rewardPoints',
        ]) ??
        0;

    final lifePts = _tryLoyInt(json, [
          'lifetime_points',
          'lifetimePoints',
          'total_points_earned',
          'totalPointsEarned',
          'earned_points',
          'earnedPoints',
        ]) ??
        0;

    final spend = _tryLoyDouble(json, [
      'lifetime_spend',
      'lifetimeSpend',
      'total_spend',
      'totalSpend',
      'total_spent',
      'totalSpent',
      'spend',
      'total_purchases',
      'totalPurchases',
    ]);

    return LoyaltyCustomerModel(
      customerId: _loyStr(json, ['customer_id', 'customerId', 'id']),
      name: _loyStr(json, ['name', 'customer_name', 'customerName'], 'Customer'),
      phone: _loyStr(json, ['phone', 'mobile', 'contact']),
      email: _loyStr(json, ['email']),
      tier: tierDisplay,
      tierBadgeBgHex: badgeBg,
      tierBadgeTextHex: badgeText,
      pointsBalance: pts,
      lifetimePoints: lifePts,
      lifetimeSpend: spend,
    );
  }
}

@immutable
class LoyaltyTransactionModel {
  final String id;
  final String customerId;
  final String customerName;
  final String type;
  final int points;
  final String reason;
  final String reference;
  final int? balanceAfter;
  final String createdAtRaw;
  final DateTime? createdAt;

  const LoyaltyTransactionModel({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.type,
    required this.points,
    this.reason = '',
    this.reference = '',
    this.balanceAfter,
    this.createdAtRaw = '',
    this.createdAt,
  });

  String get normalizedType => type.trim().toLowerCase();

  bool get isDebitOrRedeem =>
      normalizedType == 'debit' ||
      normalizedType == 'redeem' ||
      normalizedType == 'redeemed' ||
      normalizedType == 'expired' ||
      normalizedType == 'reversed' ||
      points < 0;

  String get displayTypeLabel {
    final raw = type.trim().toUpperCase();
    if (raw == 'CREDIT') return 'MANUAL_CREDIT';
    if (raw == 'DEBIT') return 'MANUAL_DEBIT';
    if (raw == 'EARN') return 'EARNED';
    if (raw == 'REDEEM') return 'REDEEMED';
    return raw.isEmpty ? 'TRANSACTION' : raw;
  }

  int get signedPointsDelta {
    if (points < 0) return points;
    return isDebitOrRedeem ? -points : points;
  }

  String get formattedDateTime {
    if (createdAt != null) {
      final local = createdAt!.toLocal();
      final d = local.day.toString().padLeft(2, '0');
      final m = local.month.toString().padLeft(2, '0');
      final h = local.hour.toString().padLeft(2, '0');
      final min = local.minute.toString().padLeft(2, '0');
      final sec = local.second.toString().padLeft(2, '0');
      return '$d/$m/${local.year}, $h:$min:$sec';
    }
    return createdAtRaw.isEmpty ? '—' : createdAtRaw;
  }

  factory LoyaltyTransactionModel.fromJson(Map<String, dynamic> json) {
    final rawCreated = _loyStr(json, ['created_at', 'createdAt', 'date', 'timestamp']);
    final balRaw = json['balance_after'] ??
        json['balanceAfter'] ??
        json['new_balance'] ??
        json['newBalance'] ??
        json['running_balance'] ??
        json['runningBalance'];
    final pts = _tryLoyInt(json, [
          'points_delta',
          'pointsDelta',
          'delta',
          'points',
          'amount',
          'pts',
        ]) ??
        0;
    return LoyaltyTransactionModel(
      id: _loyStr(json, ['id', 'transaction_id']),
      customerId: _loyStr(json, ['customer_id', 'customerId']),
      customerName: _loyStr(json, ['customer_name', 'customerName', 'name'], 'Customer'),
      type: _loyStr(json, ['type', 'transaction_type'], 'credit'),
      points: pts,
      reason: _loyStr(json, ['reason', 'notes', 'description', 'memo']),
      reference: _loyStr(json, ['reference', 'invoice_number', 'ref', 'invoice_ref']),
      balanceAfter: balRaw != null ? _loyInt(balRaw) : null,
      createdAtRaw: rawCreated,
      createdAt: rawCreated.isEmpty ? null : DateTime.tryParse(rawCreated),
    );
  }
}
