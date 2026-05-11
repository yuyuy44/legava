/// 扫码结果回调接口 - 对应原 Android 项目的 ScanResultCallback.kt
library;

/// 扫码结果回调接口
abstract class ScanResultCallback {
  /// 扫码结果回调
  void onScanResultCallback(String? result);
}
