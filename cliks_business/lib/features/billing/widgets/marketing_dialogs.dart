import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TriggerAutomationDialog extends StatefulWidget {
  final Map<String, dynamic>? initialTrigger;

  const TriggerAutomationDialog({super.key, this.initialTrigger});

  @override
  State<TriggerAutomationDialog> createState() =>
      _TriggerAutomationDialogState();
}

class _TriggerAutomationDialogState extends State<TriggerAutomationDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _subjectController;
  late final TextEditingController _bodyController;

  String _lifecycleEvent = 'customer_birthday';
  String _channel = 'Email';
  String _timing = 'Instant (09:00 AM)';
  String _status = 'Active (Auto-Running)';

  static const Map<String, String> _lifecycleOptions = {
    'customer_birthday': '🎂 Customer Birthday',
    'customer_anniversary': '💍 Customer Anniversary',
    'invoice_due': '🧾 Invoice Due / Payment Reminder',
    'cart_abandoned': '🛒 Abandoned Cart',
    'customer_signup': '👋 New Customer Welcome',
    'loyalty_milestone': '⭐ Loyalty Milestone',
  };

  static const List<String> _channelOptions = [
    'Email',
    'Email + SMS',
    'WhatsApp',
  ];

  static const List<String> _timingOptions = [
    'Instant (09:00 AM)',
    'Instant (10:00 AM)',
    '2 Days after due date',
    '4 Hours after abandonment',
    '24 Hours before event',
    'Weekly Digest',
  ];

  static const List<String> _statusOptions = [
    'Active (Auto-Running)',
    'Paused',
  ];

  @override
  void initState() {
    super.initState();
    final t = widget.initialTrigger;
    _nameController = TextEditingController(
      text: t?['title']?.toString() ?? '',
    );
    _subjectController = TextEditingController(
      text: t?['subject']?.toString() ?? '',
    );
    _bodyController = TextEditingController(
      text: t?['body']?.toString() ?? '',
    );

    if (t != null) {
      final ev = t['triggerKey']?.toString();
      if (ev != null && _lifecycleOptions.containsKey(ev)) {
        _lifecycleEvent = ev;
      }
      final ch = t['channel']?.toString();
      if (ch != null && _channelOptions.contains(ch)) {
        _channel = ch;
      }
      final tm = t['timing']?.toString();
      if (tm != null && _timingOptions.contains(tm)) {
        _timing = tm;
      }
      _status = (t['active'] == false) ? 'Paused' : 'Active (Auto-Running)';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _subjectController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _insertTag(String tag) {
    final text = _bodyController.text;
    final selection = _bodyController.selection;
    final start = selection.isValid && selection.start >= 0
        ? selection.start
        : text.length;
    final end =
        selection.isValid && selection.end >= 0 ? selection.end : text.length;
    final updated = text.replaceRange(start, end, tag);
    _bodyController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + tag.length),
    );
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final existing = widget.initialTrigger;
    final result = <String, dynamic>{
      'id': existing?['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
      'title': _nameController.text.trim(),
      'triggerKey': _lifecycleEvent,
      'channel': _channel,
      'timing': _timing,
      'active': _status == 'Active (Auto-Running)',
      'subject': _subjectController.text.trim(),
      'body': _bodyController.text.trim(),
      'sent': existing?['sent'] ?? 0,
      'conv': existing?['conv'] ?? 0,
    };
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isMobile = screenWidth < 620;
    final isEdit = widget.initialTrigger != null;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 24,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: screenHeight * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.zap,
                    color: Color(0xFF166534),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isEdit
                          ? 'Edit Trigger Automation'
                          : 'Configure New Trigger Automation',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF14532D),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      LucideIcons.x,
                      size: 18,
                      color: Color(0xFF475569),
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFF1F5F9),
                      padding: const EdgeInsets.all(6),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(isMobile ? 16 : 22),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Automation Event Name *',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _nameController,
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Automation name is required'
                            : null,
                        style: const TextStyle(fontSize: 13),
                        decoration: _inputDecoration(
                          'e.g. Birthday Special Discount or Payment Follow-up',
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (!isMobile)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _buildLifecycleDropdown()),
                            const SizedBox(width: 12),
                            Expanded(child: _buildChannelDropdown()),
                          ],
                        )
                      else ...[
                        _buildLifecycleDropdown(),
                        const SizedBox(height: 12),
                        _buildChannelDropdown(),
                      ],
                      const SizedBox(height: 14),
                      if (!isMobile)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _buildTimingDropdown()),
                            const SizedBox(width: 12),
                            Expanded(child: _buildStatusDropdown()),
                          ],
                        )
                      else ...[
                        _buildTimingDropdown(),
                        const SizedBox(height: 12),
                        _buildStatusDropdown(),
                      ],
                      const SizedBox(height: 14),
                      const Text(
                        'Subject Line (for Email)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _subjectController,
                        style: const TextStyle(fontSize: 13),
                        decoration: _inputDecoration(
                          'e.g. A Special Gift on Your Birthday!',
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        runSpacing: 6,
                        spacing: 8,
                        children: [
                          const Text(
                            'Message Template Body *',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF334155),
                            ),
                          ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'Insert tag:',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              for (final tag in ['{name}', '{coupon}', '{company}'])
                                InkWell(
                                  onTap: () => _insertTag(tag),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFECFDF5),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: const Color(0xFFBBF7D0),
                                      ),
                                    ),
                                    child: Text(
                                      '+$tag',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _bodyController,
                        maxLines: 4,
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Message template body is required'
                            : null,
                        style: const TextStyle(fontSize: 13),
                        decoration: _inputDecoration(
                          'Write your automated message content here...',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 16 : 22,
                vertical: 14,
              ),
              child: Row(
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF334155),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF166534),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        isEdit
                            ? 'Update Trigger Automation'
                            : 'Save & Activate Trigger',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

  Widget _buildLifecycleDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Trigger Lifecycle Event',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _lifecycleEvent,
          isExpanded: true,
          onChanged: (val) =>
              setState(() => _lifecycleEvent = val ?? 'customer_birthday'),
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 16,
            color: Color(0xFF64748B),
          ),
          decoration: _inputDecoration(''),
          items: _lifecycleOptions.entries.map((e) {
            return DropdownMenuItem<String>(
              value: e.key,
              child: Text(
                e.value,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildChannelDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Dispatch Channel',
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
          onChanged: (val) => setState(() => _channel = val ?? 'Email'),
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 16,
            color: Color(0xFF64748B),
          ),
          decoration: _inputDecoration(''),
          items: _channelOptions.map((c) {
            return DropdownMenuItem<String>(
              value: c,
              child: Text(c, style: const TextStyle(fontSize: 12.5)),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTimingDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Timing & Trigger Delay',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _timing,
          isExpanded: true,
          onChanged: (val) =>
              setState(() => _timing = val ?? 'Instant (09:00 AM)'),
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 16,
            color: Color(0xFF64748B),
          ),
          decoration: _inputDecoration(''),
          items: _timingOptions.map((t) {
            return DropdownMenuItem<String>(
              value: t,
              child: Text(
                t,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5),
              ),
            );
          }).toList(),
        ),
      ],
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
          onChanged: (val) =>
              setState(() => _status = val ?? 'Active (Auto-Running)'),
          icon: const Icon(
            LucideIcons.chevronDown,
            size: 16,
            color: Color(0xFF64748B),
          ),
          decoration: _inputDecoration(''),
          items: _statusOptions.map((s) {
            return DropdownMenuItem<String>(
              value: s,
              child: Text(
                s,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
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
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFDC2626)),
      ),
    );
  }
}

class CustomTemplateDialog extends StatefulWidget {
  final Map<String, dynamic>? initialTemplate;

  const CustomTemplateDialog({super.key, this.initialTemplate});

  @override
  State<CustomTemplateDialog> createState() => _CustomTemplateDialogState();
}

class _CustomTemplateDialogState extends State<CustomTemplateDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _subjectController;
  late final TextEditingController _bodyController;
  String _category = 'Promotional';
  String _channel = 'Email';

  static const List<String> _categories = [
    'Festival Offer',
    'Automation',
    'Promotional',
    'Birthday',
    'Engagement',
    'Custom',
  ];

  @override
  void initState() {
    super.initState();
    final t = widget.initialTemplate;
    _titleController = TextEditingController(
      text: t?['title']?.toString() ?? '',
    );
    _subjectController = TextEditingController(
      text: t?['subject']?.toString() ?? '',
    );
    _bodyController = TextEditingController(
      text: t?['body']?.toString() ?? '',
    );
    if (t != null && _categories.contains(t['category']?.toString())) {
      _category = t['category'].toString();
    }
    if (t != null && t['channel'] != null) {
      _channel = t['channel'].toString();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subjectController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _insertTag(String tag) {
    final text = _bodyController.text;
    final selection = _bodyController.selection;
    final start = selection.isValid && selection.start >= 0
        ? selection.start
        : text.length;
    final end =
        selection.isValid && selection.end >= 0 ? selection.end : text.length;
    final updated = text.replaceRange(start, end, tag);
    _bodyController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + tag.length),
    );
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final existing = widget.initialTemplate;
    Navigator.pop(context, <String, dynamic>{
      'id': existing?['id'] ?? 'tpl_${DateTime.now().millisecondsSinceEpoch}',
      'title': _titleController.text.trim(),
      'category': _category,
      'channel': _channel,
      'subject': _subjectController.text.trim(),
      'body': _bodyController.text.trim(),
      'verified': existing?['verified'] ?? false,
    });
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.initialTemplate != null;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 24,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 16 : 22),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      LucideIcons.messageSquarePlus,
                      color: Color(0xFF166534),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isEdit
                            ? 'Edit Custom Template'
                            : 'Create Custom Template',
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF14532D),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(
                        LucideIcons.x,
                        size: 18,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20, color: Color(0xFFE2E8F0)),
                const Text(
                  'Template Name *',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _titleController,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                  style: const TextStyle(fontSize: 13),
                  decoration: _dec('e.g. Monsoon VIP Clearance'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Category',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            initialValue: _category,
                            isExpanded: true,
                            onChanged: (v) =>
                                setState(() => _category = v ?? 'Promotional'),
                            decoration: _dec(''),
                            items: _categories
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(
                                      c,
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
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
                            onChanged: (v) =>
                                setState(() => _channel = v ?? 'Email'),
                            decoration: _dec(''),
                            items: const ['Email', 'Email + SMS']
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(
                                      c,
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Email Subject Line *',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _subjectController,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                  style: const TextStyle(fontSize: 13),
                  decoration: _dec('e.g. Flat 20% OFF on New Arrivals!'),
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    const Text(
                      'Template Body *',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF334155),
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final tag in ['{name}', '{coupon}', '{company}'])
                          InkWell(
                            onTap: () => _insertTag(tag),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFFBBF7D0),
                                ),
                              ),
                              child: Text(
                                '+$tag',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF15803D),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _bodyController,
                  maxLines: 4,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                  style: const TextStyle(fontSize: 13),
                  decoration: _dec(
                    'Hi {name}, enjoy exclusive savings with code {coupon}...',
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF334155),
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF166534),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          isEdit ? 'Save Template Changes' : 'Save Custom Template',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _dec(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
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

class MarketingConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;

  const MarketingConfirmDialog({
    super.key,
    this.title = 'Please Confirm',
    required this.message,
    this.confirmLabel = 'Confirm',
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      LucideIcons.triangleAlert,
                      color: Color(0xFFEF4444),
                      size: 22,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context, false),
                    icon: const Icon(
                      LucideIcons.x,
                      size: 16,
                      color: Color(0xFF64748B),
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFF1F5F9),
                      padding: const EdgeInsets.all(6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: Color(0xFF475569),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF334155),
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFEF4444),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        confirmLabel,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CampaignDetailsDialog extends StatelessWidget {
  final Map<String, dynamic> campaign;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const CampaignDetailsDialog({
    super.key,
    required this.campaign,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isMobile = screenWidth < 640;

    final status = (campaign['status'] ?? 'Sent').toString().toUpperCase();
    final recipients = (campaign['recipients'] as num?)?.toInt() ?? 0;
    final delivered = (campaign['delivered'] as num?)?.toInt() ?? recipients;
    final opened = (campaign['opened'] as num?)?.toInt() ??
        (status == 'SENT' ? (recipients > 0 ? 1 : 0) : 0);
    final clicked = (campaign['clicked'] as num?)?.toInt() ?? 0;
    final conversions = (campaign['conversions'] as num?)?.toInt() ?? 0;
    final budget = (campaign['budget'] as num?)?.toDouble() ?? 0;
    final revenue = (campaign['revenue'] as num?)?.toDouble() ?? 0;
    final roi = budget > 0 ? (((revenue - budget) / budget) * 100).round() : 0;
    final convRate =
        recipients > 0 ? ((conversions / recipients) * 100) : 0.0;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 660,
          maxHeight: screenHeight * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF166534),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      LucideIcons.mail,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _pill('EMAIL', const Color(0xFFDCFCE7),
                                const Color(0xFF15803D)),
                            const SizedBox(width: 6),
                            _pill(status, const Color(0xFFDCFCE7),
                                const Color(0xFF15803D)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          campaign['name'].toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      Navigator.pop(context);
                      onEdit();
                    },
                    tooltip: 'Edit Campaign',
                    icon: const Icon(
                      LucideIcons.pencil,
                      size: 16,
                      color: Color(0xFF475569),
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFF1F5F9),
                      padding: const EdgeInsets.all(7),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Close',
                    icon: const Icon(
                      LucideIcons.x,
                      size: 17,
                      color: Color(0xFF475569),
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFF1F5F9),
                      padding: const EdgeInsets.all(7),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),

            // Scrollable Body
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(isMobile ? 16 : 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // REAL-TIME CAMPAIGN ANALYTICS
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4).withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                LucideIcons.barChart2,
                                size: 15,
                                color: Color(0xFF15803D),
                              ),
                              SizedBox(width: 7),
                              Text(
                                'REAL-TIME CAMPAIGN ANALYTICS',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF15803D),
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (!isMobile)
                            Row(
                              children: [
                                Expanded(
                                  child: _analyticsMetricBox(
                                    'Sent / Delivered',
                                    '$recipients / $delivered',
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _analyticsMetricBox(
                                    'Opened / Clicked',
                                    '$opened / $clicked',
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _analyticsMetricBox(
                                    'Conversions (ROI)',
                                    '$conversions ($roi%)',
                                    valueColor: const Color(0xFF15803D),
                                  ),
                                ),
                              ],
                            )
                          else
                            Column(
                              children: [
                                _analyticsMetricBox(
                                  'Sent / Delivered',
                                  '$recipients / $delivered',
                                ),
                                const SizedBox(height: 8),
                                _analyticsMetricBox(
                                  'Opened / Clicked',
                                  '$opened / $clicked',
                                ),
                                const SizedBox(height: 8),
                                _analyticsMetricBox(
                                  'Conversions (ROI)',
                                  '$conversions ($roi%)',
                                  valueColor: const Color(0xFF15803D),
                                ),
                              ],
                            ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Target Conversion Rate Achieved',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF334155),
                                ),
                              ),
                              Text(
                                '${convRate.toStringAsFixed(1)}%',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF15803D),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: (convRate / 100).clamp(0.05, 1.0),
                              minHeight: 7,
                              backgroundColor: const Color(0xFFE2E8F0),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Color(0xFF166534),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // CONTENT & COPYWRITING
                    const Row(
                      children: [
                        Icon(
                          LucideIcons.fileText,
                          size: 14,
                          color: Color(0xFF475569),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'CONTENT & COPYWRITING',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF475569),
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Subject: ${campaign['subject']}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '"${campaign['body']}"',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontStyle: FontStyle.italic,
                              color: Color(0xFF475569),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // 2x2 METADATA GRID
                    if (!isMobile) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _audienceSection()),
                          const SizedBox(width: 20),
                          Expanded(child: _promoSection()),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _scheduleSection()),
                          const SizedBox(width: 20),
                          Expanded(child: _loyaltySection()),
                        ],
                      ),
                    ] else ...[
                      _audienceSection(),
                      const SizedBox(height: 14),
                      _promoSection(),
                      const SizedBox(height: 14),
                      _scheduleSection(),
                      const SizedBox(height: 14),
                      _loyaltySection(),
                    ],
                    const SizedBox(height: 16),

                    // CAMPAIGN OWNERSHIP
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CAMPAIGN OWNERSHIP',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF475569),
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 28,
                            runSpacing: 6,
                            children: [
                              Text(
                                'Owner / Manager: ${campaign['owner'] ?? 'Store Admin'}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF475569),
                                ),
                              ),
                              Text(
                                'Assigned Representative: ${campaign['representative'] ?? 'Marketing Desk'}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            // Footer
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 16 : 22,
                vertical: 14,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onDelete();
                      },
                      icon: const Icon(LucideIcons.trash2, size: 15),
                      label: const Text(
                        'Delete Campaign',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFFFEF2F2),
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(color: Color(0xFFFECACA)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF334155),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Close Details Panel',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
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

  Widget _audienceSection() {
    final recipients = (campaign['recipients'] as num?)?.toInt() ?? 0;
    return _infoBlock(
      title: 'AUDIENCE GROUP',
      icon: LucideIcons.users,
      rows: [
        ('Audience Segment:', (campaign['audienceGroup'] ?? 'All').toString()),
        ('Target Reach:', '$recipients recipients'),
        ('Location Focus:', (campaign['location'] ?? 'All Locations').toString()),
      ],
    );
  }

  Widget _promoSection() {
    final coupon = (campaign['coupon'] ?? 'N/A').toString();
    return _infoBlock(
      title: 'PROMO CODE DETAILS',
      icon: LucideIcons.gift,
      rows: [
        ('Offer Type:', (campaign['offerType'] ?? 'Standard').toString()),
        ('Coupon:', coupon),
        ('Discount:', (campaign['discount'] ?? '% OFF').toString()),
        ('Min Purchase:', '₹${campaign['minPurchase'] ?? '0'}'),
      ],
    );
  }

  Widget _scheduleSection() {
    final recurring = campaign['recurring'] == true;
    return _infoBlock(
      title: 'DISPATCH & SCHEDULE',
      icon: LucideIcons.calendarClock,
      rows: [
        ('Date:', (campaign['scheduleDate'] ?? 'N/A').toString()),
        ('Time:', (campaign['scheduleTime'] ?? 'N/A').toString()),
        ('Recurring:', recurring ? 'Yes (Recurring)' : 'No (One time)'),
      ],
    );
  }

  Widget _loyaltySection() {
    return _infoBlock(
      title: 'LOYALTY & AUTOMATION',
      icon: LucideIcons.settings,
      rows: [
        ('Points Granted:', '${campaign['pointsGranted'] ?? 0}'),
        ('Referral Bonus:', '₹${campaign['referralBonus'] ?? '(None)'}'),
        ('Auto-Trigger Event:', (campaign['autoTrigger'] ?? 'Manual').toString()),
      ],
    );
  }

  Widget _infoBlock({
    required String title,
    required IconData icon,
    required List<(String, String)> rows,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13.5, color: const Color(0xFF475569)),
            const SizedBox(width: 6),
            Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Color(0xFF475569),
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),
        const SizedBox(height: 8),
        ...rows.map(
          (r) => Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: RichText(
              text: TextSpan(
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                children: [
                  TextSpan(text: '${r.$1} '),
                  TextSpan(
                    text: r.$2,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _analyticsMetricBox(
    String label,
    String value, {
    Color valueColor = const Color(0xFF0F172A),
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}
