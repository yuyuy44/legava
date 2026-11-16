/// i18n 模板占位符的判定规则，生成器与护栏测试共用同一份实现。
library;

// 顺序格式符：%s / %d / %f；%% 不会被匹配。
final RegExp sequentialFormat = RegExp(r'%(?:[-#+ 0,(]*\d*(?:\.\d+)?)[sdf]');

// 位置参数：%1$s / %2$d。
final RegExp positionalFormat = RegExp(r'%(\d+)\$');

/// 模板需要的参数个数：顺序格式符个数与最大位置下标取较大者。
int i18nArgCount(String template) {
  final sequential = sequentialFormat.allMatches(template).length;
  var positional = 0;
  for (final match in positionalFormat.allMatches(template)) {
    final index = int.parse(match.group(1)!);
    if (index > positional) positional = index;
  }
  return sequential > positional ? sequential : positional;
}

/// 只有带格式符的文案才需要生成强类型入口；`%%` 不算。
bool isI18nTemplate(String template) => i18nArgCount(template) > 0;
