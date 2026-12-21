import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';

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
    String browserPage = const String.fromEnvironment(
      'CLIKS_CASHFREE_CHECKOUT_URL',
    ),
    Future<bool> Function(Uri)? openBrowser,
  }) : _browserPage = browserPage,
       _openBrowser = openBrowser ?? _launchBrowser;

  final String _browserPage;
  final Future<bool> Function(Uri) _openBrowser;

  static Future<bool> _launchBrowser(Uri uri) => launchUrl(
    uri,
    mode: LaunchMode.externalApplication,
    webOnlyWindowName: '_blank',
  );

  Future<void> launch(CreateOrderResponse order) => _open(
    order.environment,
    'paymentSessionId',
    order.paymentSessionId,
    checkoutUrl: order.checkoutUrl,
  );

  Future<void> launchSubscription(CreateSubscriptionResponse subscription) =>
      _open(
        subscription.environment,
        'subsSessionId',
        subscription.subscriptionSessionId,
      );

  Future<void> _open(
    CashfreeEnvironment environment,
    String sessionKey,
    String sessionId, {
    String? checkoutUrl,
  }) async {
    final hostedUrl = Uri.tryParse(checkoutUrl ?? '');
    final host = hostedUrl?.host ?? '';
    final isHostedCheckout =
        hostedUrl != null &&
        _isHttps(hostedUrl) &&
        (host == 'cashfree.com' ||
            host.endsWith('.cashfree.com') ||
            host == 'cliksbusiness.com' ||
            host.endsWith('.cliksbusiness.com'));

    if (sessionId.trim().isEmpty) {
      throw const CheckoutException(
        'Cashfree payment_session_id is empty. Please try creating the order again.',
      );
    }
    final Uri target;
    if (isHostedCheckout) {
      target = hostedUrl;
    } else if (_browserPage.isNotEmpty) {
      final bridge = Uri.tryParse(_browserPage);
      if (bridge == null || !_isHttps(bridge)) {
        throw const CheckoutException(
          'The browser checkout page is unavailable. Keep this reference and check again once Cliks checkout is available.',
        );
      }
      target = bridge.replace(
        fragment: Uri(
          queryParameters: {'mode': environment.name, sessionKey: sessionId},
        ).query,
      );
    } else if (kIsWeb) {
      final bridge = Uri.base.resolve('cashfree-checkout.html');
      if (!_isHttps(bridge)) {
        throw const CheckoutException(
          'The browser checkout page is unavailable. Keep this reference and check again once Cliks checkout is available.',
        );
      }
      target = bridge.replace(
        fragment: Uri(
          queryParameters: {'mode': environment.name, sessionKey: sessionId},
        ).query,
      );
    } else {
      final cfHost = environment == CashfreeEnvironment.sandbox
          ? 'payments-test.cashfree.com'
          : 'payments.cashfree.com';
      final cfPath = sessionKey == 'subsSessionId'
          ? '/subscriptions/'
          : '/order/';
      target = Uri.https(cfHost, cfPath).replace(fragment: sessionId);
    }

    debugPrint(
      '[CASHFREE CHECKOUT] env=${environment.name} | key=$sessionKey | sessionLen=${sessionId.length} | target=$target',
    );
    try {
      if (await _openBrowser(target)) return;
    } catch (_) {
      // Launcher exceptions can contain the private checkout URL.
    }
    throw const CheckoutException('Cashfree could not open in your browser.');
  }

  static bool _isHttps(Uri uri) =>
      uri.scheme == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty;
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
    if (onCheckout == null) {
      await openCheckout();
    } else if (!await onCheckout(pending, openCheckout)) {
      throw const CheckoutDeferred();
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
