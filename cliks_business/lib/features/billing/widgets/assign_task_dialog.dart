import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../audit_center/providers/ca_state_provider.dart';

class AssignTaskDialog extends ConsumerStatefulWidget {
  const AssignTaskDialog({super.key});

  @override
  ConsumerState<AssignTaskDialog> createState() => _AssignTaskDialogState();
}

class _AssignTaskDialogState extends ConsumerState<AssignTaskDialog> {
  final _emailController = TextEditingController();
  final _titleController = TextEditingController();
  final _dueDateController = TextEditingController();

  String? _selectedClient;
  String _selectedPriority = 'Medium';
  bool _requireUpload = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final clients = ref.read(caStateProvider).clients;
      if (clients.data.isEmpty && !clients.isLoading) {
        ref.read(caStateProvider.notifier).fetchClients();
      }
    });
  }

  final List<String> _priorities = [
    'Low',
    'Medium',
    'High',
    'Critical',
  ];

  @override
  void dispose() {
    _emailController.dispose();
    _titleController.dispose();
    _dueDateController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 7)),
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF166534),
              onPrimary: Colors.white,
              onSurface: Color(0xFF111827),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      final formatted =
          '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
      setState(() {
        _dueDateController.text = formatted;
      });
    }
  }

  void _handleAssignTask() {
    final title = _titleController.text.trim();
    final clientName = _selectedClient ?? 'Client';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          title.isNotEmpty
              ? 'Operation task "$title" assigned to $clientName successfully.'
              : 'Operation task assigned to $clientName successfully.',
        ),
        backgroundColor: const Color(0xFF166534),
        behavior: SnackBarBehavior.floating,
      ),
    );

    Navigator.pop(context, {
      'title': title.isNotEmpty ? title : 'Compliance Task',
      'client': clientName,
      'dueDate': _dueDateController.text.trim().isNotEmpty
          ? _dueDateController.text.trim()
          : '2026-12-30',
      'status': 'Pending',
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      insetPadding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 500,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 18 : 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: const [
                  Text('✅ ', style: TextStyle(fontSize: 18)),
                  Expanded(
                    child: Text(
                      'Assign Practice Operation Task',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF111827),
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // 1. SELECT CLIENT
              _buildFieldLabel('SELECT CLIENT'),
              const SizedBox(height: 8),
              Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFD1D5DB), width: 1.2),
                ),
                child: DropdownButtonHideUnderline(
                  child: () {
                    final liveClients = ref.watch(caStateProvider).clients.data;
                    final clientNames = liveClients
                        .map((c) => c.name.isNotEmpty ? c.name : c.email)
                        .where((s) => s.isNotEmpty)
                        .toSet()
                        .toList();
                    final selectedValue =
                        clientNames.contains(_selectedClient)
                            ? _selectedClient
                            : null;
                    return DropdownButton<String>(
                      value: selectedValue,
                      isExpanded: true,
                      hint: Text(
                        clientNames.isEmpty
                            ? 'No practice clients found'
                            : 'Select a practice client',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: Color(0xFF9CA3AF),
                        ),
                      ),
                      icon: const Icon(
                        LucideIcons.chevronDown,
                        size: 16,
                        color: Color(0xFF4B5563),
                      ),
                      items: clientNames.map((client) {
                        return DropdownMenuItem<String>(
                          value: client,
                          child: Text(
                            client,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: Color(0xFF111827),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setState(() {
                          _selectedClient = val;
                          if (val != null) {
                            for (final c in liveClients) {
                              final label =
                                  c.name.isNotEmpty ? c.name : c.email;
                              if (label == val && c.email.isNotEmpty) {
                                _emailController.text = c.email;
                                break;
                              }
                            }
                          }
                        });
                      },
                    );
                  }(),
                ),
              ),
              const SizedBox(height: 18),

              // 2. BUSINESS OWNER EMAIL (For sync & notification) *
              _buildFieldLabel('BUSINESS OWNER EMAIL (For sync & notification) *'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: Color(0xFF111827),
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: 'e.g. owner@business.com',
                  hintStyle: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF9CA3AF),
                    fontWeight: FontWeight.w400,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFD1D5DB), width: 1.2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFF166534), width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // 3. TASK DESCRIPTION TITLE
              _buildFieldLabel('TASK DESCRIPTION TITLE'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _titleController,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: Color(0xFF111827),
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: 'Draft return, verify investment deductions...',
                  hintStyle: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF9CA3AF),
                    fontWeight: FontWeight.w400,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFD1D5DB), width: 1.2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFF166534), width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // 4. PRIORITY & DUE DATE (Side by Side)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // PRIORITY
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFieldLabel('PRIORITY'),
                        const SizedBox(height: 8),
                        Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFD1D5DB), width: 1.2),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedPriority,
                              isExpanded: true,
                              icon: const Icon(LucideIcons.chevronDown, size: 16, color: Color(0xFF4B5563)),
                              items: _priorities.map((priority) {
                                return DropdownMenuItem<String>(
                                  value: priority,
                                  child: Text(
                                    priority,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      color: Color(0xFF111827),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _selectedPriority = val;
                                  });
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),

                  // DUE DATE
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFieldLabel('DUE DATE'),
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: _pickDate,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFD1D5DB), width: 1.2),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _dueDateController.text.isEmpty ? 'dd/mm/yyyy' : _dueDateController.text,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: _dueDateController.text.isEmpty
                                          ? const Color(0xFF9CA3AF)
                                          : const Color(0xFF111827),
                                      fontWeight: _dueDateController.text.isEmpty
                                          ? FontWeight.w400
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  LucideIcons.calendar,
                                  size: 16,
                                  color: Color(0xFF111827),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // 5. Checkbox: Require document upload from client
              InkWell(
                onTap: () {
                  setState(() {
                    _requireUpload = !_requireUpload;
                  });
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: Checkbox(
                          value: _requireUpload,
                          activeColor: const Color(0xFF166534),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          side: const BorderSide(color: Color(0xFF9CA3AF), width: 1.5),
                          onChanged: (val) {
                            setState(() {
                              _requireUpload = val ?? false;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Require document upload from client',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF111827),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // Bottom Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (isMobile)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF374151),
                          side: const BorderSide(color: Color(0xFFD1D5DB), width: 1.2),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Cancel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF374151),
                          ),
                        ),
                      ),
                    )
                  else
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF374151),
                        side: const BorderSide(color: Color(0xFFD1D5DB), width: 1.2),
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF374151),
                        ),
                      ),
                    ),
                  SizedBox(width: isMobile ? 10 : 14),
                  if (isMobile)
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _handleAssignTask,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF166534),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Assign Task',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    )
                  else
                    ElevatedButton(
                      onPressed: _handleAssignTask,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF166534),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Assign Task',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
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

  Widget _buildFieldLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: Color(0xFF4B5563),
        letterSpacing: 0.5,
      ),
    );
  }
}
