import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('singleUrl 源 sortUrl 不再以 Kotlin ignoreCase 位置参数调用 startsWith', () {
    final vm = File('lib/ui/main/rss/rss_view_model.dart').readAsStringSync();
    expect(vm.contains("sortUrl.startsWith('<js>', false)"), isFalse);
    expect(vm.contains("sortUrl.startsWith('@js:', false)"), isFalse);
    expect(vm.contains("lower.startsWith('<js>')"), isTrue);
    expect(vm.contains("rssSource.sortUrl is String"), isTrue);
    expect(vm.contains("lastIndexOf('</js>')"), isTrue);

    // 复现原崩溃：Dart String.startsWith 不接受第二个位置参数
    const dynamic s = '首页::http://yuedu.miaogongzi.net/gx.html';
    expect(() => s.startsWith('<js>', false), throwsA(isA<TypeError>()));
  });

  test('点击 singleUrl 源失败时给出错误提示而非静默无反应', () {
    final page = File('lib/ui/main/rss/rss_page.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    expect(page.contains('if (url == null || url.isEmpty)'), isTrue);
    expect(
      page.contains("AppToast.showMessage(AppI18n.t('wrong_format'))"),
      isTrue,
    );
    expect(
      page.contains(
        "catch (e) {\n      if (mounted) AppToast.showMessage('\$e');",
      ),
      isTrue,
    );
  });
}
