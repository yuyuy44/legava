/// 二维码扫码 Activity - 对应原 Android 项目的 QrCodeActivity.kt
library;

import 'package:legava/generated/i18n_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/qrcode_utils.dart'; // QRCodeUtils

import 'qr_image_picker.dart';
import 'qrcode_fragment.dart';
import 'scan_result_callback.dart';

/// 二维码扫码 Activity
class QrCodeActivity extends StatefulWidget {
  const QrCodeActivity({super.key});

  @override
  State<QrCodeActivity> createState() => _QrCodeActivityState();
}

class _QrCodeActivityState extends State<QrCodeActivity>
    implements ScanResultCallback {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('scan_qr_code'.getString(context)),
        actions: [
          // 从相册选择二维码图片
          IconButton(
            icon: const Icon(Icons.photo_library),
            tooltip: 'select_from_album'.getString(context),
            onPressed: _chooseFromGallery,
          ),
        ],
      ),
      body: QrCodeFragment(callback: this),
    );
  }

  /// 从相册 / 文件选择二维码图片
  ///
  /// 选图由 qr_image_picker.dart 统一处理（移动端 image_picker、
  /// 桌面 file_selector），解码走纯 Dart，三端都能用。
  Future<void> _chooseFromGallery() async {
    try {
      final String? path = await pickQrImagePath();
      if (path == null) return;

      // 解析图片中的二维码（对应原项目 HandleFileContract.IMAGE + QRCodeUtils.parseCodeResult）
      final result = await QRCodeUtils.parseCodeFromFile(path);

      if (!mounted) return;

      if (result != null && result.isNotEmpty) {
        // 成功解析，返回结果
        Navigator.of(context).pop(result);
      } else {
        // 未识别到二维码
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

  @override
  void onScanResultCallback(String? result) {
    if (!mounted) return;

    // 返回扫码结果
    Navigator.of(context).pop(result);
  }
}
