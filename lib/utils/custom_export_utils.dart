/// 自定义导出工具类 - 对应原项目的 utils/CustomExportUtils.kt
///
/// 提供自定义导出（按章节范围分割导出 EPUB）相关的工具方法
library;

import '../helpers/config/app_config.dart';

/// 匹配待"输入的章节"字符串（对应原项目 regexEpisode）
///
/// 格式示例: "1-5,8,10-18"
final RegExp _regexEpisode = RegExp(r'\d+(-\d+)?(,\d+(-\d+)?)*');

/// 是否启用自定义导出（对应原项目 enableCustomExport）
///
/// 启用条件: AppConfig.enableCustomExport 为 true 且导出类型为 EPUB (exportType == 1)
///
/// @author Discut
bool enableCustomExport() {
  return AppConfig.instance.enableCustomExport && AppConfig.instance.exportType == 1;
}

/// 验证输入的范围是否正确（对应原项目 verificationField）
///
/// @since 1.0.0
/// @author Discut
/// @param text 输入的范围字符串，如 "1-5,8,10-18"
/// @return 是否正确
bool verificationField(String text) {
  return _regexEpisode.hasMatch(text) && text == _regexEpisode.stringMatch(text);
}
