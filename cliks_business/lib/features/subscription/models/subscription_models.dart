import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.trim().isNotEmpty) return value.trim();
  throw FormatException('Missing or invalid $key.');
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is int && value >= 0) return value;
  throw FormatException('Missing or invalid $key.');
}

DateTime _requiredDate(Map<String, dynamic> json, String key) =>
    DateTime.tryParse(_requiredString(json, key)) ??
    (throw FormatException('Invalid $key.'));

CFEnvironment _cashfreeEnvironment(Map<String, dynamic> json) {
  final environment = (json['cf_environment'] ?? json['mode'])
      ?.toString()
      .trim()
      .toLowerCase();
  return switch (environment) {
    'production' => CFEnvironment.PRODUCTION,
    'sandbox' => CFEnvironment.SANDBOX,
    _ => throw const FormatException('Invalid Cashfree environment.'),
  };
}

enum SubscriptionBillingCycle { monthly, yearly }

class TrialConfig {
  const TrialConfig({
    required this.defaultTrialDays,
    required this.trialEnabled,
  });

  final int defaultTrialDays;
  final bool trialEnabled;

  factory TrialConfig.fromJson(Map<String, dynamic> json) {
    final enabled = json['trial_enabled'];
    if (enabled is! bool) throw const FormatException('Invalid trial_enabled.');
    return TrialConfig(
      defaultTrialDays: _requiredInt(json, 'default_trial_days'),
      trialEnabled: enabled,
    );
  }

  Map<String, dynamic> toJson() => {
    'default_trial_days': defaultTrialDays,
    'trial_enabled': trialEnabled,
  };
}

class TrialResponse {
  const TrialResponse({
    required this.tier,
    required this.trialDays,
    required this.expiresAt,
  });

  final String tier;
  final int trialDays;
  final DateTime expiresAt;

  factory TrialResponse.fromJson(Map<String, dynamic> json) => TrialResponse(
    tier: _requiredString(json, 'tier'),
    trialDays: _requiredInt(json, 'trial_days'),
    expiresAt: _requiredDate(json, 'expires_at'),
  );

  Map<String, dynamic> toJson() => {
    'tier': tier,
    'trial_days': trialDays,
    'expires_at': expiresAt.toIso8601String(),
  };
}

class CreateOrderRequest {
  const CreateOrderRequest({
    required this.amount,
    required this.planName,
    required this.billingCycle,
    required this.customerName,
    required this.customerEmail,
    required this.customerPhone,
  });

  final num amount;
  final String planName;
  final SubscriptionBillingCycle billingCycle;
  final String customerName;
  final String customerEmail;
  final String customerPhone;

  factory CreateOrderRequest.fromJson(Map<String, dynamic> json) {
    final amount = json['amount'];
    if (amount is! num || !amount.isFinite || amount <= 0) {
      throw const FormatException('Invalid subscription amount.');
    }
    return CreateOrderRequest(
      amount: amount,
      planName: _requiredString(json, 'planName'),
      billingCycle: SubscriptionBillingCycle.values.byName(
        _requiredString(json, 'billingCycle'),
      ),
      customerName: _requiredString(json, 'customerName'),
      customerEmail: _requiredString(json, 'customerEmail'),
      customerPhone: _requiredString(json, 'customerPhone'),
    );
  }

  Map<String, dynamic> toJson() => {
    'amount': amount,
    'planName': planName,
    'billingCycle': billingCycle.name,
    'customerName': customerName,
    'customerEmail': customerEmail,
    'customerPhone': customerPhone,
  };
}

class CreateOrderResponse {
  const CreateOrderResponse({
    required this.orderId,
    required this.paymentSessionId,
    required this.environment,
    this.mode,
  });

  final String orderId;
  final String paymentSessionId;
  final CFEnvironment environment;
  final String? mode;

  factory CreateOrderResponse.fromJson(Map<String, dynamic> json) =>
      CreateOrderResponse(
        orderId: _requiredString(json, 'order_id'),
        paymentSessionId: _requiredString(json, 'payment_session_id'),
        environment: _cashfreeEnvironment(json),
        mode: json['mode']?.toString(),
      );

  Map<String, dynamic> toJson() => {
    'order_id': orderId,
    'payment_session_id': paymentSessionId,
    'cf_environment': environment.name.toLowerCase(),
    if (mode != null) 'mode': mode,
  };
}

class CreateSubscriptionResponse {
  const CreateSubscriptionResponse({
    required this.subscriptionId,
    required this.subscriptionSessionId,
    required this.environment,
  });

  final String subscriptionId;
  final String subscriptionSessionId;
  final CFEnvironment environment;

  factory CreateSubscriptionResponse.fromJson(Map<String, dynamic> json) =>
      CreateSubscriptionResponse(
        subscriptionId: _requiredString(json, 'subscription_id'),
        subscriptionSessionId: _requiredString(json, 'subscription_session_id'),
        environment: _cashfreeEnvironment(json),
      );

  Map<String, dynamic> toJson() => {
    'subscription_id': subscriptionId,
    'subscription_session_id': subscriptionSessionId,
    'cf_environment': environment.name.toLowerCase(),
  };
}

class VerifyPaymentResponse {
  const VerifyPaymentResponse._({
    required this.status,
    this.tier,
    this.expiresAt,
  });

  final String status;
  final String? tier;
  final DateTime? expiresAt;

  bool get isPaid => status == 'PAID';
  bool get isActivated => tier != null && expiresAt != null;
  bool get isTerminalFailure => const {
    'FAILED',
    'CANCELLED',
    'CANCELED',
    'EXPIRED',
    'TERMINATED',
  }.contains(status);

  factory VerifyPaymentResponse.fromJson(Map<String, dynamic> json) =>
      VerifyPaymentResponse._parse(json, activationStatus: 'PAID');

  factory VerifyPaymentResponse.fromSubscriptionJson(
    Map<String, dynamic> json,
  ) => VerifyPaymentResponse._parse(json, activationStatus: 'ACTIVE');

  factory VerifyPaymentResponse._parse(
    Map<String, dynamic> json, {
    required String activationStatus,
  }) {
    final status = _requiredString(json, 'status').toUpperCase();
    final activated = status == activationStatus;
    return VerifyPaymentResponse._(
      status: status,
      tier: activated ? _requiredString(json, 'tier') : null,
      expiresAt: activated ? _requiredDate(json, 'expires_at') : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'status': status,
    if (tier != null) 'tier': tier,
    if (expiresAt != null) 'expires_at': expiresAt!.toIso8601String(),
  };
}

class ActiveSubscription {
  const ActiveSubscription({
    required this.tier,
    this.expiresAt,
    this.startedAt,
  });

  final String tier;
  final DateTime? expiresAt;
  final DateTime? startedAt;

  bool get isTrial => tier.toLowerCase().contains('trial');
  bool get isCurrent => expiresAt?.isAfter(DateTime.now()) ?? true;

  static ActiveSubscription? fromProfile(Map<String, dynamic> profile) {
    final tier =
        profile['subscription_tier'] ??
        profile['plan_type'] ??
        profile['tier'] ??
        profile['plan'];
    if (tier is! String || tier.trim().isEmpty) return null;
    final expiry =
        profile['expires_at'] ??
        profile['next_due_date'] ??
        profile['subscription_expiry'] ??
        profile['expiryDate'];
    final start =
        profile['when_subscribed'] ?? profile['subscription_started_at'];
    return ActiveSubscription(
      tier: tier.trim(),
      startedAt: start is String ? DateTime.tryParse(start) : null,
      expiresAt: expiry is String ? DateTime.tryParse(expiry) : null,
    );
  }
}
