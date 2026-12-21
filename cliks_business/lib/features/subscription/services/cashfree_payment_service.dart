import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/subscription_models.dart';
import '../repositories/subscription_repository.dart';

enum SubscriptionPaymentStage { creatingOrder, checkout, verifying }

class CheckoutException implements Exception {
  const CheckoutException(this.message);
  final String message;

  @override
  String toString() => message;
}

class UnpaidSubscriptionException implements Exception {
  const UnpaidSubscriptionException(this.status, {this.canResume = false});
  final String status;
  final bool canResume;

  @override
  String toString() => switch (status) {
    'PENDING' || 'BANK_APPROVAL_PENDING' =>
      'Confirmation is pending. Check the saved checkout status before trying again.',
    'FAILED' => 'Cliks reported that the payment failed.',
    _ => 'Cliks has yet to confirm access. Checkout status: $status.',
  };
}

class PendingSubscriptionPayment {
  PendingSubscriptionPayment.fromOrder(CreateOrderResponse order, this.planName)
    : orderId = order.orderId,
      checkoutSession = order,
      subscriptionId = null,
      subscriptionSession = null;

  PendingSubscriptionPayment.fromSubscription(
    CreateSubscriptionResponse subscription,
    this.planName,
  ) : subscriptionId = subscription.subscriptionId,
      subscriptionSession = subscription,
      orderId = null,
      checkoutSession = null;

  const PendingSubscriptionPayment._({
    required this.planName,
    this.orderId,
    this.checkoutSession,
    this.subscriptionId,
    this.subscriptionSession,
  });

  final String planName;
  final String? orderId;
  final CreateOrderResponse? checkoutSession;
  final String? subscriptionId;
  final CreateSubscriptionResponse? subscriptionSession;

  String get reference => orderId ?? subscriptionId!;
  bool get hasSession => checkoutSession != null || subscriptionSession != null;

  factory PendingSubscriptionPayment.fromJson(Map<String, dynamic> json) {
    final planName = json['planName'] as String;
    final orderId = json['order_id'] as String?;
    if (orderId != null && orderId.isNotEmpty) {
      return PendingSubscriptionPayment._(
        planName: planName,
        orderId: orderId,
        checkoutSession: json['payment_session_id'] is String
            ? CreateOrderResponse.fromJson(json)
            : null,
      );
    }

    final subscriptionId = json['subscription_id'];
    if (subscriptionId is String && subscriptionId.isNotEmpty) {
      return PendingSubscriptionPayment._(
        planName: planName,
        subscriptionId: subscriptionId,
        subscriptionSession: json['subscription_session_id'] is String
            ? CreateSubscriptionResponse.fromJson(json)
            : null,
      );
    }
    throw const FormatException('Pending payment is missing its reference.');
  }

  Map<String, dynamic> toJson() => {
    if (checkoutSession != null) ...checkoutSession!.toJson(),
    if (orderId != null) 'order_id': orderId,
    if (subscriptionSession != null) ...subscriptionSession!.toJson(),
    if (subscriptionId != null) 'subscription_id': subscriptionId,
    'planName': planName,
  };
}

typedef CheckoutInteraction =
    Future<bool> Function(
      PendingSubscriptionPayment payment,
      Future<void> Function() openCheckout,
    );

class CheckoutDeferred implements Exception {
  const CheckoutDeferred();
}

class CashfreeCheckout {
  CashfreeCheckout({
    CFPaymentGatewayService? cfService,
  }) : _cfService = cfService ?? CFPaymentGatewayService() {
    _cfService.setCallback(_onPaymentVerify, _onPaymentError);
  }

  final CFPaymentGatewayService _cfService;
  Completer<String>? _pendingCompleter;

  void _onPaymentVerify(String orderId) {
    debugPrint('[CASHFREE SDK] Payment verify callback: orderId=$orderId');
    final completer = _pendingCompleter;
    _pendingCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(orderId);
    }
  }

  void _onPaymentError(CFErrorResponse errorResponse, String orderId) {
    final msg = errorResponse.getMessage() ?? 'Payment failed';
    debugPrint(
      '[CASHFREE SDK] Payment error callback: orderId=$orderId | msg=$msg',
    );
    final completer = _pendingCompleter;
    _pendingCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.completeError(CheckoutException(msg));
    }
  }

  Future<void> launch(CreateOrderResponse order) async {
    if (order.paymentSessionId.trim().isEmpty) {
      throw const CheckoutException(
        'Cashfree payment_session_id is empty. Please try creating the order again.',
      );
    }
    final env = order.environment == CashfreeEnvironment.production
        ? CFEnvironment.PRODUCTION
        : CFEnvironment.SANDBOX;
    final session = CFSessionBuilder()
        .setEnvironment(env)
        .setOrderId(order.orderId)
        .setPaymentSessionId(order.paymentSessionId)
        .build();
    final checkout = CFWebCheckoutPaymentBuilder()
        .setSession(session)
        .build();

    final completer = Completer<String>();
    _pendingCompleter = completer;
    debugPrint(
      '[CASHFREE SDK] Launching in-app checkout: env=${env.name} | orderId=${order.orderId}',
    );
    _cfService.doPayment(checkout);
    await completer.future;
  }

  Future<void> launchSubscription(
    CreateSubscriptionResponse subscription,
  ) async {
    if (subscription.subscriptionSessionId.trim().isEmpty) {
      throw const CheckoutException(
        'Cashfree subscription_session_id is empty.',
      );
    }
    final env = subscription.environment == CashfreeEnvironment.production
        ? CFEnvironment.PRODUCTION
        : CFEnvironment.SANDBOX;
    final session = CFSessionBuilder()
        .setEnvironment(env)
        .setOrderId(subscription.subscriptionId)
        .setPaymentSessionId(subscription.subscriptionSessionId)
        .build();
    final checkout = CFWebCheckoutPaymentBuilder()
        .setSession(session)
        .build();

    final completer = Completer<String>();
    _pendingCompleter = completer;
    _cfService.doPayment(checkout);
    await completer.future;
  }
}

class CashfreePaymentService {
  CashfreePaymentService({
    required this.repository,
    CashfreeCheckout? checkout,
    FlutterSecureStorage? storage,
  }) : checkout = checkout ?? CashfreeCheckout(),
       _storage = storage ?? const FlutterSecureStorage();

  final SubscriptionRepository repository;
  final CashfreeCheckout checkout;
  final FlutterSecureStorage _storage;
  bool _running = false;

  String get _pendingKey {
    final api = repository.baseUrl.replaceFirst(RegExp(r'/+$'), '');
    return 'subscription_checkout:${jsonEncode([repository.accountEmail.trim().toLowerCase(), repository.branchId.trim().toLowerCase(), if (api != SubscriptionRepository.productionBaseUrl) api])}';
  }

  Future<VerifyPaymentResponse> startSubscriptionCheckout(
    CreateOrderRequest request, {
    required ValueChanged<SubscriptionPaymentStage> onStage,
    CheckoutInteraction? onCheckout,
  }) => _exclusive(() async {
    onStage(SubscriptionPaymentStage.creatingOrder);
    if (await getPendingPayment() != null) {
      throw const CheckoutException(
        'A previous payment is unresolved. Check its status before starting another.',
      );
    }
    final pending = repository.usesRecurringCheckout
        ? PendingSubscriptionPayment.fromSubscription(
            await repository.createSubscription(request),
            request.planName,
          )
        : PendingSubscriptionPayment.fromOrder(
            await repository.createOrder(request),
            request.planName,
          );
    await _storage.write(key: _pendingKey, value: jsonEncode(pending.toJson()));
    return _launchAndVerify(pending, onStage, onCheckout);
  });

  Future<PendingSubscriptionPayment?> getPendingPayment() async {
    final json = await _storage.read(key: _pendingKey);
    return json == null
        ? null
        : PendingSubscriptionPayment.fromJson(
            jsonDecode(json) as Map<String, dynamic>,
          );
  }

  bool canVerify(PendingSubscriptionPayment pending) =>
      pending.orderId != null || repository.canVerifyRecurring;

  Future<VerifyPaymentResponse> checkPendingPayment() => _exclusive(() async {
    final pending = await _requirePending();
    return _verify(pending, pending.reference);
  });

  Future<VerifyPaymentResponse> resumePendingPayment({
    required ValueChanged<SubscriptionPaymentStage> onStage,
    CheckoutInteraction? onCheckout,
  }) => _exclusive(() async {
    final pending = await _requirePending();
    onStage(SubscriptionPaymentStage.verifying);
    try {
      return await _verify(pending, pending.reference);
    } on UnpaidSubscriptionException catch (error) {
      if (!error.canResume) rethrow;
      if (!pending.hasSession) {
        throw const CheckoutException(
          'This payment has no saved checkout session. Contact Cliks support before paying again.',
        );
      }
      return _launchAndVerify(pending, onStage, onCheckout);
    }
  });

  Future<PendingSubscriptionPayment> _requirePending() async =>
      await getPendingPayment() ??
      (throw const CheckoutException('There is no payment to check.'));

  Future<VerifyPaymentResponse> _launchAndVerify(
    PendingSubscriptionPayment pending,
    ValueChanged<SubscriptionPaymentStage> onStage,
    CheckoutInteraction? onCheckout,
  ) async {
    onStage(SubscriptionPaymentStage.checkout);
    final subscription = pending.subscriptionSession;
    Future<void> openCheckout() => subscription == null
        ? checkout.launch(pending.checkoutSession!)
        : checkout.launchSubscription(subscription);
    try {
      if (onCheckout == null) {
        await openCheckout();
      } else if (!await onCheckout(pending, openCheckout)) {
        throw const CheckoutDeferred();
      }
    } on CheckoutException {
      await _storage.delete(key: _pendingKey);
      rethrow;
    }
    onStage(SubscriptionPaymentStage.verifying);
    return _verify(pending, pending.reference);
  }

  Future<VerifyPaymentResponse> _verify(
    PendingSubscriptionPayment pending,
    String reference,
  ) async {
    if (!canVerify(pending)) {
      throw const CheckoutException(
        'Cliks support needs to reconcile this subscription. Keep the reference before making another payment.',
      );
    }
    final orderId = pending.orderId;
    final VerifyPaymentResponse result;
    try {
      result = orderId == null
          ? await repository.verifySubscription(reference)
          : await repository.verifyPayment(orderId, pending.planName);
    } on SubscriptionApiException catch (e) {
      if (e.statusCode == 404) {
        await _storage.delete(key: _pendingKey);
      }
      rethrow;
    }
    if (result.isActivated && !result.expiresAt!.isAfter(DateTime.now())) {
      throw const CheckoutException(
        'Cliks returned an expired plan. Keep the checkout reference and check its status.',
      );
    }
    if (result.isActivated || result.isTerminalFailure) {
      await _storage.delete(key: _pendingKey);
    }
    if (!result.isActivated) {
      throw UnpaidSubscriptionException(
        result.status,
        canResume: orderId == null
            ? result.status == 'INITIALIZED'
            : result.status == 'ACTIVE' || result.status == 'UNPAID',
      );
    }
    return result;
  }

  Future<T> _exclusive<T>(Future<T> Function() operation) async {
    if (_running) {
      throw const CheckoutException(
        'A subscription payment is already in progress.',
      );
    }
    _running = true;
    try {
      return await operation();
    } finally {
      _running = false;
    }
  }
}
