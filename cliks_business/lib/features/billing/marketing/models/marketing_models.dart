class MarketingCampaignModel {
  final String id;
  final int? userId;
  final String campaignName;
  final String campaignType;
  final String campaignStatus;
  final String? messageTitle;
  final String? messageContent;
  final String targetAudience;
  final int totalRecipients;
  final int sentCount;
  final int deliveredCount;
  final int openedCount;
  final int clickedCount;
  final int conversionCount;
  final double roiPercentage;
  final double leadConversionRate;
  final double campaignCost;
  final double campaignBudget;
  final double attributedRevenue;
  final String? scheduledDate;
  final String? scheduledTime;
  final String? scheduledAt;
  final String? createdAt;
  final String? updatedAt;
  final String? executedAt;
  final String? executionError;
  final bool recurringCampaign;
  final String? recurrenceFrequency;
  final Map<String, dynamic> raw;

  const MarketingCampaignModel({
    required this.id,
    this.userId,
    required this.campaignName,
    this.campaignType = 'Email',
    this.campaignStatus = 'Draft',
    this.messageTitle,
    this.messageContent,
    this.targetAudience = 'All Customers',
    this.totalRecipients = 0,
    this.sentCount = 0,
    this.deliveredCount = 0,
    this.openedCount = 0,
    this.clickedCount = 0,
    this.conversionCount = 0,
    this.roiPercentage = 0.0,
    this.leadConversionRate = 0.0,
    this.campaignCost = 0.0,
    this.campaignBudget = 0.0,
    this.attributedRevenue = 0.0,
    this.scheduledDate,
    this.scheduledTime,
    this.scheduledAt,
    this.createdAt,
    this.updatedAt,
    this.executedAt,
    this.executionError,
    this.recurringCampaign = false,
    this.recurrenceFrequency,
    this.raw = const {},
  });

  // Backwards-compatible aliases
  String get name => campaignName;
  String get channel => campaignType;
  String get status => campaignStatus;
  String get subject => messageTitle ?? '';
  String get body => messageContent ?? '';
  double get budget => campaignBudget > 0 ? campaignBudget : campaignCost;
  double get revenue => attributedRevenue;
  int get conversions => conversionCount;
  bool get recurring => recurringCampaign;

  factory MarketingCampaignModel.fromJson(Map<String, dynamic> json) {
    final schedDate = _nullableStr(json['scheduled_date'] ?? json['scheduledDate']);
    final schedTime = _nullableStr(json['scheduled_time'] ?? json['scheduledTime']);
    final schedAt = _nullableStr(json['scheduled_at'] ?? json['scheduledAt']) ??
        (schedDate != null && schedTime != null
            ? '${schedDate}T$schedTime'
            : schedDate);

    final rawRecurring =
        json['recurring_campaign'] ?? json['recurring'] ?? json['is_recurring'];
    final isRecurring = rawRecurring == true ||
        rawRecurring == 1 ||
        rawRecurring?.toString().toLowerCase() == 'true' ||
        rawRecurring?.toString() == '1';

    return MarketingCampaignModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      userId: _toInt(json['user_id'] ?? json['userId']),
      campaignName: (json['campaign_name'] ??
              json['campaignName'] ??
              json['name'] ??
              json['title'] ??
              '')
          .toString(),
      campaignType: (json['campaign_type'] ??
              json['campaignType'] ??
              json['channel'] ??
              'Email')
          .toString(),
      campaignStatus: (json['campaign_status'] ??
              json['campaignStatus'] ??
              json['status'] ??
              'Draft')
          .toString(),
      messageTitle: _nullableStr(
        json['message_title'] ?? json['messageTitle'] ?? json['subject'],
      ),
      messageContent: _nullableStr(
        json['message_content'] ??
            json['messageContent'] ??
            json['body'] ??
            json['message'],
      ),
      targetAudience: (json['target_audience'] ??
              json['targetAudience'] ??
              'All Customers')
          .toString(),
      totalRecipients:
          _toInt(json['total_recipients'] ?? json['totalRecipients']) ?? 0,
      sentCount: _toInt(json['sent_count'] ?? json['sentCount']) ?? 0,
      deliveredCount:
          _toInt(json['delivered_count'] ?? json['deliveredCount']) ?? 0,
      openedCount: _toInt(json['opened_count'] ?? json['openedCount']) ?? 0,
      clickedCount: _toInt(json['clicked_count'] ?? json['clickedCount']) ?? 0,
      conversionCount: _toInt(
            json['conversion_count'] ??
                json['conversionCount'] ??
                json['conversions'],
          ) ??
          0,
      roiPercentage: _toDouble(
            json['roi_percentage'] ??
                json['roiPercentage'] ??
                json['roi_percent'],
          ) ??
          0.0,
      leadConversionRate: _toDouble(
            json['lead_conversion_rate'] ?? json['leadConversionRate'],
          ) ??
          0.0,
      campaignCost: _toDouble(
            json['campaign_cost'] ??
                json['campaignCost'] ??
                json['cost'] ??
                json['total_spent'],
          ) ??
          0.0,
      campaignBudget: _toDouble(
            json['campaign_budget'] ?? json['campaignBudget'] ?? json['budget'],
          ) ??
          0.0,
      attributedRevenue: _toDouble(
            json['attributed_revenue'] ??
                json['attributedRevenue'] ??
                json['revenue'] ??
                json['revenue_generated'],
          ) ??
          0.0,
      scheduledDate: schedDate,
      scheduledTime: schedTime,
      scheduledAt: schedAt,
      createdAt: _nullableStr(json['created_at'] ?? json['createdAt']),
      updatedAt: _nullableStr(json['updated_at'] ?? json['updatedAt']),
      executedAt: _nullableStr(json['executed_at'] ?? json['executedAt']),
      executionError:
          _nullableStr(json['execution_error'] ?? json['executionError']),
      recurringCampaign: isRecurring,
      recurrenceFrequency: _nullableStr(
        json['recurrence_frequency'] ?? json['recurrenceFrequency'],
      ),
      raw: Map<String, dynamic>.from(json),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (userId != null) 'user_id': userId,
      'campaign_name': campaignName,
      'campaign_type': campaignType,
      'campaign_status': campaignStatus,
      'target_audience': targetAudience,
      'total_recipients': totalRecipients,
      'message_title': messageTitle,
      'message_content': messageContent,
      if (scheduledDate != null) 'scheduled_date': scheduledDate,
      if (scheduledTime != null) 'scheduled_time': scheduledTime,
      if (scheduledAt != null) 'scheduled_at': scheduledAt,
      'sent_count': sentCount,
      'delivered_count': deliveredCount,
      'opened_count': openedCount,
      'clicked_count': clickedCount,
      'conversion_count': conversionCount,
      'roi_percentage': roiPercentage,
      'lead_conversion_rate': leadConversionRate,
      'campaign_cost': campaignCost,
      'campaign_budget': campaignBudget,
      'attributed_revenue': attributedRevenue,
      'recurring_campaign': recurringCampaign ? 1 : 0,
      if (recurrenceFrequency != null)
        'recurrence_frequency': recurrenceFrequency,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (executedAt != null) 'executed_at': executedAt,
      if (executionError != null) 'execution_error': executionError,
    };
  }

  bool get isEligibleForLaunch {
    final s = campaignStatus.trim().toLowerCase();
    return s == 'draft' || s == 'scheduled' || s == 'failed';
  }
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
  final String? subject;
  final String? messageBody;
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
    this.subject,
    this.messageBody,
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
      name: (json['event_name'] ?? json['name'] ?? json['title'] ?? '').toString(),
      triggerEvent:
          (json['trigger_event'] ?? json['triggerEvent'] ?? '').toString(),
      templateId: _nullableStr(json['template_id'] ?? json['templateId']),
      templateName:
          _nullableStr(json['template_name'] ?? json['templateName']),
      channel: (json['channel'] ?? 'email').toString().toLowerCase(),
      timing: _nullableStr(
        json['timing_delay'] ?? json['timing'] ?? json['delay'],
      ),
      subject: _nullableStr(json['subject']),
      messageBody: _nullableStr(json['message_body'] ?? json['messageBody']),
      isActive: active,
      sentCount: _toInt(json['sent_count'] ?? json['sent']),
      conversionCount: _toInt(json['conversion_count'] ?? json['conversions']),
      lastTriggeredAt: _nullableStr(
        json['last_run_at'] ??
            json['last_triggered_at'] ??
            json['lastTriggeredAt'],
      ),
    );
  }
}

class MarketingRoiCategoryModel {
  final String openRate;
  final double revenue;
  final String revenueFormatted;
  final double cost;
  final String costFormatted;
  final String roi;
  final int sentCount;
  final int? conversions;
  final String? formula;

  const MarketingRoiCategoryModel({
    this.openRate = '0%',
    this.revenue = 0,
    this.revenueFormatted = '₹0',
    this.cost = 0,
    this.costFormatted = '₹0',
    this.roi = '0%',
    this.sentCount = 0,
    this.conversions,
    this.formula,
  });

  factory MarketingRoiCategoryModel.fromJson(Map<String, dynamic> json) {
    final rev = _toDouble(json['revenue']) ?? 0.0;
    final cst = _toDouble(json['cost']) ?? 0.0;
    return MarketingRoiCategoryModel(
      openRate: (json['openRate'] ?? json['open_rate'] ?? '0%').toString(),
      revenue: rev,
      revenueFormatted:
          (json['revenueFormatted'] ?? json['revenue_formatted'] ?? '₹${rev.toStringAsFixed(0)}')
              .toString(),
      cost: cst,
      costFormatted:
          (json['costFormatted'] ?? json['cost_formatted'] ?? '₹${cst.toStringAsFixed(0)}')
              .toString(),
      roi: (json['roi'] ?? '0%').toString(),
      sentCount: _toInt(json['sentCount'] ?? json['sent_count']) ?? 0,
      conversions: _toInt(json['conversions']),
      formula: _nullableStr(json['formula']),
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
  final MarketingRoiCategoryModel? bulkMarketing;
  final MarketingRoiCategoryModel? transactional;
  final MarketingRoiCategoryModel? autoFlows;
  final List<Map<String, dynamic>> campaignBreakdown;
  final bool hasData;

  const MarketingRoiAnalyticsModel({
    this.totalSpent = 0,
    this.revenueGenerated = 0,
    this.roiPercent,
    this.totalDelivered,
    this.totalConversions,
    this.conversionRate,
    this.bulkMarketing,
    this.transactional,
    this.autoFlows,
    this.campaignBreakdown = const [],
    this.hasData = false,
  });

  bool get hasCategoryBreakdown =>
      bulkMarketing != null || transactional != null || autoFlows != null;

  factory MarketingRoiAnalyticsModel.fromJson(Map<String, dynamic> json) {
    final bulkJson = json['bulkMarketing'] ?? json['bulk_marketing'];
    final transJson = json['transactional'];
    final autoJson = json['autoFlows'] ?? json['auto_flows'];

    final bulk = bulkJson is Map
        ? MarketingRoiCategoryModel.fromJson(Map<String, dynamic>.from(bulkJson))
        : null;
    final trans = transJson is Map
        ? MarketingRoiCategoryModel.fromJson(Map<String, dynamic>.from(transJson))
        : null;
    final auto = autoJson is Map
        ? MarketingRoiCategoryModel.fromJson(Map<String, dynamic>.from(autoJson))
        : null;

    final categoryCostSum =
        (bulk?.cost ?? 0) + (trans?.cost ?? 0) + (auto?.cost ?? 0);
    final categoryRevSum =
        (bulk?.revenue ?? 0) + (trans?.revenue ?? 0) + (auto?.revenue ?? 0);
    final categorySentSum =
        (bulk?.sentCount ?? 0) + (trans?.sentCount ?? 0) + (auto?.sentCount ?? 0);
    final categoryConvSum =
        (bulk?.conversions ?? 0) + (auto?.conversions ?? 0);

    final spent =
        _toDouble(json['total_spent'] ?? json['totalSpent'] ?? json['cost']) ??
            categoryCostSum;
    final revenue = _toDouble(
          json['revenue_generated'] ??
              json['revenueGenerated'] ??
              json['revenue'],
        ) ??
        categoryRevSum;
    final backendRoi = _toDouble(json['roi_percent'] ?? json['roiPercent']);
    final delivered = _toInt(json['total_delivered'] ?? json['delivered']) ??
        ((bulk != null || trans != null || auto != null)
            ? categorySentSum
            : null);
    final conversions =
        _toInt(json['total_conversions'] ?? json['conversions']) ??
            ((bulk?.conversions != null || auto?.conversions != null)
                ? categoryConvSum
                : null);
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
      bulkMarketing: bulk,
      transactional: trans,
      autoFlows: auto,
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
