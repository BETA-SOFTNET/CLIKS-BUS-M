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

  static const _settingsEndpoint = '/settings';
  static const _profileEndpoint = '/profile';
  static const _loyaltyEndpoint = '/loyalty/program-settings';

  static const _profileFields = {
    'companyName': 'business_name',
    'gstinRef': 'gstin',
    'phone': 'phone',
    'registeredAddress': 'address',
  };

  static const _loyaltyFields = {
    'loyaltyEnabled': 'loyalty_enabled',
    'loyaltyRsPer1Point': 'loyalty_rs_per_1_point',
    'pointValueCurrency': 'point_value_currency',
    'loyaltyMaxClaimPercent': 'loyalty_max_claim_percent',
  };

  Future<Map<String, dynamic>> load() async {
    final (settings, profile, loyalty) = await _readAll();
    return _combine(settings, profile, loyalty);
  }

  Future<Map<String, dynamic>> save(Map<String, dynamic> changes) async {
    final settings = <String, dynamic>{};
    final profile = <String, dynamic>{};
    final loyalty = <String, dynamic>{};
    for (final MapEntry(:key, :value) in changes.entries) {
      if (_profileFields[key] case final field?) {
        profile[field] = value;
      } else if (_loyaltyFields.containsKey(key)) {
        loyalty[key] = value;
      } else {
        settings[key] = value;
      }
    }

    // Wait for each write to complete before beginning the next one. Both
    // settings and profile may be stored on the same record by the API.
    if (settings.isNotEmpty) {
      try {
        await _request('PUT', _settingsEndpoint, body: settings);
      } on CliksAuthException catch (error) {
        if (error.statusCode != 405 && error.statusCode != 501) rethrow;
        await _request('PATCH', _settingsEndpoint, body: settings);
      }
    }
    if (profile.isNotEmpty) {
      await _request('PUT', _profileEndpoint, body: profile);
    }
    if (loyalty.isNotEmpty) {
      await _request('PATCH', _loyaltyEndpoint, body: loyalty);
    }

    final (savedSettings, savedProfile, savedLoyalty) = await _readAll(
      requireLoyalty: loyalty.isNotEmpty,
    );
    _verify(_settingsEndpoint, settings, savedSettings);
    _verify(_profileEndpoint, profile, savedProfile);
    _verify(_loyaltyEndpoint, loyalty, savedLoyalty);
    return _combine(savedSettings, savedProfile, savedLoyalty);
  }

  Future<(Map<String, dynamic>, Map<String, dynamic>, Map<String, dynamic>)>
  _readAll({bool requireLoyalty = false}) async {
    final responses = await Future.wait([
      _request('GET', _settingsEndpoint),
      _request('GET', _profileEndpoint),
      _readLoyalty(requireLoyalty: requireLoyalty),
    ]);
    return (_configuration(responses[0]), responses[1], responses[2]);
  }

  Future<Map<String, dynamic>> _readLoyalty({
    required bool requireLoyalty,
  }) async {
    try {
      final data = await _request('GET', _loyaltyEndpoint);
      return {
        for (final field in _loyaltyFields.entries)
          if (data.containsKey(field.key) || data.containsKey(field.value))
            field.key: data[field.key] ?? data[field.value],
      };
    } on CliksAuthException catch (error) {
      // The program can be unavailable for accounts without Rewards access.
      if (!requireLoyalty && {403, 404, 501}.contains(error.statusCode)) {
        return {};
      }
      rethrow;
    }
  }

  static Map<String, dynamic> _combine(
    Map<String, dynamic> settings,
    Map<String, dynamic> profile,
    Map<String, dynamic> loyalty,
  ) {
    final combined = {
      for (final field in {
        'stateRegistered': 'state_registered',
        'pincode': 'pincode',
        'email': 'email',
      }.entries)
        if (profile.containsKey(field.value)) field.key: profile[field.value],
      ..._configuration(_storedSettings(profile['settings'])),
      ...settings,
      for (final field in _profileFields.entries)
        if (profile.containsKey(field.value)) field.key: profile[field.value],
      ...loyalty,
    };
    combined['invoicePrefix'] = _invoicePrefix(combined);
    return combined;
  }

  static String? invoicePrefixFromSettings(Map<String, dynamic> response) =>
      _invoicePrefix(_configuration(response));

  static String? _invoicePrefix(Map<String, dynamic> settings) =>
      (settings.containsKey('invoicePrefix')
              ? settings['invoicePrefix']
              : settings['prefixSale'])
          ?.toString()
          .trim();

  static void _verify(
    String endpoint,
    Map<String, dynamic> changes,
    Map<String, dynamic> persisted,
  ) {
    final missing = changes.keys.where((key) {
      final value = persisted[key];
      final saved = key == 'booksBeginDate' && value is String
          ? value.split('T').first
          : value;
      return !persisted.containsKey(key) || !_matches(saved, changes[key]);
    });
    if (missing.isNotEmpty) {
      throw StateError('$endpoint did not persist ${missing.join(', ')}.');
    }
  }

  static bool _matches(Object? saved, Object? requested) {
    if (saved == requested) return true;
    if (requested is num) {
      final number = num.tryParse(saved?.toString() ?? '');
      return number == requested;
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
    return {
      ...response,
      ..._storedSettings(response['settings']),
      for (final key in [
        'allowCreditSales',
        'deliveryChallan',
        'ewayBill',
        'invoicePrefix',
        'kioskMode',
        'logoUrl',
        'showProductPictures',
        'signatureUrl',
        'thermalFormat',
      ])
        if (response.containsKey(key)) key: response[key],
    }..remove('settings');
  }

  static Map<String, dynamic> _storedSettings(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      value = _decode(value);
    }
    return value is Map<String, dynamic> ? value : {};
  }

  static Object? _decode(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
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
    final result = _decode(response.body);
    final payload = result is Map<String, dynamic> ? result : null;
    final status = response.statusCode;
    if (status < 200 || status >= 300 || payload?['success'] == false) {
      final error = payload?['error'];
      final message =
          payload?['message'] ?? (error is Map ? error['message'] : error);
      throw CliksAuthException(
        statusCode: status,
        message: message is String && message.trim().isNotEmpty
            ? message
            : '$method $endpoint failed (HTTP $status).',
      );
    }

    if (method != 'GET') {
      if (response.body.trim().isEmpty || payload != null) return {};
    } else if (payload != null) {
      if (payload['data'] case final Map<String, dynamic> data) return data;
      if (!payload.containsKey('data')) {
        if (!payload.containsKey('success')) return payload;
        final fields = Map.of(payload)
          ..remove('success')
          ..remove('message');
        if (fields.isNotEmpty) return fields;
      }
    }
    throw FormatException('Invalid response from $method $endpoint.');
  }
}
