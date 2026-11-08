/// 阅读记录统计卡片背景图选择（可单测的纯函数）
library;

String readRecordCoverPath({
  required bool isNight,
  required String dayPath,
  required String nightPath,
}) {
  final chosen = isNight ? nightPath : dayPath;
  return chosen.isEmpty ? (isNight ? dayPath : nightPath) : chosen;
}
