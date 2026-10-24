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

  static const MethodChannel _channel = MethodChannel('legava/clipboard');

  /// 剪贴板是否有文本（不读取内容、不触发系统粘贴提示）
  static Future<bool> hasText() async {
    try {
      return await Clipboard.hasStrings();
    } catch (_) {
      // 平台不支持或通道异常时按「没有内容」处理，避免误弹提示
      return false;
    }
  }

  /// 剪贴板变化计数（仅 iOS 实现；其它平台返回 null）
  ///
  /// iOS 没有跨应用的变化通知（`UIPasteboard.changedNotification` 只在本 App
  /// 写入时触发），但 `UIPasteboard.changeCount` 是**免提示**的计数器：
  /// 任何 App 写入都会 +1，读它不会弹「允许粘贴」。
  /// 因此轮询时先比较它，只有计数变了才真正读取内容 —— 一次复制只读一次。
  static Future<int?> changeCount() async {
    try {
      return await _channel.invokeMethod<int>('changeCount');
    } catch (_) {
      // 通道不存在（非 iOS / 旧二进制）时返回 null，调用方按「无法判断」处理
      return null;
    }
  }
}
