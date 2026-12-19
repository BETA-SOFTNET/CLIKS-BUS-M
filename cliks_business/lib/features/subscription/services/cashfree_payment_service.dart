import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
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
  const UnpaidSubscriptionException(this.status);
  final String status;
  bool get canRetryOrder => status == 'ACTIVE' || status == 'UNPAID';

  @override
  String toString() => switch (status) {
    'PENDING' =>
      'Your payment is still pending. Check its status before paying again.',
    'FAILED' => 'Cliks reported that the payment failed.',
    _ => 'Cliks has not confirmed payment. Order status: $status.',
  };
}

class PendingSubscriptionPayment {
  PendingSubscriptionPayment.fromOrder(CreateOrderResponse order, this.planName)
    : orderId = order.orderId,
      checkoutSession = order,
      previousMandateId = null;

  const PendingSubscriptionPayment._({
    required this.planName,
    this.orderId,
    this.checkoutSession,
    this.previousMandateId,
  });

  final String planName;
  final String? orderId;
  final CreateOrderResponse? checkoutSession;
  final String? previousMandateId;

  String get reference => orderId ?? previousMandateId!;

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

    // A previous app build could store a mandate reference. Retain it for
    // support and never send it to the standard order verification API.
    final mandateId = json['subscription_id'];
    if (mandateId is String && mandateId.isNotEmpty) {
      return PendingSubscriptionPayment._(
        planName: planName,
        previousMandateId: mandateId,
      );
    }
    throw const FormatException('Pending payment is missing its reference.');
  }

  Map<String, dynamic> toJson() => {
    if (checkoutSession != null) ...checkoutSession!.toJson(),
    if (orderId != null) 'order_id': orderId,
    if (previousMandateId != null) 'subscription_id': previousMandateId,
    'planName': planName,
  };
}

class CashfreeCheckout {
  static bool _checkoutActive = false;

  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<String> launch(CreateOrderResponse order) async {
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
        final session = CFSessionBuilder()
            .setEnvironment(order.environment)
            .setOrderId(order.orderId)
            .setPaymentSessionId(order.paymentSessionId)
            .build();
        final payment = CFWebCheckoutPaymentBuilder()
            .setSession(session)
            .build();
        final gateway = CFPaymentGatewayService();
        gateway.setCallback(
          (verifiedOrderId) {
            if (verifiedOrderId == order.orderId && !result.isCompleted) {
              result.complete(verifiedOrderId);
            }
          },
          (error, orderId) {
            if (orderId == order.orderId ||
                orderId.isEmpty ||
                orderId == 'order_id_not_found') {
              final message = error.getMessage()?.trim();
              fail(
                message?.isNotEmpty == true
                    ? message!
                    : 'Cashfree checkout was cancelled or failed.',
              );
            }
          },
        );
        gateway.doPayment(payment);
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
      if (!result.isCompleted) result.complete(order.orderId);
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
    final order = await repository.createOrder(request);
    final pending = PendingSubscriptionPayment.fromOrder(
      order,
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
      if (!error.canRetryOrder) rethrow;
      if (pending.checkoutSession == null) {
        throw const CheckoutException(
          'This order has no saved checkout session. Contact Cliks support before paying again.',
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
    // The SDK callback confirms only which order returned from checkout.
    // Check the backend immediately for that same order before granting access.
    final verifiedOrderId = await checkout.launch(pending.checkoutSession!);
    if (verifiedOrderId != pending.orderId) {
      throw const CheckoutException(
        'Cashfree returned a different order. Check the saved order status.',
      );
    }
    onStage(SubscriptionPaymentStage.verifying);
    return _verify(pending, verifiedOrderId: verifiedOrderId);
  }

  Future<VerifyPaymentResponse> _verify(
    PendingSubscriptionPayment pending, {
    String? verifiedOrderId,
  }) async {
    final orderId = verifiedOrderId ?? pending.orderId;
    if (orderId == null) {
      throw const CheckoutException(
        'This earlier mandate needs reconciliation by Cliks support. Keep the reference before making another payment.',
      );
    }

    final result = await repository.verifyPayment(orderId, pending.planName);
    if (result.isPaid || result.isTerminalFailure) {
      await _storage.delete(key: _pendingKey);
    }
    if (!result.isPaid) throw UnpaidSubscriptionException(result.status);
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
