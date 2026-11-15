import 'package:flutter/widgets.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/utils/app_i18n.dart';

/// 带参数的译文：含 `%s` / `%1$s` / `%d` 的模板必须走这里或 [AppI18n.tFormat]。
extension I18nFormatExtension on String {
  String getStringFormat(BuildContext context, [List<Object?> args = const []]) =>
      AppI18n.format(getString(context), args);
}
