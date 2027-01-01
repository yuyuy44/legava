/// iOS 全屏系统栏策略（对应 iOS HIG：隐藏状态栏但保留 Home Indicator）
///
/// Android 用 `immersiveSticky` 同时隐藏状态栏与导航栏，手指从边缘上滑唤出；
/// iOS 上 `immersiveSticky` 会一并隐藏 Home Indicator，阅读/看漫画/看视频时
/// 必须上滑才能唤出，不符合 iOS 习惯。这里在 iOS 只隐藏顶部状态栏。
library;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';

Future<void> setImmersiveSystemUi() async {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    await SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.bottom],
    );
  } else {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
}
