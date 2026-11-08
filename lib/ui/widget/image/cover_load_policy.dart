/// 封面网络加载策略（可单测的纯函数）
library;

bool shouldLoadCoverImage({
  required bool widgetOnlyWifi,
  required bool configOnlyWifi,
  required bool isWifi,
}) {
  if (!widgetOnlyWifi && !configOnlyWifi) return true;
  return isWifi;
}
