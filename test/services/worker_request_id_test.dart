// worker 求值 requestId：防止超时任务的迟到 reply 串到下一次求值
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String p) => File(p).readAsStringSync();

  test('命令带 requestId，等待时按 id 过滤 reply', () {
    final src = read('lib/utils/js_engine/worker_js_evaluator.dart');
    expect(src.contains("'requestId': requestId"), isTrue);
    expect(src.contains('accept: (text) => _acceptReply(text, requestId)'), isTrue);
    final start = src.indexOf('bool _acceptReply(');
    final body = src.substring(start, start + 400);
    expect(body.contains("data['requestId']"), isTrue);
    expect(body.contains('return id == requestId'), isTrue);
  });

  test('worker 侧三处 reply 都回传 requestId', () {
    final src = read('lib/utils/js_engine/worker_js_evaluator.dart');
    final workerStart = src.indexOf('final requestId = message[\'requestId\']');
    final worker = src.substring(workerStart);
    // ensureRuntime 失败、求值成功、求值异常三条路径
    expect(RegExp(r"'requestId': requestId").allMatches(worker).length, 3);
  });

  test('waitReplyAsync 支持 accept 过滤并继续等待', () {
    final src = read('lib/utils/js_engine/isolate_gate.dart');
    final start = src.indexOf('Future<String?> waitReplyAsync(');
    final body = src.substring(start, start + 900);
    expect(body.contains('bool Function(String reply)? accept'), isTrue);
    expect(body.contains('accept == null || accept(reply)'), isTrue);
  });
}
