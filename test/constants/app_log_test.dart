import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/app_log.dart';

/// 对应上游 AppLog.exportText：最旧在前、每条带完整时间戳、堆栈 4 空格缩进。
void main() {
  LogEntry entry(
    String message, {
    Object? error,
    int minutes = 0,
  }) => LogEntry(
    timestamp: DateTime(2026, 10, 16, 12, 0, minutes),
    message: message,
    error: error,
  );

  test('顺序为最旧在前（与内存列表相反）', () {
    final text = AppLog.exportText([
      entry('第二条', minutes: 1),
      entry('第一条', minutes: 0),
    ]);
    final firstIndex = text.indexOf('第一条');
    final secondIndex = text.indexOf('第二条');
    expect(firstIndex, greaterThanOrEqualTo(0));
    expect(secondIndex, greaterThan(firstIndex));
  });

  test('每条带完整时间戳与消息', () {
    final text = AppLog.exportText([entry('hello')]);
    expect(text, startsWith('2026-10-16 12:00:00.000 hello'));
  });

  test('堆栈以 4 空格缩进追加在消息后', () {
    final text = AppLog.exportText([
      entry('boom', error: Exception('x')),
    ]);
    expect(text, contains('boom\n'));
    expect(text, contains(RegExp(r'\n {4}Exception: x')));
  });

  test('空列表返回空串', () {
    expect(AppLog.exportText(const []), '');
  });
}
