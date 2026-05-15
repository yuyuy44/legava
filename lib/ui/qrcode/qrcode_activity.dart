/// 二维码扫码 Activity - 对应原 Android 项目的 QrCodeActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:legado_flutter/utils/qrcode_utils.dart'; // QRCodeUtils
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
        title: const Text('扫描二维码'),
        actions: [
          // 从相册选择二维码图片
          IconButton(
            icon: const Icon(Icons.photo_library),
            tooltip: '从相册选择',
            onPressed: _chooseFromGallery,
          ),
        ],
      ),
      body: QrCodeFragment(callback: this),
    );
  }

  /// 从相册选择二维码图片
  Future<void> _chooseFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery);

      if (image == null) return;

      // 解析图片中的二维码（对应原项目 HandleFileContract.IMAGE + QRCodeUtils.parseCodeResult）
      final result = await QRCodeUtils.parseCodeFromFile(image.path);

      if (!mounted) return;

      if (result != null && result.isNotEmpty) {
        // 成功解析，返回结果
        Navigator.of(context).pop(result);
      } else {
        // 未识别到二维码
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('未识别到二维码')));
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('选择图片失败: $e')));
    }
  }

  @override
  void onScanResultCallback(String? result) {
    if (!mounted) return;

    // 返回扫码结果
    Navigator.of(context).pop(result);
  }
}
