/// 二维码扫码 Activity - 对应原 Android 项目的 QrCodeActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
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

      // TODO: 实现图片二维码解析功能
      // 需要集成 QRCodeUtils.parseCodeResult
      // 当前标记为待实现

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('TODO: 实现图片二维码解析功能')));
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
