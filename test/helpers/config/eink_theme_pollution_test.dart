import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// EInk 的黑白是「生效主题的派生值」，不能写回用户保存的配色：
/// 之前 applyTheme 直接给 colorAccent 等 setter 赋值（会落盘），
/// 导致切回浅色/跟随系统后封面文字与边框永久变黑，
/// 只有夜间模式（读未被污染的 colorAccentNight）才恢复红色。
void main() {
  test('applyTheme 的 EInk 分支不写用户配色字段', () {
    final src = File('lib/helpers/config/theme_config.dart').readAsStringSync();

    // EInk 不应有写回用户配色的分支：旧实现是
    // `if (isEInkMode) { colorPrimary = ...; colorAccent = ...; }`。
    // 夜间/日间分支写 colorBackground 是上游原有的亮度兜底，不在禁止范围。
    expect(
      RegExp(
        r'if \(AppConfig\.instance\.isEInkMode\).*?\{[\s\S]{0,400}?'
        r'AppConfig\.instance\.color(?:Primary|Accent|Background|BottomBackground)\s*=',
      ).hasMatch(src),
      isFalse,
      reason: 'EInk 分支不得写回用户配色',
    );
    // getAccentColor 仍保留 EInk 黑色派生
    expect(src.contains('0xFF000000'), isTrue);
  });

  test('ThemeAdapter 为 EInk 派生白底且不读用户背景字段作为生效值', () {
    final src = File('lib/ui/theme_adapter.dart').readAsStringSync();
    expect(src.contains('config.isEInkMode'), isTrue);
    expect(
      src.contains('isEInk ? 0xFFFFFFFF : config.colorBackground'),
      isTrue,
    );
  });
}
