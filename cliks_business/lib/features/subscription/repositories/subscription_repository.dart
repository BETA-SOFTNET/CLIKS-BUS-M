import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/cliks_auth_service.dart';
import '../models/subscription_models.dart';

class SubscriptionApiException implements Exception {
  const SubscriptionApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Books subscription API. Cashfree credentials and entitlement updates live
/// on this backend. The Flutter client only receives a checkout session.
class SubscriptionRepository {
  SubscriptionRepository({
    required this.accountEmail,
    required this.branchId,
    this.client,
    CliksAuthService? auth,
    this.baseUrl = defaultBaseUrl,
    this.recurringCreatePath = const String.fromEnvironment(
      'CLIKS_SUBSCRIPTION_CREATE_PATH',
    ),
    this.recurringVerifyPath = const String.fromEnvironment(
      'CLIKS_SUBSCRIPTION_VERIFY_PATH',
    ),
    this.timeout = const Duration(seconds: 20),
  }) : _auth = auth ?? CliksAuthService.instance;

  static const productionBaseUrl = 'https://cliksbusiness.com/api/v1';

  static const defaultBaseUrl = String.fromEnvironment(
    'CLIKS_SUBSCRIPTION_API_URL',
    defaultValue: productionBaseUrl,
  );

  final String accountEmail;
  final String branchId;
  final http.Client? client;
  final CliksAuthService _auth;
  final String baseUrl;
  final Duration timeout;
  final String recurringCreatePath;
  final String recurringVerifyPath;

  bool get usesRecurringCheckout =>
      recurringCreatePath.isNotEmpty || recurringVerifyPath.isNotEmpty;

  bool get canVerifyRecurring =>
      _isApiPath(recurringCreatePath) && _isApiPath(recurringVerifyPath);

  static bool _isApiPath(String path) =>
      RegExp(r'^/[A-Za-z0-9_-]+(?:/[A-Za-z0-9_-]+)*$').hasMatch(path);

  void _requireRecurringEndpoints() {
    if (!canVerifyRecurring) {
      throw const SubscriptionApiException(
        'Recurring checkout is unavailable. Cliks must configure its subscription endpoints.',
      );
    }
  }

  Future<TrialConfig> getTrialConfig() async => TrialConfig.fromJson(
    await _request('GET', '/public/trial-config', public: true),
  );

  Future<TrialResponse> startTrial() async => TrialResponse.fromJson(
    await _request('POST', '/profile/start-trial', body: {}),
  );

  Future<CreateOrderResponse> createOrder(
    CreateOrderRequest request,
  ) async => CreateOrderResponse.fromJson(
    await _request(
      'POST',
      '/payments/create-order',
      body: request.toJson(),
      missingMessage:
          'Cliks could not create the order (HTTP 404). Checkout was not opened.',
    ),
  );

  Future<VerifyPaymentResponse> verifyPayment(
    String orderId,
    String planName,
  ) async => VerifyPaymentResponse.fromJson(
    await _request(
      'POST',
      '/payments/verify',
      body: {'order_id': orderId, 'planName': planName},
      missingMessage:
          'Cliks could not find this order or its verification endpoint (HTTP 404). Keep your order reference and contact support before paying again.',
    ),
  );

  Future<CreateSubscriptionResponse> createSubscription(
    CreateOrderRequest request,
  ) async {
    _requireRecurringEndpoints();
    return CreateSubscriptionResponse.fromJson(
      await _request(
        'POST',
        recurringCreatePath,
        body: {
          'planName': request.planName,
          'billingCycle': request.billingCycle.name,
          'customerName': request.customerName,
          'customerEmail': request.customerEmail,
          'customerPhone': request.customerPhone,
        },
      ),
    );
  }

  Future<VerifyPaymentResponse> verifySubscription(
    String subscriptionId,
  ) async {
    _requireRecurringEndpoints();
    return VerifyPaymentResponse.fromSubscriptionJson(
      await _request(
        'POST',
        recurringVerifyPath,
        body: {'subscription_id': subscriptionId},
        missingMessage:
            'Cliks could not find this subscription. Keep the reference and contact support before starting another checkout.',
      ),
    );
  }

  Future<ActiveSubscription?> getActiveSubscription() async {
    if (accountEmail.trim().isEmpty) return null;
    final profileBaseUrl = baseUrl == defaultBaseUrl ? _auth.baseUrl : baseUrl;
    try {
      final profile = await _request(
        'GET',
        '/profile',
        requestBaseUrl: profileBaseUrl,
      );
      final subscription = ActiveSubscription.fromProfile(profile);
      if (subscription != null) return subscription;
    } on SubscriptionApiException catch (error) {
      if (error.statusCode != 404) rethrow;
    }
    final user = await _request(
      'GET',
      '/auth/me',
      requestBaseUrl: profileBaseUrl,
    );
    final nestedUser = user['user'];
    return ActiveSubscription.fromProfile(
      nestedUser is Map<String, dynamic> ? {...nestedUser, ...user} : user,
    );
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String endpoint, {
    Map<String, dynamic>? body,
    bool public = false,
    String? missingMessage,
    String? requestBaseUrl,
  }) async {
    final uri = Uri.parse(
      '${(requestBaseUrl ?? baseUrl).replaceFirst(RegExp(r'/+$'), '')}$endpoint',
    );
    try {
      final http.Response response;
      if (public) {
        const headers = {'Accept': 'application/json'};
        response =
            await (client?.get(uri, headers: headers) ??
                    http.get(uri, headers: headers))
                .timeout(timeout);
      } else {
        if (accountEmail.trim().isEmpty) {
          throw const SubscriptionApiException(
            'Sign in to manage your subscription.',
          );
        }
        response = await _auth.sendAuthorized(
          method: method,
          endpoint: uri.toString(),
          body: body,
          accountEmail: accountEmail,
          branchId: branchId,
          requestTimeout: timeout,
        );
        debugPrint(
          '[SUBSCRIPTION API] $method $endpoint | status=${response.statusCode} | body=${response.body}',
        );
      }

      if (response.statusCode == 404 && missingMessage != null) {
        throw SubscriptionApiException(missingMessage, statusCode: 404);
      }
      Object? json;
      try {
        json = jsonDecode(response.body);
      } on FormatException {
        if (response.statusCode >= 200 && response.statusCode < 300) {
          throw const SubscriptionApiException(
            'The subscription server returned an invalid response.',
          );
        }
      }
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          json is! Map<String, dynamic> ||
          json['success'] != true) {
        final error = json is Map ? json['error'] : null;
        final message = json is Map
            ? json['message'] ?? (error is Map ? error['message'] : error)
            : null;
        throw SubscriptionApiException(
          message is String && message.isNotEmpty
              ? message
              : 'Subscription request failed (HTTP ${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }
      final data = json['data'];
      if (data is! Map<String, dynamic>) {
        throw const SubscriptionApiException(
          'The subscription response is missing its data.',
        );
      }
      return data;
    } on TimeoutException {
      throw const SubscriptionApiException(
        'The subscription request timed out. Try again.',
      );
    } on http.ClientException {
      throw const SubscriptionApiException(
        'Could not reach the subscription server.',
      );
    } on CliksAuthException catch (error) {
      throw SubscriptionApiException(
        error.message,
        statusCode: error.statusCode,
      );
    }
  }
}
