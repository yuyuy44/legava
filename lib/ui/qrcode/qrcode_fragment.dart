/// 二维码扫码 Fragment - 对应原 Android 项目的 QrCodeFragment.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'scan_result_callback.dart';

/// 二维码扫码 Fragment
///
/// 使用 mobile_scanner 实现二维码扫描功能
class QrCodeFragment extends StatefulWidget {
  final ScanResultCallback? callback;

  const QrCodeFragment({super.key, this.callback});

  @override
  State<QrCodeFragment> createState() => _QrCodeFragmentState();
}

class _QrCodeFragmentState extends State<QrCodeFragment> {
  MobileScannerController controller = MobileScannerController(
    // 初始化解码配置，只识别二维码
    formats: const [BarcodeFormat.qrCode],
    // 设置是否全区域识别，默认 false（只识别中心区域）
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  bool _isScanned = false;

  @override
  void dispose() {
    unawaited(controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MobileScanner(
      controller: controller,
      onDetect: (capture) {
        if (_isScanned) return; // 防止重复扫描

        final List<Barcode> barcodes = capture.barcodes;
        for (final barcode in barcodes) {
          if (barcode.rawValue != null && barcode.rawValue!.isNotEmpty) {
            _isScanned = true;
            // 停止分析
            unawaited(controller.stop());

            // 回调结果
            widget.callback?.onScanResultCallback(barcode.rawValue);
            return;
          }
        }
      },
    );
  }

  /// 重新开始扫描
  void restartScan() {
    setState(() {
      _isScanned = false;
    });
    unawaited(controller.start());
  }
}
