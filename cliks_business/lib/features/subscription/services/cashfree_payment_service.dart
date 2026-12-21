import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfsubscriptioncheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsubssession.dart';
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

class CashfreeCheckout {
  static bool _checkoutActive = false;

  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<String> launch(CreateOrderResponse order) =>
      _launch(order.orderId, () {
        final session = CFSessionBuilder()
            .setEnvironment(order.environment)
            .setOrderId(order.orderId)
            .setPaymentSessionId(order.paymentSessionId)
            .build();
        return CFWebCheckoutPaymentBuilder().setSession(session).build();
      });

  Future<String> launchSubscription(CreateSubscriptionResponse subscription) =>
      _launch(subscription.subscriptionId, () {
        final session = CFSubscriptionSessionBuilder()
            .setEnvironment(subscription.environment)
            .setSubscriptionId(subscription.subscriptionId)
            .setSubscriptionSessionId(subscription.subscriptionSessionId)
            .build();
        return CFSubscriptionPaymentBuilder().setSession(session).build();
      });

  Future<String> _launch(
    String reference,
    CFPayment Function() buildPayment,
  ) async {
    if (!isSupported) {
      throw const CheckoutException(
        'Cashfree checkout is available on Android and iOS.',
      );
    }
    if (_checkoutActive) {
      throw const CheckoutException('A Cashfree checkout is already open.');
    }

    _checkoutActive = true;
    final result = Completer<String>();
    void fail(String message) {
      if (!result.isCompleted) result.completeError(CheckoutException(message));
    }

    // The SDK's method-channel calls do not return their Futures to callers.
    // Capture asynchronous launch errors as well as native failure callbacks.
    runZonedGuarded(
      () {
        final gateway = CFPaymentGatewayService();
        gateway.setCallback(
          (verifiedReference) {
            if (verifiedReference == reference && !result.isCompleted) {
              result.complete(verifiedReference);
            }
          },
          (error, failedReference) {
            if (failedReference == reference ||
                failedReference.isEmpty ||
                failedReference == 'order_id_not_found') {
              final message = error.getMessage()?.trim();
              fail(
                message?.isNotEmpty == true
                    ? message!
                    : 'Cashfree checkout was cancelled or failed.',
              );
            }
          },
        );
        gateway.doPayment(buildPayment());
      },
      (error, stack) {
        fail(
          'Cashfree checkout could not complete. Check the payment status before retrying.',
        );
      },
    );

    try {
      return await result.future.timeout(
        const Duration(minutes: 10),
        onTimeout: () => throw const CheckoutException(
          'Cashfree did not return a result. Check the payment status.',
        ),
      );
    } finally {
      // Ignore any late callback for this checkout. Verification can still be
      // retried from the saved order on the subscription screen.
      if (!result.isCompleted) result.complete(reference);
      _checkoutActive = false;
    }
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

  String get _pendingKey =>
      'subscription_checkout:${jsonEncode([repository.accountEmail.trim().toLowerCase(), repository.branchId.trim().toLowerCase()])}';

  // Cashfree UPI sandbox QA
  // Success: testsuccess@gocash
  // Failure: testfailure@gocash
  // Use these only with a backend order in CFEnvironment.SANDBOX.
  Future<VerifyPaymentResponse> startSubscriptionCheckout(
    CreateOrderRequest request, {
    required ValueChanged<SubscriptionPaymentStage> onStage,
  }) => _exclusive(() async {
    _checkCheckoutAvailable();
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
    return _launchAndVerify(pending, onStage);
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

  Future<VerifyPaymentResponse> checkPendingPayment() =>
      _exclusive(() async => _verify(await _requirePending()));

  Future<VerifyPaymentResponse> resumePendingPayment({
    required ValueChanged<SubscriptionPaymentStage> onStage,
  }) => _exclusive(() async {
    _checkCheckoutAvailable();
    final pending = await _requirePending();
    onStage(SubscriptionPaymentStage.verifying);
    try {
      return await _verify(pending);
    } on UnpaidSubscriptionException catch (error) {
      if (!error.canResume) rethrow;
      if (!pending.hasSession) {
        throw const CheckoutException(
          'This payment has no saved checkout session. Contact Cliks support before paying again.',
        );
      }
      return _launchAndVerify(pending, onStage);
    }
  });

  void _checkCheckoutAvailable() {
    if (!checkout.isSupported) {
      throw const CheckoutException(
        'Open this subscription on Android or iOS to continue.',
      );
    }
  }

  Future<PendingSubscriptionPayment> _requirePending() async =>
      await getPendingPayment() ??
      (throw const CheckoutException('There is no payment to check.'));

  Future<VerifyPaymentResponse> _launchAndVerify(
    PendingSubscriptionPayment pending,
    ValueChanged<SubscriptionPaymentStage> onStage,
  ) async {
    onStage(SubscriptionPaymentStage.checkout);
    final subscription = pending.subscriptionSession;
    final reference = subscription == null
        ? await checkout.launch(pending.checkoutSession!)
        : await checkout.launchSubscription(subscription);
    if (reference != pending.reference) {
      throw CheckoutException(
        pending.orderId == null
            ? 'Cashfree returned a different subscription. Check the saved subscription status.'
            : 'Cashfree returned a different order. Check the saved order status.',
      );
    }
    onStage(SubscriptionPaymentStage.verifying);
    return _verify(pending);
  }

  Future<VerifyPaymentResponse> _verify(
    PendingSubscriptionPayment pending,
  ) async {
    if (!canVerify(pending)) {
      throw const CheckoutException(
        'Cliks support needs to reconcile this subscription. Keep the reference before making another payment.',
      );
    }
    final orderId = pending.orderId;
    final result = orderId == null
        ? await repository.verifySubscription(pending.reference)
        : await repository.verifyPayment(orderId, pending.planName);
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
