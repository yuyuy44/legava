import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 正文编辑纯文本模式接线护栏
void main() {
  test('加载/保存/滚动/菜单都接入投影', () {
    final src = File('lib/ui/book/read/content_edit_dialog.dart')
        .readAsStringSync();
    // 加载时建立投影并隐藏图片标记
    expect(
      src.contains(
        '_projection = _plainText ? ContentEditProjection(raw) : null',
      ),
      isTrue,
    );
    expect(
      src.contains('_contentController.text = _projection?.text ?? raw'),
      isTrue,
    );
    // 保存时放回图片标记
    expect(
      src.contains('projection.replace(0, projection.text.length, edited)'),
      isTrue,
    );
    // 滚动用显示坐标映射
    expect(src.contains('_projection?.displayOffset(durChapterPos)'), isTrue);
    // 菜单可切换且持久化
    expect(src.contains("value: 'plain_text'"), isTrue);
    expect(
      src.contains('AppConfig.instance.contentEditPlainText = _plainText'),
      isTrue,
    );
  });

  test('默认关闭，8 语言含文案', () {
    final cfg = File('lib/helpers/config/app_config.dart').readAsStringSync();
    expect(
      cfg.contains("prefs.getBool('contentEditPlainText') ?? false"),
      isTrue,
      reason: '默认应关闭，保持原编辑行为',
    );
    for (final lang in ['zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'pt', 'es', 'vi']) {
      final s = File('assets/i18n/$lang.json').readAsStringSync();
      expect(
        s.contains('"content_edit_plain_text"'),
        isTrue,
        reason: '$lang 缺文案',
      );
    }
  });
}
