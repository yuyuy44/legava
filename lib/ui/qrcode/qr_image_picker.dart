/// 全平台「从图片识别二维码」的选图入口
///
/// 摄像头扫码（mobile_scanner）只有 Android / iOS 实现，但二维码**图片**
/// 解码走纯 Dart（qr_image_decoder.dart），三端都能用。把选图抽到这里，
/// 扫码页和扫码 Fragment 共用同一条链路，桌面端不再出现「不支持」占位。
library;

import 'dart:io' show Platform;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';

/// 选一张图片并返回本地路径；用户取消返回 null。
Future<String?> pickQrImagePath() async {
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
    final image = await ImagePicker().pickImage(source: ImageSource.gallery);
    return image?.path;
  }
  const typeGroup = XTypeGroup(
    label: 'image',
    extensions: <String>['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'],
  );
  final file = await openFile(acceptedTypeGroups: const [typeGroup]);
  return file?.path;
}
