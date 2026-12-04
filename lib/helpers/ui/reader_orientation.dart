/// 阅读页屏幕方向锁定（对应上游 BaseReadBookActivity.setOrientation）
///
/// 阅读页与样式预览共用，避免预览作为独立路由进入时方向不一致。
library;

import 'dart:async';

import 'package:flutter/services.dart';

import '../config/app_config.dart';

/// 按 AppConfig.screenOrientation 施加方向锁定
void applyReaderOrientation() {
  final List<DeviceOrientation> orientations;
  switch (AppConfig.instance.screenOrientation) {
    case '1':
      orientations = [DeviceOrientation.portraitUp];
    case '2':
      orientations = [DeviceOrientation.landscapeLeft];
    case '4':
      orientations = [DeviceOrientation.portraitDown];
    // 0 不锁定 / 3 传感器 / 未知：跟随系统
    default:
      orientations = DeviceOrientation.values;
  }
  unawaited(SystemChrome.setPreferredOrientations(orientations));
}
