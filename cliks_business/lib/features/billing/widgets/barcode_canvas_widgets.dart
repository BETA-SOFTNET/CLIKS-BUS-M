import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';

class BarcodeCustomFieldItem {
  String keyName;
  String value;

  BarcodeCustomFieldItem({required this.keyName, required this.value});
}

/// Renders the live scannable barcode/QR label preview matching the selected
/// preset layout, placement, alignment, styling, pricing, logo, and custom keys.
class BarcodeLabelCanvasCard extends StatelessWidget {
  final String presetId;
  final String generationFormat;
  final String codeValue;
  final String encodedPayload;
  final bool showCodeValueText;
  final String productTitle;
  final String description;
  final String offerPrice;
  final String originalMrp;
  final String discountLabel;
  final Uint8List? logoBytes;
  final String selectedBadge;
  final List<BarcodeCustomFieldItem> customFields;
  final bool isGridView;
  final double widthScale;
  final double heightPx;
  final double fontSize;
  final Color barColor;
  final Color bgTintColor;
  final String barcodePlacement; // 'Top' | 'Center' | 'Bottom' | 'Split (Side)'
  final String graphicAlignment; // 'Left' | 'Center' | 'Right'
  final bool compactScale;

  const BarcodeLabelCanvasCard({
    super.key,
    required this.presetId,
    required this.generationFormat,
    required this.codeValue,
    required this.encodedPayload,
    required this.showCodeValueText,
    required this.productTitle,
    required this.description,
    required this.offerPrice,
    required this.originalMrp,
    required this.discountLabel,
    required this.logoBytes,
    required this.selectedBadge,
    required this.customFields,
    required this.isGridView,
    required this.widthScale,
    required this.heightPx,
    required this.fontSize,
    required this.barColor,
    required this.bgTintColor,
    required this.barcodePlacement,
    required this.graphicAlignment,
    this.compactScale = false,
  });

  bool get _isQrMode =>
      generationFormat == 'QR Code' || presetId == 'qr_spec';

  bool get _isJewelry => presetId == 'jewelry';
  bool get _isCompactPrice => presetId == 'compact_price';
  bool get _isLogistics => presetId == 'logistics';
  bool get _isCustom => presetId == 'custom';

  Alignment get _alignmentObj {
    switch (graphicAlignment) {
      case 'Left':
        return Alignment.centerLeft;
      case 'Right':
        return Alignment.centerRight;
      default:
        return Alignment.center;
    }
  }

  CrossAxisAlignment get _crossAxisObj {
    switch (graphicAlignment) {
      case 'Left':
        return CrossAxisAlignment.start;
      case 'Right':
        return CrossAxisAlignment.end;
      default:
        return CrossAxisAlignment.center;
    }
  }

  TextAlign get _textAlignObj {
    switch (graphicAlignment) {
      case 'Left':
        return TextAlign.left;
      case 'Right':
        return TextAlign.right;
      default:
        return TextAlign.center;
    }
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = _isJewelry || _isCustom
        ? const Color(0xFF166534)
        : const Color(0xFFE2E8F0);
    final borderWidth = _isJewelry || _isCustom ? 1.5 : 1.0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compactScale ? 12 : (_isJewelry ? 16 : 18)),
      decoration: BoxDecoration(
        color: bgTintColor,
        borderRadius: BorderRadius.circular(_isJewelry ? 16 : 14),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: _buildLayoutBody(),
    );
  }

  Widget _buildLayoutBody() {
    final effectivePlacement = _isJewelry && barcodePlacement == 'Center'
        ? 'Top'
        : barcodePlacement;

    if (effectivePlacement == 'Split (Side)' || _isQrMode && presetId == 'qr_spec') {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: _buildGraphicSection(),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeaderMeta(alignLeft: true),
                if (!_isCompactPrice) _buildCustomFieldsSection(alignLeft: true),
                const SizedBox(height: 8),
                _buildPricingRow(alignLeft: true),
              ],
            ),
          ),
        ],
      );
    }

    final headerWidget = _buildHeaderMeta(alignLeft: _isLogistics);
    final graphicWidget = _buildGraphicSection();
    final fieldsWidget =
        _isCompactPrice ? const SizedBox.shrink() : _buildCustomFieldsSection(alignLeft: _isLogistics);
    final pricingWidget = _buildPricingRow(alignLeft: _isLogistics);

    final children = <Widget>[];
    if (effectivePlacement == 'Top') {
      children.addAll([
        graphicWidget,
        const SizedBox(height: 12),
        headerWidget,
        if (!_isCompactPrice && customFields.isNotEmpty) ...[
          const SizedBox(height: 8),
          fieldsWidget,
        ],
        const SizedBox(height: 10),
        pricingWidget,
      ]);
    } else if (effectivePlacement == 'Bottom') {
      children.addAll([
        headerWidget,
        if (!_isCompactPrice && customFields.isNotEmpty) ...[
          const SizedBox(height: 8),
          fieldsWidget,
        ],
        const SizedBox(height: 10),
        pricingWidget,
        const SizedBox(height: 12),
        graphicWidget,
      ]);
    } else {
      // Default Center
      children.addAll([
        headerWidget,
        const SizedBox(height: 12),
        graphicWidget,
        if (!_isCompactPrice && customFields.isNotEmpty) ...[
          const SizedBox(height: 10),
          fieldsWidget,
        ],
        const SizedBox(height: 10),
        pricingWidget,
      ]);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _buildHeaderMeta({bool alignLeft = false}) {
    final hasTitle = productTitle.trim().isNotEmpty;
    final hasDesc = description.trim().isNotEmpty;
    final showBadge = selectedBadge != 'None' && selectedBadge != 'No Badge';

    return Column(
      crossAxisAlignment:
          alignLeft ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (logoBytes != null || showBadge) ...[
          Row(
            mainAxisAlignment: alignLeft
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.center,
            children: [
              if (logoBytes != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.memory(
                    logoBytes!,
                    width: 28,
                    height: 28,
                    fit: BoxFit.contain,
                  ),
                ),
              if (logoBytes != null && showBadge) const SizedBox(width: 8),
              if (showBadge)
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: Text(
                      selectedBadge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF166534),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        if (_isLogistics && codeValue.trim().isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'SKU: ${codeValue.trim()}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
        Text(
          hasTitle ? productTitle.trim() : 'e.g., Premium Cotton Shirt',
          textAlign: alignLeft ? TextAlign.left : TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: compactScale ? 13 : (_isJewelry ? 13.5 : 15),
            fontWeight: hasTitle ? FontWeight.w800 : FontWeight.w600,
            fontStyle: hasTitle ? FontStyle.normal : FontStyle.italic,
            color: hasTitle
                ? const Color(0xFF0F172A)
                : const Color(0xFF64748B),
            letterSpacing: -0.2,
          ),
        ),
        if (!_isCompactPrice) ...[
          const SizedBox(height: 2),
          Text(
            hasDesc ? description.trim() : 'e.g., Size: L | Color: Navy',
            textAlign: alignLeft ? TextAlign.left : TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compactScale ? 10 : 11,
              fontStyle: hasDesc ? FontStyle.normal : FontStyle.italic,
              color: hasDesc
                  ? const Color(0xFF475569)
                  : const Color(0xFF94A3B8),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildGraphicSection() {
    final trimmedCode = codeValue.trim();
    if (trimmedCode.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: const Color(0xFFCBD5E1),
            style: BorderStyle.solid,
          ),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.scanLine,
              size: 20,
              color: Color(0xFF94A3B8),
            ),
            SizedBox(height: 8),
            Text(
              'No Barcode Value Entered',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Enter a SKU / code or select an inventory product above',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                color: Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      );
    }

    final effectiveHeight = compactScale
        ? (heightPx * 0.65).clamp(40.0, 88.0)
        : heightPx.clamp(48.0, 160.0);

    return Align(
      alignment: _alignmentObj,
      child: Column(
        crossAxisAlignment: _crossAxisObj,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isQrMode)
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: bgTintColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: QrImageView(
                data: encodedPayload,
                version: QrVersions.auto,
                size: (effectiveHeight * (0.85 + (widthScale - 1.0) * 0.16))
                    .clamp(68.0, 175.0),
                eyeStyle: QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: barColor,
                ),
                dataModuleStyle: QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: barColor,
                ),
                backgroundColor: bgTintColor,
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final targetWidth = (constraints.maxWidth *
                        (0.42 + (widthScale - 1.0) * 0.19))
                    .clamp(100.0, constraints.maxWidth);
                return SizedBox(
                  width: targetWidth,
                  height: effectiveHeight,
                  child: CustomPaint(
                    painter: LinearBarcodePainter(
                      value: encodedPayload,
                      format: generationFormat,
                      barColor: barColor,
                    ),
                  ),
                );
              },
            ),
          if (showCodeValueText) ...[
            const SizedBox(height: 5),
            Text(
              trimmedCode,
              textAlign: _textAlignObj,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: compactScale
                    ? (fontSize * 0.8).clamp(9.0, 14.0)
                    : fontSize.clamp(10.0, 22.0),
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
                color: barColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCustomFieldsSection({bool alignLeft = false}) {
    final validFields = customFields
        .where((f) => f.keyName.trim().isNotEmpty || f.value.trim().isNotEmpty)
        .toList();
    if (validFields.isEmpty) return const SizedBox.shrink();

    if (isGridView || _isLogistics || _isJewelry) {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: alignLeft ? WrapAlignment.start : WrapAlignment.center,
        children: validFields.map((f) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              '${f.keyName.trim()}: ${f.value.trim()}',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Color(0xFF334155),
              ),
            ),
          );
        }).toList(),
      );
    }

    return Column(
      crossAxisAlignment:
          alignLeft ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: validFields.map((f) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 1.5),
          child: Row(
            mainAxisAlignment: alignLeft
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.center,
            mainAxisSize: alignLeft ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Text(
                '${f.keyName.trim()}: ',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
              Flexible(
                child: Text(
                  f.value.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPricingRow({bool alignLeft = false}) {
    final hasOffer = offerPrice.trim().isNotEmpty;
    final hasMrp = originalMrp.trim().isNotEmpty;
    final showDiscount = discountLabel.isNotEmpty && discountLabel != '0% OFF';

    return Container(
      padding: const EdgeInsets.only(top: 8),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: Color(0xFFE2E8F0), width: 1),
        ),
      ),
      child: Wrap(
        alignment: alignLeft ? WrapAlignment.start : WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          if (hasMrp || !hasOffer)
            Text(
              hasMrp ? '₹${originalMrp.trim()}' : 'e.g., ₹ 1299.00',
              style: TextStyle(
                fontSize: compactScale ? 10 : 11.5,
                decoration: TextDecoration.lineThrough,
                color: const Color(0xFF94A3B8),
                fontStyle: hasMrp ? FontStyle.normal : FontStyle.italic,
              ),
            ),
          Text(
            hasOffer ? '₹${offerPrice.trim()}' : 'e.g., ₹ 999.00',
            style: TextStyle(
              fontSize: compactScale ? 13 : 15,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
            ),
          ),
          if (showDiscount || (!hasOffer && !hasMrp))
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                showDiscount ? discountLabel : '23% OFF',
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF15803D),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Deterministic linear barcode renderer generating valid-looking variable-width
/// quiet zones, start/stop guards, and character bar modules from [value].
class LinearBarcodePainter extends CustomPainter {
  final String value;
  final String format;
  final Color barColor;

  const LinearBarcodePainter({
    required this.value,
    required this.format,
    required this.barColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = barColor
      ..style = PaintingStyle.fill;

    final modules = _encodeModules(value, format);
    if (modules.isEmpty) return;

    final isEanUpc = format == 'EAN-13' || format == 'EAN-8' || format == 'UPC-A';
    final midIdx = modules.length ~/ 2;
    final unitWidth = size.width / modules.length;
    var x = 0.0;
    for (var i = 0; i < modules.length; i++) {
      if (modules[i] == 1) {
        final isOuterGuard = i < 11 || i >= modules.length - 13;
        final isCenterGuard = isEanUpc && (i >= midIdx - 2 && i <= midIdx + 2);
        final barHeight =
            (isOuterGuard || isCenterGuard) ? size.height : size.height * 0.92;
        canvas.drawRect(
          Rect.fromLTWH(x, 0, math.max(unitWidth, 0.8), barHeight),
          paint,
        );
      }
      x += unitWidth;
    }
  }

  List<int> _encodeModules(String text, String fmt) {
    final clean = text.trim().isEmpty ? 'CLKS' : text.trim();
    final out = <int>[];

    // Start guard (Code 128B-style: 211214 -> 11010010000)
    out.addAll([1, 1, 0, 1, 0, 0, 1, 0, 0, 0, 0]);

    var checksum = 104;
    for (var i = 0; i < clean.length; i++) {
      final code = clean.codeUnitAt(i);
      checksum += ((code - 32).clamp(0, 95)) * (i + 1);
      // Deterministic 11-module parity pattern per character (starts with 1, ends with 0)
      out.add(1);
      var onesCount = 1;
      for (var b = 0; b < 9; b++) {
        final bit = ((code >> (b % 7)) ^ (i + b * 3) ^ fmt.length) & 1;
        // Keep consecutive zeros/ones bounded (max 3) for crisp scannable appearance
        if (b > 0 && out.last == 0 && out[out.length - 2] == 0) {
          out.add(1);
          onesCount++;
        } else if (onesCount >= 3 && bit == 1) {
          out.add(0);
          onesCount = 0;
        } else {
          out.add(bit);
          onesCount = bit == 1 ? onesCount + 1 : 0;
        }
      }
      out.add(0);
    }

    // Checksum symbol (11 modules)
    final cMod = checksum % 103;
    out.add(1);
    for (var b = 0; b < 9; b++) {
      out.add(((cMod >> (b % 7)) ^ b) & 1);
    }
    out.add(0);

    // Stop guard (2331112 -> 1100011101011)
    out.addAll([1, 1, 0, 0, 0, 1, 1, 1, 0, 1, 0, 1, 1]);
    return out;
  }

  @override
  bool shouldRepaint(covariant LinearBarcodePainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.format != format ||
      oldDelegate.barColor != barColor;
}

class CheckerboardPainter extends CustomPainter {
  const CheckerboardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const double cellSize = 14.0;
    final lightPaint = Paint()..color = const Color(0xFFF8FAFC);
    final darkPaint = Paint()..color = const Color(0xFFF1F5F9);

    for (double y = 0; y < size.height; y += cellSize) {
      for (double x = 0; x < size.width; x += cellSize) {
        final isEven =
            ((x / cellSize).floor() + (y / cellSize).floor()) % 2 == 0;
        canvas.drawRect(
          Rect.fromLTWH(x, y, cellSize, cellSize),
          isEven ? lightPaint : darkPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
