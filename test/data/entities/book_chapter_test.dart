import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/helpers/rule_big_data_help.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  RuleBigDataHelp.enableMemoryStorage();
  group('BookChapter', () {
    test('default constructor values', () {
      final chapter = BookChapter();
      expect(chapter.url, '');
      expect(chapter.bookUrl, '');
      expect(chapter.title, '');
      expect(chapter.isVolume, false);
      expect(chapter.baseUrl, '');
      expect(chapter.index, 0);
      expect(chapter.isVip, false);
      expect(chapter.isPay, false);
      expect(chapter.resourceUrl, isNull);
      expect(chapter.tag, isNull);
      expect(chapter.wordCount, isNull);
      expect(chapter.start, isNull);
      expect(chapter.end, isNull);
      expect(chapter.variable, isNull);
      expect(chapter.startFragmentId, isNull);
      expect(chapter.endFragmentId, isNull);
      expect(chapter.titleMD5, isNull);
    });

    test('custom constructor values', () {
      final chapter = BookChapter(
        url: 'https://example.com/chapter1',
        bookUrl: 'https://example.com/book1',
        title: '第一章 开始',
        isVolume: true,
        baseUrl: 'https://example.com',
        index: 5,
        isVip: true,
        isPay: true,
        resourceUrl: 'https://example.com/resource',
        tag: 'tag1',
        wordCount: '3000',
        start: 100,
        end: 500,
        variable: '{"key":"value"}',
        startFragmentId: 'frag1',
        endFragmentId: 'frag2',
        titleMD5: 'abc123',
      );
      expect(chapter.url, 'https://example.com/chapter1');
      expect(chapter.bookUrl, 'https://example.com/book1');
      expect(chapter.title, '第一章 开始');
      expect(chapter.isVolume, true);
      expect(chapter.index, 5);
      expect(chapter.isVip, true);
      expect(chapter.isPay, true);
      expect(chapter.resourceUrl, 'https://example.com/resource');
      expect(chapter.wordCount, '3000');
      expect(chapter.start, 100);
      expect(chapter.end, 500);
      expect(chapter.variable, '{"key":"value"}');
    });

    test('variableMap with valid JSON', () {
      final chapter = BookChapter(variable: '{"key1":"value1","key2":"value2"}');
      final map = chapter.variableMap;
      expect(map, {'key1': 'value1', 'key2': 'value2'});
    });

    test('variableMap with null variable', () {
      final chapter = BookChapter();
      expect(chapter.variableMap, {});
    });

    test('variableMap with empty variable', () {
      final chapter = BookChapter(variable: '');
      expect(chapter.variableMap, {});
    });

    test('variableMap with invalid JSON', () {
      final chapter = BookChapter(variable: 'not json');
      expect(chapter.variableMap, {});
    });

    test('putVariable adds new key', () {
      final chapter = BookChapter();
      final existed = chapter.putVariable('key1', 'value1');
      expect(existed, false);
      expect(chapter.getVariable('key1'), 'value1');
    });

    test('putVariable updates existing key returns true', () {
      final chapter = BookChapter(variable: '{"key1":"old"}');
      final existed = chapter.putVariable('key1', 'new');
      expect(existed, true);
      expect(chapter.getVariable('key1'), 'new');
    });

    test('putVariable with null value removes key', () {
      final chapter = BookChapter(variable: '{"key1":"value1"}');
      chapter.putVariable('key1', null);
      expect(chapter.getVariable('key1'), '');
    });

    test('putVariable with empty value removes key', () {
      final chapter = BookChapter(variable: '{"key1":"value1"}');
      chapter.putVariable('key1', '');
      expect(chapter.getVariable('key1'), '');
    });

    test('getDisplayTitle removes \\r\\n', () {
      final chapter = BookChapter(title: '第\r\n一\r\n章');
      final display = chapter.getDisplayTitle(
        useReplace: false,
        chineseConvert: false,
      );
      expect(display, '第一章');
    });

    test('getDisplayTitle without replace rules', () {
      final chapter = BookChapter(title: '第一章 开始');
      final display = chapter.getDisplayTitle(
        useReplace: false,
        chineseConvert: false,
      );
      expect(display, '第一章 开始');
    });

    test('getAbsoluteURL with relative URL', () {
      final chapter = BookChapter(
        url: '/chapter1.html',
        baseUrl: 'https://example.com',
      );
      final absUrl = chapter.getAbsoluteURL();
      expect(absUrl, 'https://example.com/chapter1.html');
    });

    test('getAbsoluteURL with absolute URL', () {
      final chapter = BookChapter(
        url: 'https://other.com/chapter1.html',
        baseUrl: 'https://example.com',
      );
      final absUrl = chapter.getAbsoluteURL();
      expect(absUrl, 'https://other.com/chapter1.html');
    });

    test('getAbsoluteURL with volume and url starts with title', () {
      final chapter = BookChapter(
        url: '卷名',
        title: '卷名',
        isVolume: true,
        baseUrl: 'https://example.com',
      );
      final absUrl = chapter.getAbsoluteURL();
      expect(absUrl, 'https://example.com');
    });

    test('primaryStr returns bookUrl + url', () {
      final chapter = BookChapter(
        bookUrl: 'https://example.com/book1',
        url: 'https://example.com/chapter1',
      );
      expect(chapter.primaryStr(), 'https://example.com/book1https://example.com/chapter1');
    });

    test('ensureTitleMD5Init generates MD5', () {
      final chapter = BookChapter(title: '测试标题');
      expect(chapter.titleMD5, isNull);
      chapter.ensureTitleMD5Init();
      expect(chapter.titleMD5, isNotNull);
      expect(chapter.titleMD5, isNotEmpty);
    });

    test('ensureTitleMD5Init does not overwrite existing', () {
      final chapter = BookChapter(title: '测试标题', titleMD5: 'existing');
      chapter.ensureTitleMD5Init();
      expect(chapter.titleMD5, 'existing');
    });

    test('getFileName returns formatted name', () {
      final chapter = BookChapter(index: 5, title: '测试');
      final fileName = chapter.getFileName();
      expect(fileName, contains('00005-'));
      expect(fileName, endsWith('.nb'));
    });

    test('getFileName with custom suffix', () {
      final chapter = BookChapter(index: 3, title: '测试');
      final fileName = chapter.getFileName(suffix: 'txt');
      expect(fileName, endsWith('.txt'));
    });

    test('getFontName returns formatted name', () {
      final chapter = BookChapter(index: 10, title: '测试');
      final fontName = chapter.getFontName();
      expect(fontName, contains('00010-'));
      expect(fontName, endsWith('.ttf'));
    });

    test('equality based on url', () {
      final chapter1 = BookChapter(url: 'https://example.com/ch1');
      final chapter2 = BookChapter(url: 'https://example.com/ch1', title: 'different');
      final chapter3 = BookChapter(url: 'https://example.com/ch2');
      expect(chapter1 == chapter2, true);
      expect(chapter1 == chapter3, false);
    });

    test('copyWith preserves values', () {
      final chapter = BookChapter(
        url: 'https://example.com/ch1',
        title: '第一章',
        index: 1,
      );
      final copied = chapter.copyWith(title: '第二章');
      expect(copied.url, 'https://example.com/ch1');
      expect(copied.title, '第二章');
      expect(copied.index, 1);
    });

    test('toJson fromJson round-trip', () {
      final chapter = BookChapter(
        url: 'https://example.com/ch1',
        bookUrl: 'https://example.com/book1',
        title: '第一章',
        index: 1,
        isVip: true,
        variable: '{"key":"value"}',
      );
      final json = chapter.toJson();
      final restored = BookChapter.fromJson(json);
      expect(restored.url, chapter.url);
      expect(restored.bookUrl, chapter.bookUrl);
      expect(restored.title, chapter.title);
      expect(restored.index, chapter.index);
      expect(restored.isVip, chapter.isVip);
      expect(restored.variable, chapter.variable);
    });
  });
}
