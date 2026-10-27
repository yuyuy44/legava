/// 二维码扫码 Fragment - 对应原 Android 项目的 QrCodeFragment.kt
///
/// ⚠️ 平台限制：`mobile_scanner` 只实现了 Android / iOS。
/// 在桌面端（Windows/macOS/Linux）创建 `MobileScannerController` 或
/// `MobileScanner` 部件会抛
///   `MissingPluginException(No implementation found for method listen on
///    channel dev.steenbakker.mobile_scanner/scanner/event)`
/// 直接崩溃（从「调试源 → 扫描二维码」进来就会踩到）。
/// 因此这里先判平台，不支持时显示提示，**不创建任何控制器**。
library;

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'scan_result_callback.dart';

/// 当前平台是否支持摄像头扫码（mobile_scanner 仅 Android / iOS）
bool get isQrScanSupported =>
    !kIsWeb && (Platform.isAndroid || Platform.isIOS);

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
  /// 仅支持的平台才创建（不支持的平台创建即崩溃）
  MobileScannerController? controller;

  bool _isScanned = false;

  @override
  void initState() {
    super.initState();
    if (isQrScanSupported) {
      controller = MobileScannerController(
        // 初始化解码配置，只识别二维码
        formats: const [BarcodeFormat.qrCode],
        // 设置是否全区域识别，默认 false（只识别中心区域）
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
  }

  @override
  void dispose() {
    final c = controller;
    if (c != null) unawaited(c.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c == null) {
      // 桌面端/Web：没有摄像头插件实现，给明确提示而不是让页面炸掉
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'scan_not_supported'.getString(context),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }

    return MobileScanner(
      controller: c,
      onDetect: (capture) {
        if (_isScanned) return; // 防止重复扫描

        final List<Barcode> barcodes = capture.barcodes;
        for (final barcode in barcodes) {
          if (barcode.rawValue != null && barcode.rawValue!.isNotEmpty) {
            _isScanned = true;
            // 停止分析
            unawaited(c.stop());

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
    final c = controller;
    if (c != null) unawaited(c.start());
  }
}
