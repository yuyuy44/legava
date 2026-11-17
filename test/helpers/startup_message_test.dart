import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/startup_message.dart';

void main() {
  group('JSON 格式', () {
    test('show=true 带 id：弹窗并保留 id 用于去重', () {
      final m = parseStartupMessage(
        '{"show":true,"id":"2026-11-17","content":"## 公告\\n正文"}',
      );
      expect(m.shouldShow, isTrue);
      expect(m.content, '## 公告\n正文');
      expect(m.id, '2026-11-17');
    });

    test('show=false 时不弹，内容也不返回', () {
      final m = parseStartupMessage(
        '{"show":false,"id":"x","content":"不要弹"}',
      );
      expect(m.shouldShow, isFalse);
      expect(m.content, isEmpty);
      expect(m.id, 'x');
    });

    test('show 缺省为 true；content 为空等同不弹', () {
      expect(parseStartupMessage('{"content":"正文"}').shouldShow, isTrue);
      expect(parseStartupMessage('{"id":"x"}').shouldShow, isFalse);
      expect(parseStartupMessage('{"content":""}').shouldShow, isFalse);
    });

    test('id 缺省或空串按不去重处理', () {
      expect(parseStartupMessage('{"content":"正文"}').id, isNull);
      expect(parseStartupMessage('{"id":"  ","content":"正文"}').id, isNull);
    });
  });

  group('纯 Markdown 格式', () {
    test('非空即弹、不去重', () {
      final m = parseStartupMessage('## 公告\n正文');
      expect(m.shouldShow, isTrue);
      expect(m.content, '## 公告\n正文');
      expect(m.id, isNull);
    });

    test('空白内容不弹', () {
      expect(parseStartupMessage('  \n ').shouldShow, isFalse);
    });
  });

  group('异常内容保护', () {
    test('服务端错误页 HTML 不弹', () {
      expect(parseStartupMessage('<html><body>502</body></html>').shouldShow, isFalse);
    });

    test('JSON 里 content 是 HTML 也不弹', () {
      final m = parseStartupMessage(
        '{"show":true,"content":"<html><body>error</body></html>"}',
      );
      expect(m.shouldShow, isFalse);
    });
  });
}
