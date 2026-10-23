import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/models/debug.dart';

import '../../helpers/test_setup.dart';

class _Recorder implements Callback {
  final List<(int, String)> logs = [];

  @override
  void printLog(int state, String msg) {
    logs.add((state, msg));
  }

  String get dump => logs.map((e) => '${e.$1} ${e.$2}').join('\n');
}

/// 订阅源调试的 `key` 三分支（对应上游 `Debug.startDebug(rssSource, key)`）
///
/// - `分类名::url` → 调试指定分类（多分类源里非首个分类也能查）；
/// - 绝对地址 → 直接调正文规则；
/// - 其它 → 当关键词走 `searchUrl` 搜索。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  late HttpServer server;
  late String base;

  setUp(() async {
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';

    server.listen((request) async {
      final uri = request.uri;
      request.response.headers.contentType = ContentType.html;
      if (uri.path == '/feed') {
        request.response.write('''
<html><body>
<div class="item"><h2>文章一</h2><a href="/article/1">链接</a></div>
</body></html>''');
      } else if (uri.path == '/search') {
        request.response.write('''
<html><body>
<div class="item"><h2>搜索结果</h2><a href="/article/9">链接</a></div>
</body></html>''');
      } else if (uri.path == '/article/1') {
        request.response.write(
          '<html><body><div class="content">正文内容一</div></body></html>',
        );
      } else {
        request.response.statusCode = 404;
        request.response.write('<html><body>404</body></html>');
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  RssSource buildSource() => RssSource(
    sourceUrl: base,
    sourceName: 'debug-key-test',
    sortUrl: '$base/feed',
    searchUrl: '$base/search?q={{key}}',
    ruleArticles: '.item',
    ruleTitle: 'h2@text',
    ruleLink: 'a@href',
    ruleContent: '.content@text',
  );

  Future<String> runDebug(String key) async {
    final recorder = _Recorder();
    Debug.callback = recorder;
    Debug.debugSource = base;
    try {
      await Debug.startDebugRss(buildSource(), key: key);
    } finally {
      Debug.cancelDebug(destroy: true);
    }
    return recorder.dump;
  }

  test('key 为「分类名::url」时调试该分类', () async {
    final dump = await runDebug('我的分类::$base/feed');
    // 对齐上游：分类调试先报访问地址，再报开始解析分类页
    expect(dump, contains('⇒开始访问分类页'), reason: dump);
    expect(dump, contains('︾开始解析分类页'), reason: dump);
    expect(dump, contains('文章一'), reason: dump);
    expect(dump, contains('正文内容一'), reason: dump);
  });

  test('key 为绝对地址时直接调试正文', () async {
    final recorder = _Recorder();
    Debug.callback = recorder;
    Debug.debugSource = base;
    try {
      await Debug.startDebugRss(buildSource(), key: '$base/article/1');
    } finally {
      Debug.cancelDebug(destroy: true);
    }
    final dump = recorder.dump;
    expect(dump, contains('⇒开始访问内容页'));
    expect(dump, contains('正文内容一'), reason: dump);
    expect(dump, contains('内容页解析完成'), reason: dump);
    expect(recorder.logs.last.$1, 1000, reason: dump);
  });

  test('key 为关键词时走 searchUrl 搜索', () async {
    final dump = await runDebug('关键词');
    expect(dump, contains('⇒开始搜索关键字'));
    expect(dump, contains('︾开始解析搜索页'));
    expect(dump, contains('搜索结果'), reason: dump);
  });

  test('源未配置 searchUrl 时给出提示并结束', () async {
    final source = RssSource(
      sourceUrl: base,
      sourceName: 'no-search',
      ruleArticles: '.item',
      ruleTitle: 'h2@text',
    );
    final recorder = _Recorder();
    Debug.callback = recorder;
    Debug.debugSource = base;
    try {
      await Debug.startDebugRss(source, key: '关键词');
    } finally {
      Debug.cancelDebug(destroy: true);
    }
    expect(recorder.dump, contains('搜索URL为空'));
    // 上游这条用 state = -1（红色错误态），不是正常完成
    expect(recorder.logs.last.$1, -1, reason: recorder.dump);
  });
}
