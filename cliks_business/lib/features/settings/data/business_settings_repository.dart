import 'dart:convert';

import '../../../core/network/cliks_auth_service.dart';

/// The configuration shared by Books Settings and the web customization page.
class BusinessSettingsRepository {
  BusinessSettingsRepository({
    required this.accountEmail,
    required this.branchId,
    CliksAuthService? auth,
  }) : _auth = auth ?? CliksAuthService.instance;

  final String accountEmail;
  final String? branchId;
  final CliksAuthService _auth;

  static const _profileFields = {
    'companyName': 'business_name',
    'gstinRef': 'gstin',
    'stateRegistered': 'state_registered',
    'registeredAddress': 'address',
    'pincode': 'pincode',
  };

  static const _loyaltyFields = {
    'loyaltyEnabled',
    'loyalty',
    'loyaltyRsPer1Point',
    'loyaltyPointsPer1Rs',
    'loyaltyMaxClaimPercent',
  };

  Future<Map<String, dynamic>> load() async {
    final responses = await Future.wait([
      _request('GET', '/settings'),
      _request('GET', '/profile'),
    ]);
    final settings = _configuration(responses[0]);
    final profile = responses[1];
    final profileSettings = _configuration(_asMap(profile['settings']));
    return {
      for (final field in {
        ..._profileFields,
        'phone': 'phone',
        'email': 'email',
      }.entries)
        if (profile.containsKey(field.value)) field.key: profile[field.value],
      ...profileSettings,
      ...settings,
    };
  }

  Future<Map<String, dynamic>> save(Map<String, dynamic> changes) async {
    await _writeAndVerify('/settings', changes, configuration: true);

    final profile = {
      for (final field in _profileFields.entries)
        if (changes.containsKey(field.key)) field.value: changes[field.key],
    };
    await _writeAndVerify('/profile', profile);

    final loyalty = {
      for (final key in _loyaltyFields)
        if (changes.containsKey(key)) key: changes[key],
    };
    // The web Settings page also updates the program used when awarding points.
    if (loyalty.isNotEmpty) {
      await _request('PATCH', '/loyalty/program-settings', body: loyalty);
    }
    return load();
  }

  Future<void> _writeAndVerify(
    String endpoint,
    Map<String, dynamic> changes, {
    bool configuration = false,
  }) async {
    if (changes.isEmpty) return;
    await _request('PATCH', endpoint, body: changes);
    final response = await _request('GET', endpoint);
    final persisted = configuration ? _configuration(response) : response;
    final missing = changes.keys.where(
      (key) =>
          !persisted.containsKey(key) ||
          !_matches(persisted[key], changes[key]),
    );
    if (missing.isNotEmpty) {
      throw StateError('$endpoint did not persist ${missing.join(', ')}.');
    }
  }

  static bool _matches(Object? saved, Object? requested) {
    if (saved == requested) return true;
    if (requested is num && saved is String) {
      return num.tryParse(saved) == requested;
    }
    if (requested is bool) {
      final value = saved?.toString().toLowerCase();
      return value == requested.toString() || value == (requested ? '1' : '0');
    }
    if (requested == '' && saved == null || requested == null && saved == '') {
      return true;
    }
    return saved?.toString() == requested?.toString();
  }

  static Map<String, dynamic> _configuration(Map<String, dynamic> response) {
    final settings = _asMap(response['settings']);
    return {
      ...response,
      ...settings,
      for (final key in ['deliveryChallan', 'logoUrl', 'signatureUrl'])
        if (response.containsKey(key)) key: response[key],
    }..remove('settings');
  }

  static Map<String, dynamic> _asMap(Object? value) {
    if (value is String && value.trim().isNotEmpty) value = jsonDecode(value);
    return value is Map<String, dynamic> ? value : {};
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String endpoint, {
    Map<String, dynamic>? body,
  }) async {
    final response = await _auth.sendAuthorized(
      method: method,
      endpoint: endpoint,
      body: body,
      accountEmail: accountEmail,
      branchId: branchId,
    );
    final result = response.body.trim().isEmpty
        ? <String, dynamic>{}
        : _asMap(response.body);
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        result['success'] == false) {
      throw CliksAuthException(
        statusCode: response.statusCode,
        message:
            (result['message'] ?? result['error'])?.toString() ??
            '$method $endpoint failed (HTTP ${response.statusCode}).',
      );
    }
    if (method == 'GET' && result.isEmpty) {
      throw FormatException('Empty response from $endpoint.');
    }
    return result['data'] is Map<String, dynamic>
        ? result['data'] as Map<String, dynamic>
        : result;
  }
}
