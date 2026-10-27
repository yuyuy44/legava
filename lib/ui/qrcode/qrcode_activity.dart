/// 二维码扫码 Activity - 对应原 Android 项目的 QrCodeActivity.kt
library;

import 'dart:io' show Platform;

import 'package:file_selector/file_selector.dart'; // 桌面选图
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:image_picker/image_picker.dart';
import 'package:legava/utils/qrcode_utils.dart'; // QRCodeUtils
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
  final ImagePicker _picker = ImagePicker();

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
  /// `image_picker` 只有移动端实现，桌面端用 `file_selector` 选文件；
  /// 解码本身走纯 Dart（见 qr_image_decoder.dart），因此三端都能用。
  Future<void> _chooseFromGallery() async {
    try {
      final String? path = await _pickImagePath();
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

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('select_image_failed_format', [e]))));
    }
  }

  /// 选一张图片，返回本地路径（移动端相册 / 桌面文件选择）
  Future<String?> _pickImagePath() async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      final image = await _picker.pickImage(source: ImageSource.gallery);
      return image?.path;
    }
    const typeGroup = XTypeGroup(
      label: 'image',
      extensions: <String>['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'],
    );
    final file = await openFile(acceptedTypeGroups: const [typeGroup]);
    return file?.path;
  }

  @override
  void onScanResultCallback(String? result) {
    if (!mounted) return;

    // 返回扫码结果
    Navigator.of(context).pop(result);
  }
}
