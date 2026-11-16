/// 二维码扫码 Fragment - 对应原 Android 项目的 QrCodeFragment.kt
///
/// 摄像头扫码（mobile_scanner）只实现了 Android / iOS，在桌面端创建
/// `MobileScannerController` 会抛 MissingPluginException 直接崩溃，因此
/// 只在支持的平台创建控制器。
///
/// 桌面端不显示「不支持」占位：二维码图片解码是纯 Dart 的全平台能力，
/// 这里直接提供「选择二维码图片」按钮走 pickQrImagePath + 解码，
/// 与移动端 AppBar 的相册入口等价。
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/qrcode_utils.dart';

import 'qr_image_picker.dart';
import 'scan_result_callback.dart';

/// 当前平台是否支持摄像头扫码（mobile_scanner 仅 Android / iOS）
bool get isQrScanSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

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
      // 桌面端 / Web：没有摄像头插件，但图片识别全平台可用。
      // 给一个直接可点的主操作，而不是「不支持」提示。
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.qr_code_scanner,
                size: 56,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'scan_from_image_hint'.getString(context),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _scanFromImage,
                icon: const Icon(Icons.image_outlined),
                label: Text('select_from_album'.getString(context)),
              ),
            ],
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

  /// 从本地图片识别二维码（桌面 / Web 的主路径）
  Future<void> _scanFromImage() async {
    try {
      final path = await pickQrImagePath();
      if (path == null || !mounted) return;
      final result = await QRCodeUtils.parseCodeFromFile(path);
      if (!mounted) return;
      if (result != null && result.isNotEmpty) {
        widget.callback?.onScanResultCallback(result);
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('qr_not_recognized'))));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(I18nFmt.selectImageFailedFormat(e)),
        ),
      );
    }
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
