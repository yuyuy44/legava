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

  static const EventChannel _eventChannel = EventChannel(
    'legava/clipboard/events',
  );

  /// 剪贴板变化事件流（真正的系统事件，无需轮询）
  ///
  /// - Android：`ClipboardManager.OnPrimaryClipChangedListener`
  /// - Windows：`AddClipboardFormatListener` → `WM_CLIPBOARDUPDATE`
  /// - iOS：系统不提供跨应用通知，订阅会立即收到 notImplemented 错误，
  ///   调用方应回退到 [changeCount] 轮询。
  static Stream<void> get changes =>
      _eventChannel.receiveBroadcastStream().map<void>((_) {});

  /// 剪贴板是否有文本（不读取内容、不触发系统粘贴提示）
  static Future<bool> hasText() async {
    try {
      return await Clipboard.hasStrings();
    } catch (_) {
      // 平台不支持或通道异常时按「没有内容」处理，避免误弹提示
      return false;
    }
  }

  /// 剪贴板变化计数（各平台均为「免读内容」的实现）
  ///
  /// - iOS：`UIPasteboard.changeCount`（免提示；读内容才会弹「允许粘贴」）
  /// - Android：`OnPrimaryClipChangedListener` 累加的计数
  /// - Windows：`GetClipboardSequenceNumber()`
  ///
  /// 任何应用写入剪贴板都会让计数变化，读计数本身不会取内容。
  /// 因此轮询时先比较它，只有计数变了才真正读取内容 —— 一次复制只读一次。
  /// 未实现的平台（macOS/Linux 等）返回 null，调用方按「无法判断」降级。
  static Future<int?> changeCount() async {
    try {
      return await _channel.invokeMethod<int>('changeCount');
    } catch (_) {
      // 通道不存在（非 iOS / 旧二进制）时返回 null，调用方按「无法判断」处理
      return null;
    }
  }
}
