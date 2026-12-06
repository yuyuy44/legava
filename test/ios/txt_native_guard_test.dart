// iOS 拖入 txt native 防护：目录净化引擎复用 + 编码探测截断
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('TXT目录净化脚本复用单一引擎，不逐章创建runtime', () {
    final src = File('lib/models/local_book/text_file.dart').readAsStringSync();
    expect(src.contains('static JsEngineManager? _tocTitleManager'), isTrue);
    expect(
      src.contains('_tocTitleManager ??= JsEngineManager.createSync()'),
      isTrue,
    );
    // 不再有 finally dispose（逐章创建/销毁已移除）
    final start = src.indexOf('String _replaceTocTitle(');
    final body = src.substring(start, start + 1600);
    expect(body.contains('manager.dispose()'), isFalse);
  });

  test('编码探测只传8KB给Rust FFI', () {
    final src = File('lib/utils/encoding_detect.dart').readAsStringSync();
    expect(src.contains('8192'), isTrue);
    expect(src.contains('Uint8List.sublistView(bytes, 0, 8192)'), isTrue);
  });

  test('worker空闲时降频轮询，避免iOS wakeups超限', () {
    final src = File('lib/utils/js_engine/worker_js_evaluator.dart')
        .readAsStringSync();
    expect(src.contains('const idlePoll = Duration(milliseconds: 25)'), isTrue);
    expect(src.contains('if (++idleTicks > 20) setInterval(idlePoll)'), isTrue);
    expect(src.contains('setInterval(fastPoll)'), isTrue);
  });
}
