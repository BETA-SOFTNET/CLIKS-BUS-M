import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/network/cliks_auth_service.dart';
import '../models/marketing_models.dart';

class MarketingApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;

  const MarketingApiException({
    required this.statusCode,
    required this.message,
    this.errorCode,
  });

  bool get isUnauthorized => statusCode == 401 || statusCode == 403;

  @override
  String toString() =>
      'MarketingApiException($statusCode, $errorCode): $message';
}

typedef MarketingTokenResolver = Future<String?> Function(String? accountEmail);

class MarketingApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'CLIKS_BOOKS_API_URL',
    defaultValue: 'https://api.cliksbusiness.com/api/v1',
  );

  final String baseUrl;
  final http.Client _client;
  final MarketingTokenResolver _tokenResolver;
  final bool _usesDefaultAuth;
  final Duration timeout;

  MarketingApiService({
    String? baseUrl,
    http.Client? client,
    MarketingTokenResolver? tokenResolver,
    this.timeout = const Duration(seconds: 20),
  })  : baseUrl = (baseUrl ?? defaultBaseUrl).replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client(),
        _usesDefaultAuth = tokenResolver == null,
        _tokenResolver = tokenResolver ?? _defaultTokenResolver;

  static Future<String?> _defaultTokenResolver(String? accountEmail) {
    return CliksAuthService.instance.ensureValidCliksToken(
      accountEmail: accountEmail,
    );
  }

  Uri _buildUri(String endpoint) {
    final normalizedPath = endpoint.startsWith('/') ? endpoint : '/$endpoint';
    return Uri.parse('$baseUrl$normalizedPath');
  }

  Future<Map<String, String>> _buildHeaders({
    String? accountEmail,
    String? branchId,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final token = await _tokenResolver(accountEmail);
    if (token != null && token.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${token.trim()}';
    }
    final cleanBranch = (branchId ?? '').trim();
    if (cleanBranch.isNotEmpty && cleanBranch != 'All Showrooms') {
      headers['x-branch-id'] = cleanBranch;
    }
    return headers;
  }

  dynamic _parseEnvelope(http.Response response) {
    final raw = response.body.trim();
    if (raw.isEmpty) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return <String, dynamic>{};
      }
      throw MarketingApiException(
        statusCode: response.statusCode,
        message: _friendlyHttpError(response.statusCode),
      );
    }

    dynamic decoded;
    try {
      decoded = json.decode(raw);
    } catch (_) {
      throw MarketingApiException(
        statusCode: response.statusCode,
        message: 'Invalid server response format.',
        errorCode: 'INVALID_JSON',
      );
    }

    if (decoded is Map<String, dynamic>) {
      final isSuccessFlag = decoded['success'];
      if (response.statusCode >= 400 || isSuccessFlag == false) {
        throw MarketingApiException(
          statusCode: response.statusCode >= 400 ? response.statusCode : 400,
          message: decoded['message']?.toString() ??
              decoded['error']?.toString() ??
              _friendlyHttpError(response.statusCode),
          errorCode: decoded['error']?.toString(),
        );
      }
      if (decoded.containsKey('data')) {
        return decoded['data'];
      }
      return decoded;
    }

    if (response.statusCode >= 400) {
      throw MarketingApiException(
        statusCode: response.statusCode,
        message: _friendlyHttpError(response.statusCode),
      );
    }
    return decoded;
  }

  String _friendlyHttpError(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Invalid marketing request parameters.';
      case 401:
        return 'Session expired. Please sign in again.';
      case 403:
        return 'Access denied for this business or branch.';
      case 404:
        return 'Marketing resource not found.';
      case 422:
        return 'Validation failed. Please check your input.';
      default:
        if (statusCode >= 500) {
          return 'Server error ($statusCode). Please try again.';
        }
        return 'Request failed ($statusCode).';
    }
  }

  Future<dynamic> _execute(
    String method,
    Uri uri,
    String? accountEmail,
    String? branchId,
    Future<http.Response> Function(Map<String, String> headers) requestFn,
  ) async {
    final headers = await _buildHeaders(
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final sw = Stopwatch()..start();
    final hasAuth = headers.containsKey('Authorization');
    final branch = headers['x-branch-id'];
    debugPrint(
      '[MARKETING API REQUEST] $method $uri (auth: $hasAuth${branch != null ? ', branch: $branch' : ''})',
    );
    try {
      var response = await requestFn(headers).timeout(timeout);
      if (response.statusCode == 401 && _usesDefaultAuth) {
        final refreshed = await CliksAuthService.instance.refreshCliksSession(
          accountEmail: accountEmail,
        );
        if (refreshed != null && refreshed.isNotEmpty) {
          final retryHeaders = {
            ...headers,
            'Authorization': 'Bearer $refreshed',
          };
          debugPrint('[MARKETING API RETRY] $method $uri (retry_count=1)');
          response = await requestFn(retryHeaders).timeout(timeout);
        }
      }
      sw.stop();
      debugPrint(
        '[MARKETING API RESPONSE] $method $uri | Status: ${response.statusCode} | ${sw.elapsedMilliseconds}ms',
      );
      return _parseEnvelope(response);
    } on MarketingApiException catch (e) {
      sw.stop();
      debugPrint(
        '[MARKETING API ERROR] $method $uri | Status: ${e.statusCode} | ${e.message}',
      );
      rethrow;
    } on TimeoutException {
      throw const MarketingApiException(
        statusCode: 408,
        message: 'Request timed out. Please try again.',
        errorCode: 'TIMEOUT',
      );
    } on SocketException {
      throw const MarketingApiException(
        statusCode: 0,
        message: 'Network error. Please check your internet connection.',
        errorCode: 'NETWORK_ERROR',
      );
    } catch (e) {
      throw MarketingApiException(
        statusCode: 0,
        message: 'Unexpected marketing API error: $e',
      );
    }
  }

  Future<dynamic> _get(
    String endpoint, {
    String? accountEmail,
    String? branchId,
  }) {
    final uri = _buildUri(endpoint);
    return _execute(
      'GET',
      uri,
      accountEmail,
      branchId,
      (headers) => _client.get(uri, headers: headers),
    );
  }

  Future<dynamic> _post(
    String endpoint, {
    Map<String, dynamic>? body,
    String? accountEmail,
    String? branchId,
  }) {
    final uri = _buildUri(endpoint);
    return _execute(
      'POST',
      uri,
      accountEmail,
      branchId,
      (headers) => _client.post(
        uri,
        headers: headers,
        body: body != null ? json.encode(body) : null,
      ),
    );
  }

  Future<dynamic> _put(
    String endpoint, {
    required Map<String, dynamic> body,
    String? accountEmail,
    String? branchId,
  }) {
    final uri = _buildUri(endpoint);
    return _execute(
      'PUT',
      uri,
      accountEmail,
      branchId,
      (headers) => _client.put(
        uri,
        headers: headers,
        body: json.encode(body),
      ),
    );
  }

  Future<dynamic> _patch(
    String endpoint, {
    Map<String, dynamic>? body,
    String? accountEmail,
    String? branchId,
  }) {
    final uri = _buildUri(endpoint);
    return _execute(
      'PATCH',
      uri,
      accountEmail,
      branchId,
      (headers) => _client.patch(
        uri,
        headers: headers,
        body: body != null ? json.encode(body) : null,
      ),
    );
  }

  Future<dynamic> _delete(
    String endpoint, {
    String? accountEmail,
    String? branchId,
  }) {
    final uri = _buildUri(endpoint);
    return _execute(
      'DELETE',
      uri,
      accountEmail,
      branchId,
      (headers) => _client.delete(uri, headers: headers),
    );
  }

  // ── 1. CAMPAIGNS ──
  Future<List<MarketingCampaignModel>> getCampaigns({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _get(
      '/marketing',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return _extractList(data).map(MarketingCampaignModel.fromJson).toList();
  }

  Future<MarketingCampaignModel> createCampaign(
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final data = await _post(
        '/marketing/campaigns',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return MarketingCampaignModel.fromJson(_extractMap(data));
    } on MarketingApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      final data = await _post(
        '/marketing',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return MarketingCampaignModel.fromJson(_extractMap(data));
    }
  }

  Future<MarketingCampaignModel> updateCampaign(
    String id,
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final data = await _put(
        '/marketing/campaigns/$id',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return MarketingCampaignModel.fromJson(_extractMap(data));
    } on MarketingApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      final data = await _put(
        '/marketing/$id',
        body: payload,
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return MarketingCampaignModel.fromJson(_extractMap(data));
    }
  }

  Future<void> deleteCampaign(
    String id, {
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      await _delete(
        '/marketing/campaigns/$id',
        accountEmail: accountEmail,
        branchId: branchId,
      );
    } on MarketingApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      await _delete(
        '/marketing/$id',
        accountEmail: accountEmail,
        branchId: branchId,
      );
    }
  }

  Future<Map<String, dynamic>> launchCampaign(
    String id, {
    String? accountEmail,
    String? branchId,
  }) async {
    try {
      final data = await _post(
        '/marketing/campaigns/$id/launch',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return _extractMap(data);
    } on MarketingApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      final data = await _post(
        '/marketing/$id/launch',
        accountEmail: accountEmail,
        branchId: branchId,
      );
      return _extractMap(data);
    }
  }

  // ── 2. TEMPLATES ──
  Future<List<MarketingTemplateModel>> getTemplates({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _get(
      '/marketing/templates',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return _extractList(data).map(MarketingTemplateModel.fromJson).toList();
  }

  Future<MarketingTemplateModel> createTemplate(
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _post(
      '/marketing/templates',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return MarketingTemplateModel.fromJson(_extractMap(data));
  }

  Future<MarketingTemplateModel> updateTemplate(
    String id,
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _put(
      '/marketing/templates/$id',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return MarketingTemplateModel.fromJson(_extractMap(data));
  }

  Future<void> deleteTemplate(
    String id, {
    String? accountEmail,
    String? branchId,
  }) async {
    await _delete(
      '/marketing/templates/$id',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  // ── 3. AUTOMATIONS ──
  Future<List<MarketingAutomationModel>> getAutomations({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _get(
      '/marketing/automations',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return _extractList(data).map(MarketingAutomationModel.fromJson).toList();
  }

  Future<MarketingAutomationModel> createAutomation(
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _post(
      '/marketing/automations',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return MarketingAutomationModel.fromJson(_extractMap(data));
  }

  Future<MarketingAutomationModel> updateAutomation(
    String id,
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _put(
      '/marketing/automations/$id',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return MarketingAutomationModel.fromJson(_extractMap(data));
  }

  Future<void> deleteAutomation(
    String id, {
    String? accountEmail,
    String? branchId,
  }) async {
    await _delete(
      '/marketing/automations/$id',
      accountEmail: accountEmail,
      branchId: branchId,
    );
  }

  Future<Map<String, dynamic>> toggleAutomation(
    String id, {
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _patch(
      '/marketing/automations/$id/toggle',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return _extractMap(data);
  }

  Future<Map<String, dynamic>> triggerAutomation(
    String id, {
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _post(
      '/marketing/automations/$id/trigger',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return _extractMap(data);
  }

  // ── 4. ROI ANALYTICS & BULK EMAIL ──
  Future<MarketingRoiAnalyticsModel> getROIAnalytics({
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _get(
      '/marketing/roi-analytics',
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return MarketingRoiAnalyticsModel.fromJson(_extractMap(data));
  }

  Future<MarketingBulkSendResult> sendBulkEmail(
    Map<String, dynamic> payload, {
    String? accountEmail,
    String? branchId,
  }) async {
    final data = await _post(
      '/mail/bulk-send',
      body: payload,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    return MarketingBulkSendResult.fromJson(_extractMap(data));
  }

  List<Map<String, dynamic>> _extractList(dynamic data) {
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (data is Map) {
      for (final key in const ['items', 'rows', 'results', 'list', 'data']) {
        final nested = data[key];
        if (nested is List) {
          return nested
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    }
    return const [];
  }

  Map<String, dynamic> _extractMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const {};
  }
}
