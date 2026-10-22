import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/rule/toc_rule.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/models/debug.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_setup.dart';

class _Recorder implements Callback {
  final List<(int, String)> logs = [];

  @override
  void printLog(int state, String msg) {
    logs.add((state, msg));
  }

  String get dump => logs.map((e) => '${e.$1} ${e.$2}').join('\n');
}

/// 书源解析全链路（发现 → 详情 → 目录 → 正文）
///
/// 用本地 HTTP 服务模拟一个结构完整的站点，验证：
/// - AnalyzeUrl 的请求与 charset/header 处理；
/// - 列表规则 → BookList → 详情规则 → 目录规则 → 正文规则；
/// - 调试日志与结束态（1000）。
///
/// 这条链路一旦哪一步回归，日志里会缺对应阶段的输出，比单点单测更容易定位。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    setupDllPath();
    // 章节解析会读 AppConfig（净化开关 / 简繁转换 / 字数统计），
    // 未初始化会直接抛 StateError；测试里用内存版 SharedPreferences。
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  test('发现→详情→目录→正文 全链路可用', () async {
    // TestWidgetsFlutterBinding 会把 HttpClient 换成 400 桩，恢复真实实现
    HttpOverrides.global = null;

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final base = 'http://127.0.0.1:${server.port}';
    final requested = <String>[];

    server.listen((request) async {
      final path = request.uri.path;
      requested.add(path);
      request.response.headers.contentType = ContentType.html;
      switch (path) {
        case '/list':
          request.response.write('''
<html><body>
<ul class="book-list">
  <li class="item"><h2>书名一</h2><span class="author">作者一</span>
    <a href="/book/1">详情</a></li>
  <li class="item"><h2>书名二</h2><span class="author">作者二</span>
    <a href="/book/2">详情</a></li>
</ul>
</body></html>''');
        case '/book/1':
          request.response.write('''
<html><body>
<div class="info"><h1>书名一</h1><span class="author">作者一</span></div>
<ul class="toc">
  <li><a href="/book/1/1.html">第1章</a></li>
  <li><a href="/book/1/2.html">第2章</a></li>
</ul>
</body></html>''');
        case '/book/1/1.html':
          request.response.write(
            '<html><body><div class="content">正文内容一</div></body></html>',
          );
        default:
          request.response.statusCode = 404;
          request.response.write('<html><body>404</body></html>');
      }
      await request.response.close();
    });

    final source = BookSource(
      bookSourceUrl: base,
      bookSourceName: 'full-chain-test',
    );
    source.ruleExplore = ExploreRule(
      bookList: '.book-list@li',
      name: 'h2@text',
      author: '.author@text',
      bookUrl: 'a@href',
    );
    source.ruleSearch = SearchRule(
      bookList: '.book-list@li',
      name: 'h2@text',
      author: '.author@text',
      bookUrl: 'a@href',
    );
    source.ruleBookInfo = BookInfoRule(
      name: '.info@h1@text',
      author: '.info@.author@text',
    );
    source.ruleToc = const TocRule(
      chapterList: '.toc@li',
      chapterName: 'a@text',
      chapterUrl: 'a@href',
    );
    source.ruleContent = ContentRule(content: '.content@text');

    final recorder = _Recorder();
    Debug.callback = recorder;
    Debug.debugSource = source.bookSourceUrl;

    try {
      await Debug.startDebugBook(source, 'kind::$base/list');
    } finally {
      Debug.cancelDebug(destroy: true);
      await server.close(force: true);
    }

    final dump = recorder.dump;
    expect(requested, contains('/list'));
    expect(requested, contains('/book/1'));
    expect(requested, contains('/book/1/1.html'));

    expect(dump, contains('书名一'), reason: '列表书名未解析：\n$dump');
    expect(dump, contains('作者一'), reason: '列表作者未解析：\n$dump');
    expect(dump, contains('找到 2 本书'), reason: '列表条数不对：\n$dump');
    expect(dump, contains('找到 2 章'), reason: '目录条数不对：\n$dump');
    expect(dump, contains('正文内容一'), reason: '正文未解析：\n$dump');
    expect(recorder.logs.last.$1, 1000, reason: '全链路成功应以 1000 收尾：\n$dump');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
