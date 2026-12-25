import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../widgets/app_ui_kit.dart';
import '../models/category_models.dart';
import '../providers/categories_state_provider.dart';

class CategoryFormDialog extends ConsumerStatefulWidget {
  final CategoryModel? existingCategory;
  final CategoryModel? initialParentCategory;

  const CategoryFormDialog({
    super.key,
    this.existingCategory,
    this.initialParentCategory,
  });

  @override
  ConsumerState<CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends ConsumerState<CategoryFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _imageUrlCtrl;
  late final TextEditingController _descCtrl;
  final TextEditingController _productSearchCtrl = TextEditingController();

  String? _selectedParentId; // null = Top-Level Main Category
  bool _isActive = true;
  bool _showUrlInput = false;
  String? _uploadedFileName;
  final Set<String> _selectedProductIds = {};
  bool _assignmentsModified = false;

  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.existingCategory != null;

  static const List<Map<String, String>> _sampleImages = [
    {
      'name': '🍱 Snacks Tray',
      'url':
          'https://images.unsplash.com/photo-1541544741938-0af808871cc0?w=600&auto=format&fit=crop&q=80',
    },
    {
      'name': '🍵 Tea Cup',
      'url':
          'https://images.unsplash.com/photo-1576092768241-dec231879fc3?w=600&auto=format&fit=crop&q=80',
    },
    {
      'name': '☕ Coffee Beans',
      'url':
          'https://images.unsplash.com/photo-1514432324607-a09d9b4aefdd?w=600&auto=format&fit=crop&q=80',
    },
    {
      'name': '🥤 Cold Drinks',
      'url':
          'https://images.unsplash.com/photo-1581009146145-b5ef050c2e1e?w=600&auto=format&fit=crop&q=80',
    },
    {
      'name': '🥖 Bakery & Bread',
      'url':
          'https://images.unsplash.com/photo-1509440159596-0249088772ff?w=600&auto=format&fit=crop&q=80',
    },
    {
      'name': '🍪 Biscuit',
      'url':
          'https://images.unsplash.com/photo-1558961363-fa8fdf82db35?w=600&auto=format&fit=crop&q=80',
    },
  ];

  @override
  void initState() {
    super.initState();
    final c = widget.existingCategory;
    _nameCtrl = TextEditingController(text: c?.categoryName ?? '');
    _imageUrlCtrl = TextEditingController(text: c?.imageUrl ?? '')
      ..addListener(() {
        if (mounted) setState(() {});
      });
    _descCtrl = TextEditingController(text: c?.description ?? '');
    _isActive = c?.isActive ?? true;
    final initialUrl = c?.imageUrl ?? '';
    _showUrlInput =
        initialUrl.isNotEmpty && !initialUrl.startsWith('data:image/');

    if (c != null) {
      _selectedParentId = c.parentId;
      final state = ref.read(categoriesStateProvider);
      for (final p in state.productsForCategory(c)) {
        _selectedProductIds.add(p.id);
      }
    } else if (widget.initialParentCategory != null) {
      _selectedParentId = widget.initialParentCategory!.id;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _imageUrlCtrl.dispose();
    _descCtrl.dispose();
    _productSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImageFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      Uint8List? bytes = file.bytes;
      if ((bytes == null || bytes.isEmpty) && !kIsWeb && file.path != null) {
        bytes = await File(file.path!).readAsBytes();
      }
      if (bytes == null || bytes.isEmpty) {
        if (mounted) {
          AppSnackbar.show(
            context,
            'Selected image file is empty or could not be read.',
            type: SnackType.error,
          );
        }
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        if (mounted) {
          AppSnackbar.show(
            context,
            'Please choose an image smaller than 5 MB.',
            type: SnackType.warning,
          );
        }
        return;
      }

      final nameLower = file.name.toLowerCase();
      final mime = nameLower.endsWith('.png')
          ? 'image/png'
          : nameLower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';
      final dataUri = 'data:$mime;base64,${base64Encode(bytes)}';

      if (mounted) {
        setState(() {
          _imageUrlCtrl.text = dataUri;
          _uploadedFileName = file.name;
          _showUrlInput = false;
          _errorMessage = null;
        });
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(
          context,
          'Unable to load image: $e',
          type: SnackType.error,
        );
      }
    }
  }

  Widget _buildPreviewImage(String src) {
    if (src.isEmpty) {
      return const Icon(LucideIcons.image, color: Color(0xFF94A3B8));
    }
    if (src.startsWith('data:image/')) {
      final commaIdx = src.indexOf(',');
      if (commaIdx != -1) {
        try {
          final bytes = base64Decode(src.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            errorBuilder: (c, e, s) =>
                const Icon(LucideIcons.image, color: Color(0xFF94A3B8)),
          );
        } catch (_) {}
      }
    }
    return Image.network(
      src,
      fit: BoxFit.cover,
      errorBuilder: (c, e, s) =>
          const Icon(LucideIcons.image, color: Color(0xFF94A3B8)),
    );
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _errorMessage = 'Please enter a category name.');
      return;
    }
    if (_isEditing && _selectedParentId == widget.existingCategory!.id) {
      setState(() => _errorMessage = 'A category cannot be its own parent.');
      return;
    }

    final parsedParent = _selectedParentId == null
        ? null
        : (int.tryParse(_selectedParentId!) ?? _selectedParentId);

    final parsedProductIds =
        _selectedProductIds.map((id) => int.tryParse(id) ?? id).toList();

    final payload = <String, dynamic>{
      'category_name': name,
      'parent_id': parsedParent,
      'description': _descCtrl.text.trim(),
      'image_url': _imageUrlCtrl.text.trim(),
      'is_active': _isActive ? 1 : 0,
      if (!_isEditing || _assignmentsModified) 'product_ids': parsedProductIds,
    };

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final notifier = ref.read(categoriesStateProvider.notifier);
      if (_isEditing) {
        await notifier.updateCategory(widget.existingCategory!.id, payload);
      } else {
        await notifier.createCategory(payload);
      }
      if (mounted) {
        Navigator.of(context).pop();
        AppSnackbar.show(
          context,
          _isEditing
              ? 'Category "$name" updated.'
              : 'Category "$name" created successfully.',
          type: SnackType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(categoriesStateProvider);
    final mainParents = state.mainCategories
        .where((c) => !_isEditing || c.id != widget.existingCategory!.id)
        .toList();

    final selectedParentList =
        mainParents.where((c) => c.id == _selectedParentId).toList();
    final selectedParentName = selectedParentList.isNotEmpty
        ? selectedParentList.first.categoryName
        : null;

    final eligibleProducts = state.catalogProducts.where((p) {
      if (_isEditing && p.categoryId == widget.existingCategory!.id) {
        return true;
      }
      return p.isUncategorized;
    }).toList();

    final q = _productSearchCtrl.text.trim().toLowerCase();
    final filteredProducts = eligibleProducts.where((p) {
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.sku.toLowerCase().contains(q);
    }).toList();

    final previewUrl = _imageUrlCtrl.text.trim();
    final isNarrow = MediaQuery.of(context).size.width < 600;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isNarrow ? 12 : 24,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isNarrow ? 16 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ─── HEADER ───
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.pencil,
                              size: 16,
                              color: Color(0xFF15803D),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _isEditing
                                    ? 'Edit Category'
                                    : 'Create New Category',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          selectedParentName == null
                              ? 'Configuring as a top-level Main Category'
                              : 'Configuring as a Subcategory under $selectedParentName',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: _isSubmitting ? null : () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        LucideIcons.x,
                        size: 16,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // ─── HIERARCHY LEVEL DROPDOWN ───
              const Text(
                'HIERARCHY LEVEL',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF475569),
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String?>(
                value: mainParents.any((c) => c.id == _selectedParentId)
                    ? _selectedParentId
                    : null,
                isExpanded: true,
                decoration: _inputDeco('Top-Level Main Category (No Parent)'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Top-Level Main Category (No Parent)'),
                  ),
                  ...mainParents.map(
                    (c) => DropdownMenuItem<String?>(
                      value: c.id,
                      child: Text('↳ Subcategory of: ${c.categoryName}'),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _selectedParentId = v),
              ),
              const SizedBox(height: 6),
              Text(
                selectedParentName == null
                    ? '✨ Top-level category (e.g. Snacks, Beverages, Groceries).'
                    : '↳ Nested under Main Category: $selectedParentName',
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 16),

              // ─── CATEGORY NAME ───
              const Text(
                'CATEGORY NAME *',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF475569),
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _nameCtrl,
                style: const TextStyle(fontSize: 13),
                decoration: _inputDeco('e.g. Snacks, Beverages, Groceries'),
              ),
              const SizedBox(height: 16),

              // ─── CATEGORY COVER IMAGE ───
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  const Text(
                    'CATEGORY COVER IMAGE',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF475569),
                      letterSpacing: 0.4,
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _showUrlInput = !_showUrlInput),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LucideIcons.link,
                          size: 12,
                          color: Color(0xFF15803D),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _showUrlInput
                              ? 'Hide Web Image URL'
                              : 'Paste Web Image URL instead',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: _buildPreviewImage(previewUrl),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: _pickImageFile,
                          icon: const Icon(LucideIcons.upload, size: 14),
                          label: const Text(
                            'Upload Image File',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF15803D),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            _uploadedFileName ?? 'PNG, JPG or WebP',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _uploadedFileName != null
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFF94A3B8),
                              fontWeight: _uploadedFileName != null
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (_showUrlInput) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _imageUrlCtrl,
                        style: const TextStyle(fontSize: 12.5),
                        decoration: _inputDeco(
                          'Paste Web Image URL (https://...)',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // ─── QUICK SAMPLE IMAGES ───
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'QUICK SAMPLE IMAGES',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _sampleImages.map((s) {
                        final selected = previewUrl == s['url'];
                        return InkWell(
                          onTap: () {
                            _imageUrlCtrl.text = s['url']!;
                            setState(() => _showUrlInput = true);
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? const Color(0xFFECFDF5)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: selected
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Text(
                              s['name']!,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFF334155),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ─── DESCRIPTION (OPTIONAL) ───
              const Text(
                'DESCRIPTION (OPTIONAL)',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF475569),
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _descCtrl,
                maxLines: 2,
                style: const TextStyle(fontSize: 13),
                decoration:
                    _inputDeco('Brief note or summary about this category...'),
              ),
              const SizedBox(height: 16),

              // ─── CATEGORY STATUS CARD ───
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Category Status',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Enable or disable this category across your catalog',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _statusPill(
                            label: 'Active',
                            selected: _isActive,
                            activeColor: const Color(0xFF15803D),
                            onTap: () => setState(() => _isActive = true),
                          ),
                          _statusPill(
                            label: 'Inactive',
                            selected: !_isActive,
                            activeColor: const Color(0xFF64748B),
                            onTap: () => setState(() => _isActive = false),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ─── ASSIGN PRODUCTS TO THIS CATEGORY ───
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFECFDF5),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  LucideIcons.box,
                                  size: 14,
                                  color: Color(0xFF15803D),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Flexible(
                                child: Text(
                                  'Assign Products to this Category',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${_selectedProductIds.length} Selected',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _productSearchCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: _inputDeco(
                              'Search uncategorized products by name or SKU...',
                            ),
                          ),
                        ),
                        if (filteredProducts.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _assignmentsModified = true;
                                final allSelected = filteredProducts.every(
                                  (p) => _selectedProductIds.contains(p.id),
                                );
                                if (allSelected) {
                                  for (final p in filteredProducts) {
                                    _selectedProductIds.remove(p.id);
                                  }
                                } else {
                                  for (final p in filteredProducts) {
                                    _selectedProductIds.add(p.id);
                                  }
                                }
                              });
                            },
                            child: const Text(
                              'Select All',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF15803D),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 170),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Material(
                        color: const Color(0xFFF8FAFC),
                        child: filteredProducts.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(18),
                                child: Center(
                                  child: Text(
                                    'No eligible uncategorized products found.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF94A3B8),
                                    ),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                itemCount: filteredProducts.length,
                                itemBuilder: (ctx, i) {
                                  final p = filteredProducts[i];
                                  final checked =
                                      _selectedProductIds.contains(p.id);
                                  return CheckboxListTile(
                                    dense: true,
                                    value: checked,
                                    onChanged: (v) {
                                      setState(() {
                                        _assignmentsModified = true;
                                        if (v == true) {
                                          _selectedProductIds.add(p.id);
                                        } else {
                                          _selectedProductIds.remove(p.id);
                                        }
                                      });
                                    },
                                    title: Text(
                                      p.name,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    subtitle: Text(
                                      'SKU: ${p.sku.isNotEmpty ? p.sku : '—'} • ₹${p.sellingPrice.toStringAsFixed(0)} • Stock: ${p.stockQuantity} ${p.unit}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF991B1B),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed:
                        _isSubmitting ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _isEditing ? 'Save Changes' : 'Create Category',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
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

  Widget _statusPill({
    required String label,
    required bool selected,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? Colors.white : const Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDeco(String hint) {
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
        borderSide: const BorderSide(color: Color(0xFF15803D), width: 1.2),
      ),
    );
  }
}
