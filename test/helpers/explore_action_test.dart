import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/rule/explore_kind.dart';
import 'package:legava/helpers/source/book_source_extensions.dart';
import 'test_setup.dart'; // setupDllPath

/// 发现页按钮项支持测试
///
/// 部分书源（如七猫）的发现项不是链接，而是 `type: 'button'` 的按钮，
/// 点击执行 action 里的 JS 来切换频道、展开分组、设置筛选条件。
/// 早期 ExploreKind 没有 type/action 字段，这类按钮点了毫无反应。
const _jsLib = r'''
  var CHANNELS = ['男频','女频','出版'];
  function pickChannel(i) { return CHANNELS[i]; }
''';

const _action = r'''
  (function(){
    var name = pickChannel(1);
    java.refreshExplore();
    name;
  })()
''';

void main() {
  // 第 3 个用例要跑 JS（jsLib + action），必须预加载 QuickJS native 库：
  // flutter test 不走插件管线，DLL 不在加载路径时引擎会**静默**返回空结果，
  // 表现为 refreshExplore 从未被调用，而不是抛异常。
  setUpAll(setupDllPath);

  test('ExploreKind 能解析 button 类型', () {
    final kind = ExploreKind.fromJson(<String, dynamic>{
      'title': '男频',
      'type': 'button',
      'action': 'c.ch="男频";',
    });
    expect(kind.isButton, true);
    expect(kind.action, 'c.ch="男频";');
  });

  test('普通分类项不是 button', () {
    final kind = ExploreKind.fromJson(<String, dynamic>{
      'title': '热门',
      'url': 'https://example.com/x',
    });
    expect(kind.isButton, false);
  });

  test('action 可执行 jsLib 函数并触发 refreshExplore', () async {
    final source = BookSource();
    source.bookSourceUrl = 'https://api-bc.wtzw.com';
    source.jsLib = _jsLib;

    var refreshed = false;
    await source.runExploreAction(
      _action,
      onRefreshExplore: () => refreshed = true,
    );

    expect(refreshed, true);
  });
}
