import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class PosBarcodeScannerDialog extends StatefulWidget {
  final ValueChanged<String> onCodeScanned;

  const PosBarcodeScannerDialog({super.key, required this.onCodeScanned});

  @override
  State<PosBarcodeScannerDialog> createState() =>
      _PosBarcodeScannerDialogState();
}

class _PosBarcodeScannerDialogState extends State<PosBarcodeScannerDialog>
    with SingleTickerProviderStateMixin {
  late final MobileScannerController _scannerController;
  late final AnimationController _laserController;
  final TextEditingController _manualCtrl = TextEditingController();
  final FocusNode _manualFocus = FocusNode();

  bool _soundActive = true;
  bool _cameraError = false;
  String? _cameraErrorMsg;
  String? _lastScannedCode;
  DateTime? _lastScannedAt;

  @override
  void initState() {
    super.initState();
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      autoStart: true,
    );
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _manualFocus.requestFocus();
    });
  }

  Future<void> _retryCamera() async {
    setState(() {
      _cameraError = false;
      _cameraErrorMsg = null;
    });
    try {
      await _scannerController.start();
    } catch (e) {
      if (mounted) {
        setState(() {
          _cameraError = true;
          _cameraErrorMsg = e.toString();
        });
      }
    }
  }

  @override
  void dispose() {
    _laserController.dispose();
    _manualCtrl.dispose();
    _manualFocus.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  void _handleDetectedCode(String rawCode) {
    final code = rawCode.trim();
    if (code.isEmpty) return;

    final now = DateTime.now();
    if (_lastScannedCode == code &&
        _lastScannedAt != null &&
        now.difference(_lastScannedAt!) < const Duration(milliseconds: 1400)) {
      return;
    }

    _lastScannedCode = code;
    _lastScannedAt = now;
    widget.onCodeScanned(code);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 480,
          constraints: const BoxConstraints(maxWidth: 500),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 32,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Emerald Green Header (Image 6)
                Container(
                  color: const Color(0xFF059669),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Center(
                          child: Icon(
                            LucideIcons.scanBarcode,
                            size: 19,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Supermarket Barcode / QR Scanner',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Point camera or use hardware barcode scanner gun',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFFD1FAE5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: const Icon(
                            LucideIcons.x,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Dark Navy Camera Viewfinder (Image 6)
                Container(
                  height: 240,
                  width: double.infinity,
                  color: const Color(0xFF0F172A),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (!_cameraError)
                        Positioned.fill(
                          child: MobileScanner(
                            controller: _scannerController,
                            onDetect: (capture) {
                              for (final barcode in capture.barcodes) {
                                final val = barcode.rawValue;
                                if (val != null && val.trim().isNotEmpty) {
                                  _handleDetectedCode(val);
                                  break;
                                }
                              }
                            },
                            errorBuilder: (context, error) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted && !_cameraError) {
                                  setState(() {
                                    _cameraError = true;
                                    _cameraErrorMsg =
                                        error.errorDetails?.message ??
                                        error.errorCode.name;
                                  });
                                }
                              });
                              return const SizedBox.shrink();
                            },
                          ),
                        ),

                      // Subtle dark scrim only when camera has an error so live video stays crystal clear
                      if (_cameraError)
                        Positioned.fill(
                          child: Container(
                            color: const Color(
                              0xFF0F172A,
                            ).withValues(alpha: 0.92),
                          ),
                        ),

                      // Glowing Emerald Reticle Frame
                      SizedBox(
                        width: 210,
                        height: 136,
                        child: Stack(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(
                                    0xFF10B981,
                                  ).withValues(alpha: 0.35),
                                  width: 1.2,
                                ),
                              ),
                            ),
                            // Top-left corner
                            Positioned(
                              top: 0,
                              left: 0,
                              child: _cornerBracket(top: true, left: true),
                            ),
                            // Top-right corner
                            Positioned(
                              top: 0,
                              right: 0,
                              child: _cornerBracket(top: true, left: false),
                            ),
                            // Bottom-left corner
                            Positioned(
                              bottom: 0,
                              left: 0,
                              child: _cornerBracket(top: false, left: true),
                            ),
                            // Bottom-right corner
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: _cornerBracket(top: false, left: false),
                            ),
                            // Animated Laser Scan Line
                            AnimatedBuilder(
                              animation: _laserController,
                              builder: (context, _) {
                                return Positioned(
                                  top: 10 + (_laserController.value * 112),
                                  left: 8,
                                  right: 8,
                                  child: Container(
                                    height: 2,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(
                                            0xFF10B981,
                                          ).withValues(alpha: 0.8),
                                          blurRadius: 10,
                                          spreadRadius: 1,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      // Status Pill at bottom of viewfinder
                      Positioned(
                        bottom: 14,
                        left: 12,
                        right: 12,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: _cameraError
                                        ? const Color(0xFFF59E0B)
                                        : const Color(0xFF10B981),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    _cameraError
                                        ? 'Camera unavailable${_cameraErrorMsg != null ? ' ($_cameraErrorMsg)' : ''}'
                                        : 'Align QR Code / Barcode in frame',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                if (_cameraError) ...[
                                  const SizedBox(width: 8),
                                  InkWell(
                                    onTap: _retryCamera,
                                    child: const Text(
                                      'Retry',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF10B981),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Bottom Input + Add to Cart + Footer (Image 6)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 42,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: const Color(0xFFCBD5E1),
                                ),
                              ),
                              child: TextField(
                                controller: _manualCtrl,
                                focusNode: _manualFocus,
                                onSubmitted: _handleDetectedCode,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF0F172A),
                                ),
                                decoration: const InputDecoration(
                                  hintText:
                                      'Or scan with USB/BT Gun or type code...',
                                  hintStyle: TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF94A3B8),
                                  ),
                                  prefixIcon: Icon(
                                    LucideIcons.scanBarcode,
                                    size: 16,
                                    color: Color(0xFF64748B),
                                  ),
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 42,
                            child: ElevatedButton(
                              onPressed: () =>
                                  _handleDetectedCode(_manualCtrl.text),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                              child: const Text(
                                'Add to Cart',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          InkWell(
                            onTap: () =>
                                setState(() => _soundActive = !_soundActive),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _soundActive
                                      ? LucideIcons.volume2
                                      : LucideIcons.volumeX,
                                  size: 13,
                                  color: _soundActive
                                      ? const Color(0xFF059669)
                                      : const Color(0xFF94A3B8),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'POS Sound: ${_soundActive ? 'Active' : 'Muted'}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Text(
                            'Press Enter or pull scanner trigger',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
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
      ),
    );
  }

  Widget _cornerBracket({required bool top, required bool left}) {
    const color = Color(0xFF10B981);
    const thickness = 3.0;
    const len = 18.0;
    return Container(
      width: len,
      height: len,
      decoration: BoxDecoration(
        border: Border(
          top: top
              ? const BorderSide(color: color, width: thickness)
              : BorderSide.none,
          bottom: !top
              ? const BorderSide(color: color, width: thickness)
              : BorderSide.none,
          left: left
              ? const BorderSide(color: color, width: thickness)
              : BorderSide.none,
          right: !left
              ? const BorderSide(color: color, width: thickness)
              : BorderSide.none,
        ),
      ),
    );
  }
}
