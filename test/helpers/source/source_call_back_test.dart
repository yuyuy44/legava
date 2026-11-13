import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/source/source_call_back.dart';

/// 书源事件监听回调 - 对应上游 model/SourceCallBack.kt
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  BookSource source({
    bool eventListener = false,
    String? callBackJs,
  }) =>
      BookSource(
        bookSourceUrl: 'https://a.com',
        bookSourceName: '测试源',
        eventListener: eventListener,
        ruleContent: ContentRule(content: 'p@text', callBackJs: callBackJs),
      );

  Book book() => Book(
    bookUrl: 'https://a.com/book/1',
    tocUrl: 'https://a.com/toc',
    origin: 'https://a.com',
    originName: '测试源',
    name: '测试书',
    author: '作者',
  );

  BookChapter chapter() => BookChapter(
    url: 'https://a.com/c/1',
    title: '第1章',
    index: 3,
    bookUrl: 'https://a.com/book/1',
  );

  setUp(SourceCallBack.resetForTest);

  group('事件常量', () {
    test('18 个常量名与上游逐字一致', () {
      expect(
        <String>{
          SourceCallBack.clickAuthor,
          SourceCallBack.longClickAuthor,
          SourceCallBack.clickBookName,
          SourceCallBack.longClickBookName,
          SourceCallBack.clickCustomButton,
          SourceCallBack.longClickCustomButton,
          SourceCallBack.clickShareBook,
          SourceCallBack.clickClearCache,
          SourceCallBack.clickCopyBookUrl,
          SourceCallBack.clickCopyTocUrl,
          SourceCallBack.clickCopyPlayUrl,
          SourceCallBack.clickBookLabel,
          SourceCallBack.longClickBookLabel,
          SourceCallBack.addBookShelf,
          SourceCallBack.delBookShelf,
          SourceCallBack.saveRead,
          SourceCallBack.startRead,
          SourceCallBack.endRead,
          SourceCallBack.startShelfRefresh,
          SourceCallBack.endShelfRefresh,
        }.length,
        20,
      );
      expect(SourceCallBack.clickCustomButton, 'clickCustomButton');
      expect(SourceCallBack.saveRead, 'saveRead');
      expect(SourceCallBack.endShelfRefresh, 'endShelfRefresh');
    });
  });

  group('启用守卫', () {
    test('eventListener 与 callBackJs 都齐才启用', () {
      expect(SourceCallBack.isEnabled(null), isFalse);
      expect(SourceCallBack.isEnabled(source()), isFalse);
      expect(
        SourceCallBack.isEnabled(source(eventListener: true)),
        isFalse,
      );
      expect(
        SourceCallBack.isEnabled(source(callBackJs: 'true')),
        isFalse,
      );
      expect(
        SourceCallBack.isEnabled(
          source(eventListener: true, callBackJs: 'true'),
        ),
        isTrue,
      );
      // 只有空白字符视为未配置
      expect(
        SourceCallBack.isEnabled(
          source(eventListener: true, callBackJs: '  '),
        ),
        isFalse,
      );
    });
  });

  group('真值判断', () {
    test('上游 isTrue 语义', () {
      expect(SourceCallBack.isTrue(null), isFalse);
      expect(SourceCallBack.isTrue(false), isFalse);
      expect(SourceCallBack.isTrue(0), isFalse);
      expect(SourceCallBack.isTrue(''), isFalse);
      expect(SourceCallBack.isTrue('false'), isFalse);
      expect(SourceCallBack.isTrue(true), isTrue);
      expect(SourceCallBack.isTrue(1), isTrue);
      expect(SourceCallBack.isTrue(' true '), isTrue);
      expect(SourceCallBack.isTrue('1'), isTrue);
      expect(SourceCallBack.isTrue('ok'), isTrue);
    });
  });

  group('bindings 注入', () {
    test('四个变量都注入，实体键名为 camelCase', () {
      final script = SourceCallBack.buildBindingsScript(
        event: SourceCallBack.saveRead,
        result: '123',
        book: book(),
        chapter: chapter(),
      );
      expect(script, contains('var event = "saveRead";'));
      expect(script, contains('var result = "123";'));
      // Book / BookChapter 的 toJson 是 snake_case，转成上游 GSON 的 camelCase
      expect(script, contains('bookUrl'));
      expect(script, contains('tocUrl'));
      expect(
        script.contains('chapterIndex') || script.contains('"index":3'),
        isTrue,
      );
      expect(script.contains('"index":3'), isTrue);
    });

    test('null 实体注入 null，customButtonKey 挂到 java', () {
      final script = SourceCallBack.buildBindingsScript(
        event: SourceCallBack.clickCustomButton,
        customButtonKey: '["k"]',
      );
      expect(script, contains('var result = null;'));
      expect(script, contains('var book = null;'));
      expect(script, contains('var chapter = null;'));
      expect(script, contains('java.customButtonKey'));
    });

    test('JSON 特殊字符转义（书名单引号/换行不破坏脚本）', () {
      final b = book()..name = "a'b\nc";
      final script = SourceCallBack.buildBindingsScript(
        event: 'x',
        book: b,
      );
      expect(script.contains('var book = '), isTrue);
      // jsonEncode 会把换行转成 \\n，脚本仍是单行合法 JS
      expect(script.split('var book = ').last.split('\n').first, contains('\\n'));
    });
  });

  group('自定义按钮去重', () {
    test('key 由 sourceKey/bookUrl/chapterIndex/bookType/event 组成', () {
      final key = SourceCallBack.customButtonKey(
        source: source(),
        book: book(),
        chapter: chapter(),
        bookType: 2,
        event: SourceCallBack.clickCustomButton,
      );
      final parts = jsonDecode(key) as List;
      expect(parts[0], 'https://a.com');
      expect(parts[1], 'https://a.com/book/1');
      expect(parts[2], 3);
      expect(parts[3], 2);
      expect(parts[4], 'clickCustomButton');
    });
  });

  group('三态语义', () {
    test('skipsDefaultAction 只有 defaultAction 为假', () {
      expect(SourceCallBackOutcome.handled.skipsDefaultAction, isTrue);
      expect(SourceCallBackOutcome.discarded.skipsDefaultAction, isTrue);
      expect(SourceCallBackOutcome.defaultAction.skipsDefaultAction, isFalse);
    });
  });

  group('真实执行（QuickJS evalJS）', () {
    test('clickBtn 返回真值时书源接管，默认动作不执行', () async {
      final s = source(
        eventListener: true,
        callBackJs: 'event === "clickShareBook" && result === "share-text"',
      );
      final outcome = await SourceCallBack.callBackBtn(
        event: SourceCallBack.clickShareBook,
        source: s,
        book: book(),
        result: 'share-text',
      );
      expect(outcome, SourceCallBackOutcome.handled);
    });

    test('脚本返回假值时交回默认动作', () async {
      final s = source(eventListener: true, callBackJs: 'false');
      final outcome = await SourceCallBack.callBackBtn(
        event: SourceCallBack.clickShareBook,
        source: s,
        book: book(),
      );
      expect(outcome, SourceCallBackOutcome.defaultAction);
    });

    test('未启用回调时走默认动作（上游会调 noCall）', () async {
      final outcome = await SourceCallBack.callBackBtn(
        event: SourceCallBack.clickShareBook,
        source: source(),
        book: book(),
      );
      expect(outcome, SourceCallBackOutcome.defaultAction);
    });

    test('脚本能读到 book/chapter 的 camelCase 字段', () async {
      final s = source(
        eventListener: true,
        callBackJs: 'book.bookUrl === "https://a.com/book/1" && '
            'chapter.index === 3',
      );
      final outcome = await SourceCallBack.callBackBtn(
        event: SourceCallBack.clickCustomButton,
        source: s,
        book: book(),
        chapter: chapter(),
      );
      expect(outcome, SourceCallBackOutcome.handled);
      // 去重表执行完必须清空
      expect(SourceCallBack.pendingCountForTest, 0);
    });

    test('自定义按钮请求执行后释放，重复调用不残留', () async {
      final s = source(eventListener: true, callBackJs: 'true');
      for (var i = 0; i < 3; i++) {
        await SourceCallBack.callBackBtn(
          event: SourceCallBack.clickCustomButton,
          source: s,
          book: book(),
        );
      }
      expect(SourceCallBack.pendingCountForTest, 0);
    });

    test('callBackSource 不要求 eventListener（对齐上游）', () async {
      // eventListener=false 但 callBackJs 非空：上游仍会执行
      final s = source(eventListener: false, callBackJs: 'true');
      await SourceCallBack.callBackSource(
        SourceCallBack.startShelfRefresh,
        s,
      );
      // 无异常即通过（该函数不返回结果）
    });

    test('脚本抛错时丢弃，不执行默认动作（上游 onFailure 不调 noCall）', () async {
      final s = source(eventListener: true, callBackJs: 'throw new Error("x")');
      final outcome = await SourceCallBack.callBackBtn(
        event: SourceCallBack.clickShareBook,
        source: s,
        book: book(),
      );
      expect(outcome, SourceCallBackOutcome.discarded);
      expect(outcome.skipsDefaultAction, isTrue);
    });

    test('已有半屏 WebView 处理同一 key 时丢弃请求', () async {
      final s = source(eventListener: true, callBackJs: 'true');
      final key = SourceCallBack.customButtonKey(
        source: s,
        book: book(),
        bookType: 0,
        event: SourceCallBack.clickCustomButton,
      );
      SourceCallBack.registerActiveCustomButton(key);
      expect(SourceCallBack.isCustomButtonHandled(key), isTrue);
      expect(SourceCallBack.activeCountForTest, 1);

      final outcome = await SourceCallBack.callBackBtn(
        event: SourceCallBack.clickCustomButton,
        source: s,
        book: book(),
      );
      expect(outcome, SourceCallBackOutcome.discarded);
      // 丢弃路径也要释放去重占位，否则后续点击永久失效
      expect(SourceCallBack.pendingCountForTest, 0);

      SourceCallBack.unregisterActiveCustomButton(key);
      expect(SourceCallBack.isCustomButtonHandled(key), isFalse);
      final afterClose = await SourceCallBack.callBackBtn(
        event: SourceCallBack.clickCustomButton,
        source: s,
        book: book(),
      );
      expect(afterClose, SourceCallBackOutcome.handled);
    });

    test('执行期间 currentCustomButtonKey 可注入 java，结束后恢复', () async {
      final s = source(
        eventListener: true,
        callBackJs: 'java.customButtonKey !== undefined',
      );
      expect(SourceCallBack.currentCustomButtonKey, isNull);
      final outcome = await SourceCallBack.callBackBtn(
        event: SourceCallBack.clickCustomButton,
        source: s,
        book: book(),
      );
      expect(outcome, SourceCallBackOutcome.handled);
      expect(SourceCallBack.currentCustomButtonKey, isNull);
    });
  });
}
