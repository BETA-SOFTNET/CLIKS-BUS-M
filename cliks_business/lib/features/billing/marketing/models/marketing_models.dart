class MarketingCampaignModel {
  final String id;
  final String name;
  final String channel;
  final String status;
  final int sentCount;
  final String subject;
  final String body;
  final String targetAudience;
  final String? scheduledAt;
  final double? budget;
  final double? revenue;
  final int? conversions;
  final int? openedCount;
  final int? clickedCount;
  final String? couponCode;
  final bool recurring;
  final String? createdAt;
  final Map<String, dynamic> raw;

  const MarketingCampaignModel({
    required this.id,
    required this.name,
    this.channel = 'email',
    this.status = 'draft',
    this.sentCount = 0,
    this.subject = '',
    this.body = '',
    this.targetAudience = 'all_customers',
    this.scheduledAt,
    this.budget,
    this.revenue,
    this.conversions,
    this.openedCount,
    this.clickedCount,
    this.couponCode,
    this.recurring = false,
    this.createdAt,
    this.raw = const {},
  });

  factory MarketingCampaignModel.fromJson(Map<String, dynamic> json) {
    return MarketingCampaignModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: (json['name'] ?? json['title'] ?? '').toString(),
      channel: (json['channel'] ?? 'email').toString().toLowerCase(),
      status: (json['status'] ?? 'draft').toString().toLowerCase(),
      sentCount: _toInt(json['sent_count'] ?? json['sentCount']) ?? 0,
      subject: (json['subject'] ?? '').toString(),
      body: (json['body'] ?? json['message'] ?? '').toString(),
      targetAudience:
          (json['target_audience'] ?? json['targetAudience'] ?? 'all_customers')
              .toString(),
      scheduledAt: _nullableStr(json['scheduled_at'] ?? json['scheduledAt']),
      budget: _toDouble(json['budget'] ?? json['cost'] ?? json['total_spent']),
      revenue: _toDouble(json['revenue'] ?? json['revenue_generated']),
      conversions: _toInt(json['conversions'] ?? json['conversion_count']),
      openedCount: _toInt(json['opened_count'] ?? json['openedCount']),
      clickedCount: _toInt(json['clicked_count'] ?? json['clickedCount']),
      couponCode: _nullableStr(json['coupon_code'] ?? json['coupon']),
      recurring: json['recurring'] == true || json['is_recurring'] == true,
      createdAt: _nullableStr(json['created_at'] ?? json['createdAt']),
      raw: Map<String, dynamic>.from(json),
    );
  }

  bool get isEligibleForLaunch =>
      status == 'draft' || status == 'scheduled' || status == 'failed';
}

class MarketingTemplateModel {
  final String id;
  final String name;
  final String subject;
  final String body;
  final String channel;
  final String? category;
  final bool? isVerified;
  final String? createdAt;

  const MarketingTemplateModel({
    required this.id,
    required this.name,
    required this.subject,
    required this.body,
    this.channel = 'email',
    this.category,
    this.isVerified,
    this.createdAt,
  });

  factory MarketingTemplateModel.fromJson(Map<String, dynamic> json) {
    final hasVerifiedFlag =
        json.containsKey('is_verified') || json.containsKey('verified');
    final verified = hasVerifiedFlag
        ? (json['is_verified'] == true || json['verified'] == true)
        : null;
    return MarketingTemplateModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: (json['name'] ?? json['title'] ?? '').toString(),
      subject: (json['subject'] ?? '').toString(),
      body: (json['body'] ?? json['content'] ?? '').toString(),
      channel: (json['channel'] ?? 'email').toString().toLowerCase(),
      category: _nullableStr(json['category']),
      isVerified: verified,
      createdAt: _nullableStr(json['created_at'] ?? json['createdAt']),
    );
  }
}

class MarketingAutomationModel {
  final String id;
  final String name;
  final String triggerEvent;
  final String? templateId;
  final String? templateName;
  final String channel;
  final String? timing;
  final bool isActive;
  final int? sentCount;
  final int? conversionCount;
  final String? lastTriggeredAt;

  const MarketingAutomationModel({
    required this.id,
    required this.name,
    required this.triggerEvent,
    this.templateId,
    this.templateName,
    this.channel = 'email',
    this.timing,
    this.isActive = true,
    this.sentCount,
    this.conversionCount,
    this.lastTriggeredAt,
  });

  factory MarketingAutomationModel.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['status']?.toString().toLowerCase();
    final active = json.containsKey('is_active')
        ? json['is_active'] == true
        : json.containsKey('active')
            ? json['active'] == true
            : rawStatus == 'active' || rawStatus == 'enabled';
    return MarketingAutomationModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: (json['name'] ?? json['title'] ?? '').toString(),
      triggerEvent:
          (json['trigger_event'] ?? json['triggerEvent'] ?? '').toString(),
      templateId: _nullableStr(json['template_id'] ?? json['templateId']),
      templateName:
          _nullableStr(json['template_name'] ?? json['templateName']),
      channel: (json['channel'] ?? 'email').toString().toLowerCase(),
      timing: _nullableStr(json['timing'] ?? json['delay']),
      isActive: active,
      sentCount: _toInt(json['sent_count'] ?? json['sent']),
      conversionCount: _toInt(json['conversion_count'] ?? json['conversions']),
      lastTriggeredAt:
          _nullableStr(json['last_triggered_at'] ?? json['lastTriggeredAt']),
    );
  }
}

class MarketingRoiAnalyticsModel {
  final double totalSpent;
  final double revenueGenerated;
  final double? roiPercent;
  final int? totalDelivered;
  final int? totalConversions;
  final double? conversionRate;
  final List<Map<String, dynamic>> campaignBreakdown;
  final bool hasData;

  const MarketingRoiAnalyticsModel({
    this.totalSpent = 0,
    this.revenueGenerated = 0,
    this.roiPercent,
    this.totalDelivered,
    this.totalConversions,
    this.conversionRate,
    this.campaignBreakdown = const [],
    this.hasData = false,
  });

  factory MarketingRoiAnalyticsModel.fromJson(Map<String, dynamic> json) {
    final spent =
        _toDouble(json['total_spent'] ?? json['totalSpent'] ?? json['cost']) ??
            0.0;
    final revenue = _toDouble(
          json['revenue_generated'] ??
              json['revenueGenerated'] ??
              json['revenue'],
        ) ??
        0.0;
    final backendRoi = _toDouble(json['roi_percent'] ?? json['roiPercent']);
    final delivered = _toInt(json['total_delivered'] ?? json['delivered']);
    final conversions =
        _toInt(json['total_conversions'] ?? json['conversions']);
    final backendConvRate =
        _toDouble(json['conversion_rate'] ?? json['conversionRate']);

    final rawList = json['campaigns'] ?? json['campaign_breakdown'];
    final breakdown = rawList is List
        ? rawList
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : const <Map<String, dynamic>>[];

    return MarketingRoiAnalyticsModel(
      totalSpent: spent,
      revenueGenerated: revenue,
      roiPercent: backendRoi,
      totalDelivered: delivered,
      totalConversions: conversions,
      conversionRate: backendConvRate,
      campaignBreakdown: breakdown,
      hasData: json.isNotEmpty,
    );
  }

  /// Uses authoritative backend `roi_percent` when provided; otherwise computes
  /// safely only when `totalSpent > 0`, never returning NaN or Infinity.
  double? get effectiveRoiPercent {
    if (roiPercent != null && roiPercent!.isFinite) return roiPercent;
    if (!hasData) return null;
    if (totalSpent <= 0) return 0.0;
    final computed = ((revenueGenerated - totalSpent) / totalSpent) * 100.0;
    return computed.isFinite ? computed : 0.0;
  }

  double? get effectiveConversionRate {
    if (conversionRate != null && conversionRate!.isFinite) {
      return conversionRate;
    }
    if (totalDelivered != null &&
        totalDelivered! > 0 &&
        totalConversions != null) {
      return (totalConversions! / totalDelivered!) * 100.0;
    }
    return null;
  }
}

class MarketingBulkSendResult {
  final int sent;
  final int failed;
  final String? message;

  const MarketingBulkSendResult({
    this.sent = 0,
    this.failed = 0,
    this.message,
  });

  factory MarketingBulkSendResult.fromJson(Map<String, dynamic> json) {
    return MarketingBulkSendResult(
      sent: _toInt(json['sent'] ?? json['sent_count']) ?? 0,
      failed: _toInt(json['failed'] ?? json['failed_count']) ?? 0,
      message: _nullableStr(json['message']),
    );
  }
}

String? _nullableStr(dynamic value) {
  if (value == null) return null;
  final str = value.toString().trim();
  return str.isEmpty ? null : str;
}

int? _toInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim());
}

double? _toDouble(dynamic value) {
  if (value == null) return null;
  if (value is double) return value.isFinite ? value : null;
  if (value is num) {
    final d = value.toDouble();
    return d.isFinite ? d : null;
  }
  final parsed = double.tryParse(value.toString().trim());
  return (parsed != null && parsed.isFinite) ? parsed : null;
}
