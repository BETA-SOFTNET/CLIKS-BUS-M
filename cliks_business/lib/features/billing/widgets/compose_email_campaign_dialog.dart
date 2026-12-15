import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../marketing/models/marketing_models.dart';

class ComposeEmailCampaignDialog extends StatefulWidget {
  final List<MarketingTemplateModel> templates;
  final MarketingCampaignModel? initialCampaign;
  final String? initialSubject;
  final String? initialBody;
  final String? initialCampaignName;

  const ComposeEmailCampaignDialog({
    super.key,
    this.templates = const [],
    this.initialCampaign,
    this.initialSubject,
    this.initialBody,
    this.initialCampaignName,
  });

  @override
  State<ComposeEmailCampaignDialog> createState() =>
      _ComposeEmailCampaignDialogState();
}

class _ComposeEmailCampaignDialogState
    extends State<ComposeEmailCampaignDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _subjectController;
  late final TextEditingController _bodyController;

  String _channel = 'email';
  String _targetAudience = 'all_customers';
  DateTime? _scheduledAt;
  String? _selectedTemplateId;

  static const Map<String, String> _audienceOptions = {
    'all_customers': 'All Customers',
    'vip_customers': 'VIP Customers',
    'active_retail': 'Active Retail Buyers',
    'inactive_lapsed': 'Inactive Lapsed Buyers',
    'wholesale_partners': 'Wholesale Partners',
  };

  @override
  void initState() {
    super.initState();
    final c = widget.initialCampaign;
    _nameController = TextEditingController(
      text: c?.name ?? widget.initialCampaignName ?? '',
    );
    _subjectController = TextEditingController(
      text: c?.subject ?? widget.initialSubject ?? '',
    );
    _bodyController = TextEditingController(
      text: c?.body ?? widget.initialBody ?? '',
    );

    if (c != null) {
      if (['email', 'sms', 'whatsapp'].contains(c.channel)) {
        _channel = c.channel;
      }
      if (_audienceOptions.containsKey(c.targetAudience)) {
        _targetAudience = c.targetAudience;
      }
      if (c.scheduledAt != null && c.scheduledAt!.isNotEmpty) {
        _scheduledAt = DateTime.tryParse(c.scheduledAt!)?.toLocal();
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _subjectController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _applyTemplate(String? templateId) {
    setState(() => _selectedTemplateId = templateId);
    if (templateId == null || templateId.isEmpty) return;
    final match = widget.templates.where((t) => t.id == templateId).firstOrNull;
    if (match != null) {
      setState(() {
        _subjectController.text = match.subject;
        _bodyController.text = match.body;
      });
    }
  }

  Future<void> _pickScheduleDateTime() async {
    final now = DateTime.now();
    final initial = _scheduledAt ?? now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    setState(() {
      _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final payload = <String, dynamic>{
      'name': _nameController.text.trim(),
      'channel': _channel,
      'subject': _subjectController.text.trim(),
      'body': _bodyController.text.trim(),
      'target_audience': _targetAudience,
      if (_scheduledAt != null)
        'scheduled_at': _scheduledAt!.toUtc().toIso8601String(),
    };
    Navigator.pop(context, payload);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isMobile = screenWidth < 640;
    final isEdit = widget.initialCampaign != null;

    return Dialog(
      backgroundColor: Colors.white,
      alignment: isMobile ? Alignment.bottomCenter : Alignment.center,
      shape: RoundedRectangleBorder(
        borderRadius: isMobile
            ? const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              )
            : BorderRadius.circular(18),
      ),
      insetPadding: isMobile
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isMobile ? double.infinity : 640,
          maxHeight: screenHeight * (isMobile ? 0.88 : 0.90),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isMobile)
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 10, bottom: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            _buildHeader(context, isEdit),
            const Divider(height: 1, thickness: 1, color: Color(0xFFE2E8F0)),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(isMobile ? 16 : 22),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── 1. CAMPAIGN BASICS ──
                      _buildSectionCard(
                        icon: LucideIcons.pin,
                        iconColor: const Color(0xFFDC2626),
                        title: '1. CAMPAIGN BASICS',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabeledTextField(
                              label: 'Campaign Name *',
                              controller: _nameController,
                              hint: 'e.g. Summer Clearance Blast',
                              maxLength: 80,
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Campaign name is required'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            if (!isMobile)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: _buildChannelDropdown()),
                                  const SizedBox(width: 14),
                                  Expanded(child: _buildAudienceDropdown()),
                                ],
                              )
                            else ...[
                              _buildChannelDropdown(),
                              const SizedBox(height: 12),
                              _buildAudienceDropdown(),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── 2. DISPATCH SCHEDULE ──
                      _buildSectionCard(
                        icon: LucideIcons.calendarClock,
                        iconColor: const Color(0xFF4F46E5),
                        title: '2. SCHEDULE (OPTIONAL)',
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickScheduleDateTime,
                                icon: const Icon(LucideIcons.calendar, size: 15),
                                label: Text(
                                  _scheduledAt == null
                                      ? 'Pick Schedule Date & Time (UTC ISO-8601)'
                                      : 'Scheduled: ${_scheduledAt!.toLocal().toString().substring(0, 16)}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF334155),
                                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                            if (_scheduledAt != null) ...[
                              const SizedBox(width: 8),
                              IconButton(
                                onPressed: () =>
                                    setState(() => _scheduledAt = null),
                                tooltip: 'Clear schedule',
                                icon: const Icon(
                                  LucideIcons.x,
                                  size: 16,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── 3. EMAIL CONTENT ──
                      _buildSectionCard(
                        icon: LucideIcons.mail,
                        iconColor: const Color(0xFFDB2777),
                        title: '3. EMAIL CONTENT',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget.templates.isNotEmpty) ...[
                              _buildTemplatePicker(isMobile),
                              const SizedBox(height: 14),
                            ],
                            _buildLabeledTextField(
                              label: 'Email Subject Line *',
                              controller: _subjectController,
                              hint: 'e.g. Exclusive Offer for You!',
                              maxLength: 120,
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Email subject is required'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            _buildLabeledTextField(
                              label: 'Message Body *',
                              controller: _bodyController,
                              hint:
                                  'Write your email body here. Use {name} for personalization.',
                              maxLength: 2000,
                              maxLines: 5,
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Message body is required'
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Color(0xFFE2E8F0)),
            _buildFooter(isMobile, isEdit),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isEdit) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          const Icon(
            LucideIcons.sparkles,
            color: Color(0xFF166534),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isEdit ? 'Edit Email Campaign' : 'Compose Email Campaign',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF14532D),
                letterSpacing: -0.3,
              ),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(LucideIcons.x, size: 18, color: Color(0xFF475569)),
            tooltip: 'Close',
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFF1F5F9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.all(6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFCFDFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor, size: 15),
              const SizedBox(width: 7),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF166534),
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _buildLabeledTextField({
    required String label,
    required TextEditingController controller,
    required String hint,
    required int maxLength,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF334155),
                    ),
                  ),
                ),
                Text(
                  '${value.text.length}/$maxLength chars',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: controller,
              maxLines: maxLines,
              maxLength: maxLength,
              validator: validator,
              style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
              decoration: InputDecoration(
                counterText: '',
                hintText: hint,
                hintStyle: const TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 12.5,
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: Color(0xFF166534),
                    width: 1.5,
                  ),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFDC2626)),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildChannelDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Channel',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _channel,
          isExpanded: true,
          onChanged: (val) => setState(() => _channel = val ?? 'email'),
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 16,
            color: Color(0xFF64748B),
          ),
          decoration: _dropdownDecoration(),
          items: const [
            DropdownMenuItem(
              value: 'email',
              child: Text('Email', style: TextStyle(fontSize: 13)),
            ),
            DropdownMenuItem(
              value: 'sms',
              child: Text('SMS', style: TextStyle(fontSize: 13)),
            ),
            DropdownMenuItem(
              value: 'whatsapp',
              child: Text('WhatsApp', style: TextStyle(fontSize: 13)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAudienceDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Target Audience',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _targetAudience,
          isExpanded: true,
          onChanged: (val) {
            if (val != null) setState(() => _targetAudience = val);
          },
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 16,
            color: Color(0xFF64748B),
          ),
          decoration: _dropdownDecoration(),
          items: _audienceOptions.entries.map((entry) {
            return DropdownMenuItem<String>(
              value: entry.key,
              child: Text(
                entry.value,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTemplatePicker(bool isMobile) {
    final dropdown = DropdownButtonFormField<String>(
      initialValue: _selectedTemplateId,
      isExpanded: true,
      hint: const Text('Select Template...', style: TextStyle(fontSize: 12.5)),
      onChanged: _applyTemplate,
      icon: const Icon(
        LucideIcons.chevronDown,
        size: 16,
        color: Color(0xFF64748B),
      ),
      decoration: _dropdownDecoration(),
      items: [
        const DropdownMenuItem<String>(
          value: '',
          child: Text('Select Template...', style: TextStyle(fontSize: 12.5)),
        ),
        ...widget.templates.map((t) {
          return DropdownMenuItem<String>(
            value: t.id,
            child: Text(
              t.name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5),
            ),
          );
        }),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Fill from template:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 6),
          dropdown,
        ],
      );
    }

    return Row(
      children: [
        const Text(
          'Fill from template:',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: dropdown),
      ],
    );
  }

  Widget _buildFooter(bool isMobile, bool isEdit) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 22,
        vertical: 14,
      ),
      child: Row(
        children: [
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(LucideIcons.x, size: 15),
            label: const Text(
              'Discard & Exit',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF334155),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _submit,
              icon: const Icon(LucideIcons.fileText, size: 16),
              label: Text(
                isEdit ? 'Update Campaign' : 'Save Campaign as Draft',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _dropdownDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF166534), width: 1.5),
      ),
    );
  }
}
