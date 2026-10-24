import 'package:flutter/services.dart';

/// 剪贴板辅助方法
///
/// iOS 14+ 起，**读取**剪贴板内容（`Clipboard.getData`）会让系统弹出
/// 「已从 XX 粘贴」横幅（iOS 16 起还会弹「允许粘贴？」确认框）。
/// 如果定时轮询剪贴板，就会变成用户看到的「频繁弹窗」。
///
/// `Clipboard.hasStrings()` 走的是 `UIPasteboard.hasStrings`，
/// 只判断「有没有内容」而不读取内容，**不会触发任何提示**。
/// 所以自动检测一律先用它探测，真正读取留给用户主动操作。
class ClipboardHelper {
  const ClipboardHelper._();

  /// 剪贴板是否有文本（不读取内容、不触发系统粘贴提示）
  static Future<bool> hasText() async {
    try {
      return await Clipboard.hasStrings();
    } catch (_) {
      // 平台不支持或通道异常时按「没有内容」处理，避免误弹提示
      return false;
    }
  }
}
