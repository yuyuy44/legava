/// Web 服务是否需要持有唤醒锁（可单测的纯函数）
///
/// 两条来源取并集：WebServiceConfig 显式要求（WIFI 传书等场景），
/// 或用户在「其它设置 - Web服务唤醒锁」里开启。wakelock_plus 支持
/// Android / iOS / Web / macOS / Windows / Linux，故不再限定平台。
library;

bool shouldEnableWakeLock({
  required bool configUseWakeLock,
  required bool appConfigEnabled,
}) {
  return configUseWakeLock || appConfigEnabled;
}
