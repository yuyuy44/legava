import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/rule/explore_kind.dart';
import 'package:legava/helpers/source/book_source_extensions.dart';
import 'package:legava/utils/js_engine/worker_js_evaluator.dart';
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

  test('能识别 JS 错误文本，避免把它当发现页内容缓存', () {
    // 发现页脚本出错时引擎不抛异常，而是把错误文本作为结果返回。
    // 若不识别，就会被解析成 ERROR:... 分类并长期缓存，
    // 导致修复后仍一直显示旧错误。
    expect(
      BookSourceExtensions.looksLikeJsError('ReferenceError: QM_TAGS is not defined'),
      true,
    );
    expect(BookSourceExtensions.looksLikeJsError('ERROR:xxx'), true);
    expect(BookSourceExtensions.looksLikeJsError(''), true);
    expect(
      BookSourceExtensions.looksLikeJsError('[{"title":"热门","url":"https://a"}]'),
      false,
    );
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

  test('执行 action 不会凭空写入自定义变量', () async {
    // source.getVariable() 是用户填写的自定义变量，与发现页状态无关。
    // 早期实现把按钮改动的 c 回写到自定义变量，会在用户并未填写该字段时
    // 凭空生成一个值，属于错误行为。
    final source = BookSource();
    source.bookSourceUrl = 'https://api-bc.wtzw.com';

    await source.runExploreAction(r'c = {ch:"男频"};');

    expect(source.getVariable(), '');
  });

  test('同一书源的脚本共用 JS 作用域，全局变量会留存', () async {
    // 原项目用 Rhino 的共享作用域：发现页脚本与按钮 action 在同一作用域，
    // 脚本定义的全局变量（如控制频道的 c）会留存。
    // 若每次执行都新建引擎，这里第二次执行就看不到第一次设置的 c。
    final source = BookSource();
    source.bookSourceUrl = 'https://shared-scope.example';

    await source.runExploreAction(r'c = {ch:"男频"};');
    await source.runExploreAction(r'source.setVariable(JSON.stringify(c));');

    expect(source.getVariable(), '{"ch":"男频"}');
  });

  test('开启 worker 通道后仍共用持久作用域且桥回调生效', () async {
    WorkerJsEvaluator.exploreEnabled = true;
    addTearDown(() => WorkerJsEvaluator.exploreEnabled = true);

    final source = BookSource();
    // 用独立域名，避免与上面按 bookSourceUrl 缓存的主 isolate 作用域串味
    source.bookSourceUrl = 'https://worker-scope.example';

    var refreshed = false;
    await source.runExploreAction(
      r'c = {ch:"女频"}; java.refreshExplore();',
      onRefreshExplore: () => refreshed = true,
    );
    expect(refreshed, true, reason: 'refreshExplore 桥应跨 isolate 回到主 isolate');

    // 第二次求值必须看到第一次 action 设置的全局变量（持久作用域语义）
    final text = await source.evalExploreUiJs('JSON.stringify(c)');
    expect(text, '{"ch":"女频"}');
    expect(WorkerJsEvaluator.totalEvalCount, greaterThan(1));
  });

  test('infoMap 提供 Map 方法，cache 未命中返回 null', () async {
    final source = BookSource();
    source.bookSourceUrl = 'https://infomap-methods.example';

    await source.runExploreAction(r'infoMap.put("排序", "时间");');

    expect(
      await source.evalExploreUiJs('typeof infoMap.get'),
      'function',
    );
    expect(
      await source.evalExploreUiJs('infoMap.get("排序")'),
      '时间',
    );
    expect(
      await source.evalExploreUiJs('infoMap.get("不存在") === null ? "null" : "bad"'),
      'null',
    );
    expect(
      await source.evalExploreUiJs(
        'JSON.parse(cache.get("legava_missing_key")) === null ? "null" : "bad"',
      ),
      'null',
    );
    expect(
      await source.evalExploreUiJs('JSON.stringify(infoMap)'),
      '{"排序":"时间"}',
    );
  });

  test('批量 viewName 求值按顺序返回，单条失败不影响其它', () async {
    final source = BookSource();
    source.bookSourceUrl = 'https://batch-viewname.example';

    final values = await source.evalExploreUiJsBatch(<String>[
      "'线路A'",
      '1 + 1',
      "JSON.parse('bad')",
      "'线路' + 'B'",
    ]);

    expect(values[0], '线路A');
    expect(values[1], '2');
    expect(values[2], isNull);
    expect(values[3], '线路B');
  });

  test('切换 worker 通道后重建作用域，不串用另一条路径的全局状态', () async {
    WorkerJsEvaluator.exploreEnabled = false;
    addTearDown(() => WorkerJsEvaluator.exploreEnabled = true);
    final source = BookSource();
    source.bookSourceUrl = 'https://switch-scope.example';

    await source.runExploreAction(r'c = {ch:"主isolate"};');
    expect(await source.evalExploreUiJs('JSON.stringify(c)'), '{"ch":"主isolate"}');

    // 切到 worker：主 isolate 作用域里的 c 不该被带过去，也不能因为
    // 复用旧作用域而读到过期值。
    WorkerJsEvaluator.exploreEnabled = true;
    expect(await source.evalExploreUiJs('typeof c'), 'undefined');

    await source.runExploreAction(r'c = {ch:"worker"};');
    expect(await source.evalExploreUiJs('JSON.stringify(c)'), '{"ch":"worker"}');
  });
}
