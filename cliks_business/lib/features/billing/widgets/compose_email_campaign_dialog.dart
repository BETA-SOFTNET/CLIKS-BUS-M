import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ComposeEmailCampaignDialog extends StatefulWidget {
  final List<Map<String, dynamic>> templates;
  final Map<String, dynamic>? initialCampaign;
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
  late final TextEditingController _budgetController;
  late final TextEditingController _subjectController;
  late final TextEditingController _bodyController;

  String _status = 'Draft';
  String _audienceGroup = 'All Registered Customers';
  bool _isRecurring = false;
  String? _selectedTemplateId;

  static const Map<String, List<String>> _audienceEmailsMap = {
    'All Registered Customers': [
      'kdhjfsb123@bnxmail.com',
      'ramaniteam123@bnxmail.com',
      'vincent1182003@bnxmail.com',
      'aruntest@bnxmail.com',
      'sanjay123@bnxmail.com',
      'chandran123@bnxmail.com',
      'santhoshhhhhhh@bnxmail.com',
      'ravikumarlaptop@bnxmail.com',
      'priya.retail@bnxmail.com',
      'karthik.biz@bnxmail.com',
      'meena.traders@bnxmail.com',
      'deepak.store@bnxmail.com',
    ],
    'VIP Customers': [
      'ramaniteam123@bnxmail.com',
      'chandran123@bnxmail.com',
      'ravikumarlaptop@bnxmail.com',
      'karthik.biz@bnxmail.com',
      'meena.traders@bnxmail.com',
    ],
    'Active Retail Buyers': [
      'kdhjfsb123@bnxmail.com',
      'vincent1182003@bnxmail.com',
      'aruntest@bnxmail.com',
      'sanjay123@bnxmail.com',
      'priya.retail@bnxmail.com',
      'deepak.store@bnxmail.com',
      'santhoshhhhhhh@bnxmail.com',
      'ramaniteam123@bnxmail.com',
    ],
    'Inactive Lapsed Buyers': [
      'aruntest@bnxmail.com',
      'santhoshhhhhhh@bnxmail.com',
      'deepak.store@bnxmail.com',
      'sanjay123@bnxmail.com',
    ],
    'Wholesale Partners': [
      'ramaniteam123@bnxmail.com',
      'karthik.biz@bnxmail.com',
      'meena.traders@bnxmail.com',
    ],
  };

  @override
  void initState() {
    super.initState();
    final c = widget.initialCampaign;
    _nameController = TextEditingController(
      text: c?['name']?.toString() ?? widget.initialCampaignName ?? '',
    );
    _budgetController = TextEditingController(
      text: c != null && c['budget'] != null ? c['budget'].toString() : '',
    );
    _subjectController = TextEditingController(
      text: c?['subject']?.toString() ?? widget.initialSubject ?? '',
    );
    _bodyController = TextEditingController(
      text: c?['body']?.toString() ?? widget.initialBody ?? '',
    );

    if (c != null) {
      final s = c['status']?.toString() ?? 'Draft';
      if (['Draft', 'Active', 'Scheduled', 'Sent'].contains(s)) {
        _status = s == 'Sent' ? 'Active' : s;
      }
      final aud = c['audienceGroup']?.toString();
      if (aud != null && _audienceEmailsMap.containsKey(aud)) {
        _audienceGroup = aud;
      }
      _isRecurring = c['recurring'] == true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _budgetController.dispose();
    _subjectController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  List<String> get _currentRecipients =>
      _audienceEmailsMap[_audienceGroup] ?? const [];

  String get _submitLabel {
    final isEdit = widget.initialCampaign != null;
    if (_status == 'Draft') {
      return isEdit ? 'Update Campaign Draft' : 'Save Campaign as Draft';
    }
    if (_status == 'Scheduled') {
      return isEdit ? 'Update Scheduled Campaign' : 'Schedule Email Campaign';
    }
    return isEdit ? 'Update & Launch Campaign' : 'Launch Email Campaign';
  }

  Color get _submitColor {
    if (_status == 'Draft') return const Color(0xFF334155);
    return const Color(0xFF166534);
  }

  void _applyTemplate(String? templateId) {
    setState(() => _selectedTemplateId = templateId);
    if (templateId == null || templateId.isEmpty) return;
    final match = widget.templates.firstWhere(
      (t) => t['id'].toString() == templateId,
      orElse: () => {},
    );
    if (match.isNotEmpty) {
      setState(() {
        _subjectController.text =
            (match['subject'] ?? match['title'] ?? '').toString();
        _bodyController.text = (match['body'] ?? '').toString();
      });
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final recipients = _currentRecipients;
    final parsedBudget = double.tryParse(_budgetController.text.trim());
    final budget = parsedBudget != null && parsedBudget > 0
        ? parsedBudget
        : (recipients.length * 0.5);

    final isSent = _status == 'Active';
    final existing = widget.initialCampaign;
    final result = <String, dynamic>{
      'id': existing?['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
      'name': _nameController.text.trim(),
      'status': isSent ? 'Sent' : _status,
      'budget': budget,
      'recurring': _isRecurring,
      'audienceGroup': _audienceGroup,
      'recipients': recipients.length,
      'recipientEmails': recipients,
      'subject': _subjectController.text.trim(),
      'body': _bodyController.text.trim(),
      'revenue': existing?['revenue'] ??
          (isSent ? (budget * 2.85).roundToDouble() : 0.0),
      'conversions': existing?['conversions'] ??
          (isSent ? (recipients.length * 0.17).ceil() : 0),
      'createdAt': existing?['createdAt'] ?? 'Just now',
    };
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isMobile = screenWidth < 640;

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
            _buildHeader(context),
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
                              maxLength: 50,
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Campaign name is required'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            _buildStatusDropdown(),
                            const SizedBox(height: 14),
                            _buildBudgetField(),
                            const SizedBox(height: 14),
                            _buildRecurringToggle(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── 2. TARGET AUDIENCE ──
                      _buildSectionCard(
                        icon: LucideIcons.users,
                        iconColor: const Color(0xFF4F46E5),
                        title: '2. TARGET AUDIENCE',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!isMobile)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: _buildAudienceDropdown(),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 2,
                                    child: _buildExpectedRecipientsBox(),
                                  ),
                                ],
                              )
                            else ...[
                              _buildAudienceDropdown(),
                              const SizedBox(height: 12),
                              _buildExpectedRecipientsBox(),
                            ],
                            const SizedBox(height: 14),
                            _buildRecipientEmailsPreview(),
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
                              maxLength: 100,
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
            _buildFooter(isMobile),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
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
              widget.initialCampaign != null
                  ? 'Edit Email Campaign'
                  : 'Compose Email Campaign',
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

  Widget _buildStatusDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Status',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _status,
          isExpanded: true,
          onChanged: (val) => setState(() => _status = val ?? 'Draft'),
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 16,
            color: Color(0xFF64748B),
          ),
          decoration: _dropdownDecoration(),
          items: const [
            DropdownMenuItem(
              value: 'Draft',
              child: Text(
                'Draft (Save as Draft)',
                style: TextStyle(fontSize: 13),
              ),
            ),
            DropdownMenuItem(
              value: 'Active',
              child: Text(
                'Active (Send Now)',
                style: TextStyle(fontSize: 13),
              ),
            ),
            DropdownMenuItem(
              value: 'Scheduled',
              child: Text(
                'Scheduled (Queue Dispatch)',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBudgetField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: const [
            Text(
              'Campaign Budget / Cost (₹)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF334155),
              ),
            ),
            Text(
              '(Optional - Defaults to ₹0.50/recipient)',
              style: TextStyle(
                fontSize: 11,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _budgetController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
          ],
          style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
          decoration: InputDecoration(
            hintText:
                'e.g. 500 (Used for exact ROI calculation: ((Revenue - Cost) / Cost) * 100)',
            hintStyle: const TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 12,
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
          ),
        ),
      ],
    );
  }

  Widget _buildRecurringToggle() {
    return InkWell(
      onTap: () => setState(() => _isRecurring = !_isRecurring),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: _isRecurring ? const Color(0xFFF0FDF4) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: _isRecurring
                ? const Color(0xFF86EFAC)
                : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          children: [
            Checkbox(
              value: _isRecurring,
              onChanged: (val) => setState(() => _isRecurring = val ?? false),
              activeColor: const Color(0xFF166534),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Row(
                    children: [
                      Icon(
                        LucideIcons.repeat,
                        size: 13,
                        color: Color(0xFF2563EB),
                      ),
                      SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Repeat Campaign (Recurring Mail)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Automatically re-dispatch this campaign on an ongoing schedule',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAudienceDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Audience Group',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _audienceGroup,
          isExpanded: true,
          onChanged: (val) {
            if (val != null) setState(() => _audienceGroup = val);
          },
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 16,
            color: Color(0xFF64748B),
          ),
          decoration: _dropdownDecoration(),
          items: _audienceEmailsMap.entries.map((entry) {
            return DropdownMenuItem<String>(
              value: entry.key,
              child: Text(
                '${entry.key} (${entry.value.length})',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildExpectedRecipientsBox() {
    final count = _currentRecipients.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Expected Recipients',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Color(0xFF166534),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecipientEmailsPreview() {
    final emails = _currentRecipients;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(
                child: Text(
                  'SELECTED RECIPIENT EMAILS',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569),
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${emails.length} Recipients',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF15803D),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 118),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 8,
                runSpacing: 7,
                children: emails.map((email) {
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFF16A34A),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          email,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF1E293B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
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
            value: t['id'].toString(),
            child: Text(
              t['title'].toString(),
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

  Widget _buildFooter(bool isMobile) {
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
              icon: Icon(
                _status == 'Draft' ? LucideIcons.fileText : LucideIcons.send,
                size: 16,
              ),
              label: Text(
                _submitLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _submitColor,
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
