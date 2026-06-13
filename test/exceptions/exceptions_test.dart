import 'package:test/test.dart';
import 'package:legado_flutter/exceptions/no_stack_trace_exception.dart';
import 'package:legado_flutter/exceptions/toc_empty_exception.dart';
import 'package:legado_flutter/exceptions/regex_timeout_exception.dart';
import 'package:legado_flutter/exceptions/no_books_dir_exception.dart';
import 'package:legado_flutter/exceptions/invalid_books_dir_exception.dart';
import 'package:legado_flutter/exceptions/empty_file_exception.dart';
import 'package:legado_flutter/exceptions/content_empty_exception.dart';
import 'package:legado_flutter/exceptions/concurrent_exception.dart';

void main() {
  group('NoStackTraceException', () {
    test('default message is empty', () {
      const ex = NoStackTraceException();
      expect(ex.message, '');
    });

    test('custom message', () {
      const ex = NoStackTraceException('custom error');
      expect(ex.message, 'custom error');
    });

    test('toString with empty message returns runtimeType', () {
      const ex = NoStackTraceException();
      expect(ex.toString(), 'NoStackTraceException');
    });

    test('toString with message returns runtimeType: message', () {
      const ex = NoStackTraceException('test error');
      expect(ex.toString(), 'NoStackTraceException: test error');
    });

    test('implements Exception', () {
      expect(NoStackTraceException(), isA<Exception>());
    });
  });

  group('TocEmptyException', () {
    test('default message', () {
      const ex = TocEmptyException();
      expect(ex.message, '章节目录为空');
    });

    test('custom message', () {
      const ex = TocEmptyException('自定义目录为空');
      expect(ex.message, '自定义目录为空');
    });

    test('extends NoStackTraceException', () {
      expect(TocEmptyException(), isA<NoStackTraceException>());
    });

    test('toString with default message', () {
      const ex = TocEmptyException();
      expect(ex.toString(), 'TocEmptyException: 章节目录为空');
    });

    test('can be caught as NoStackTraceException', () {
      try {
        throw TocEmptyException();
      } on NoStackTraceException catch (e) {
        expect(e, isA<TocEmptyException>());
      }
    });
  });

  group('RegexTimeoutException', () {
    test('default message', () {
      const ex = RegexTimeoutException();
      expect(ex.message, '正则表达式执行超时');
    });

    test('custom message', () {
      const ex = RegexTimeoutException('pattern timeout');
      expect(ex.message, 'pattern timeout');
    });

    test('extends NoStackTraceException', () {
      expect(RegexTimeoutException(), isA<NoStackTraceException>());
    });

    test('toString with default message', () {
      const ex = RegexTimeoutException();
      expect(ex.toString(), 'RegexTimeoutException: 正则表达式执行超时');
    });
  });

  group('NoBooksDirException', () {
    test('default message', () {
      const ex = NoBooksDirException();
      expect(ex.message, '未配置书籍存储目录');
    });

    test('custom message', () {
      const ex = NoBooksDirException('no dir');
      expect(ex.message, 'no dir');
    });

    test('extends NoStackTraceException', () {
      expect(NoBooksDirException(), isA<NoStackTraceException>());
    });
  });

  group('InvalidBooksDirException', () {
    test('default message', () {
      const ex = InvalidBooksDirException();
      expect(ex.message, '书籍目录路径无效');
    });

    test('custom message', () {
      const ex = InvalidBooksDirException('bad path');
      expect(ex.message, 'bad path');
    });

    test('extends NoStackTraceException', () {
      expect(InvalidBooksDirException(), isA<NoStackTraceException>());
    });
  });

  group('EmptyFileException', () {
    test('default message', () {
      const ex = EmptyFileException();
      expect(ex.message, '文件内容为空');
    });

    test('custom message', () {
      const ex = EmptyFileException('empty');
      expect(ex.message, 'empty');
    });

    test('extends NoStackTraceException', () {
      expect(EmptyFileException(), isA<NoStackTraceException>());
    });
  });

  group('ContentEmptyException', () {
    test('default message', () {
      const ex = ContentEmptyException();
      expect(ex.message, '章节内容为空');
    });

    test('custom message', () {
      const ex = ContentEmptyException('no content');
      expect(ex.message, 'no content');
    });

    test('extends NoStackTraceException', () {
      expect(ContentEmptyException(), isA<NoStackTraceException>());
    });
  });

  group('ConcurrentException', () {
    test('stores message and waitTime', () {
      const ex = ConcurrentException('rate limited', 5000);
      expect(ex.message, 'rate limited');
      expect(ex.waitTime, 5000);
    });

    test('extends NoStackTraceException', () {
      expect(ConcurrentException('test', 100), isA<NoStackTraceException>());
    });

    test('toString includes waitTime', () {
      const ex = ConcurrentException('rate limited', 3000);
      expect(ex.toString(), 'ConcurrentException: rate limited (waitTime: 3000ms)');
    });

    test('zero waitTime', () {
      const ex = ConcurrentException('no wait', 0);
      expect(ex.waitTime, 0);
      expect(ex.toString(), contains('waitTime: 0ms'));
    });
  });
}
