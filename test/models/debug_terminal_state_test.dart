import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/debug.dart';

import '../helpers/test_setup.dart';

/// 记录调试回调状态
class _Recorder implements Callback {
  final List<(int, String)> logs = [];

  @override
  void printLog(int state, String msg) {
    logs.add((state, msg));
  }

  String get dump => logs.map((e) => '${e.$1} ${e.$2}').join('\n');
}

/// 书源调试的「结束态」回归
///
/// 调试面板（BookSourceDebugViewModel.addLog）只在 state == -1 / 1000 时
/// 关闭加载动画。任何一条路径若用默认 state=1 收尾，都会表现为
/// 「日志已经打完，但进度条一直转」。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setupDllPath);

  test('发现页没有书籍时以 -1 收尾（进度条停止）', () async {
    // TestWidgetsFlutterBinding 会把 HttpClient 换成 400 桩，恢复真实实现
    HttpOverrides.global = null;

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response.headers.contentType = ContentType.html;
      request.response.write('<html><body><p>nothing here</p></body></html>');
      unawaited(request.response.close());
    });

    final source = BookSource(
      bookSourceUrl: 'http://127.0.0.1:${server.port}',
      bookSourceName: 'debug-terminal-test',
    );
    // 发现规则为空时按上游会 fallback 到搜索规则
    source.ruleSearch = SearchRule(
      bookList: '.book-list@li',
      name: 'text',
      author: 'text',
      bookUrl: 'href',
      coverUrl: 'img@src',
    );

    final recorder = _Recorder();
    Debug.callback = recorder;
    Debug.debugSource = source.bookSourceUrl;

    try {
      await Debug.startDebugBook(
        source,
        'kind::http://127.0.0.1:${server.port}/list',
      );
    } finally {
      Debug.cancelDebug(destroy: true);
      await server.close(force: true);
    }

    expect(recorder.logs, isNotEmpty, reason: '调试应至少产生一条日志');
    expect(
      recorder.logs.last.$1,
      -1,
      reason: '最后一条必须是结束态（-1/1000），实际日志：\n${recorder.dump}',
    );
  }, timeout: const Timeout(Duration(seconds: 60)));
}
