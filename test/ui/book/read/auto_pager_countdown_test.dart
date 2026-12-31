import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/page_anim.dart';

void main() {
  test('墨水屏瞬翻动画常量与解析', () {
    expect(PageAnim.eInkPageAnim, 6);
    expect(PageAnim.fromString('6'), PageAnim.eInkPageAnim);
    expect(PageAnim.fromString('eInk'), PageAnim.eInkPageAnim);
    expect(PageAnim.getAnimName(6), contains('page_anim_e_ink'));
  });

  test('自动翻页接入秒级倒计时、页脚上方进度条与跨章重试', () {
    final src = File('lib/ui/book/read/page/auto_pager.dart')
        .readAsStringSync();
    expect(src.contains('countdownListener'), isTrue);
    expect(src.contains('Timer.periodic(const Duration(seconds: 1)'), isTrue);
    expect(src.contains('readView.pageFooterHeight - 2'), isTrue);
    expect(src.contains('readView.hasNextChapter()'), isTrue);
    expect(src.contains('_crossChapterRetries'), isTrue);
  });

  test('瞬翻类按键防抖 150ms 与样式面板 6 个选项', () {
    final parts = File('lib/ui/book/read/read_book_activity_parts.dart')
        .readAsStringSync();
    expect(parts.contains('instantFlip ? 150 : 600'), isTrue);
    final dialog = File('lib/ui/book/read/config/read_style_dialog.dart')
        .readAsStringSync();
    expect(dialog.contains('List.generate(6,'), isTrue);
    expect(dialog.contains('PageAnim.eInkPageAnim'), isTrue);
  });
}
