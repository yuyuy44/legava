import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/js_source/js_source_config.dart';
import 'package:legava/models/js_source/js_source_upsert.dart';
import 'package:legava/ui/association/import_book_source_view_model.dart';
import '../../helpers/test_setup.dart';

/// JS 单文件书源配置提取单测（对应上游 JsSourceConfig / JsSourceUpsert 行为）
///
/// 全部用例走真实 QuickJS 引擎执行，覆盖保存链路的核心校验。
void main() {
  // 初始化 Flutter binding 与 QuickJS native 库（Windows 需显式预加载）
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    setupDllPath();
  });

  group('JsSourceConfig.validatePayload', () {
    test('空与空白返回 empty', () {
      expect(JsSourceConfig.validatePayload(null), PayloadIssue.empty);
      expect(JsSourceConfig.validatePayload(''), PayloadIssue.empty);
      expect(JsSourceConfig.validatePayload('   \n '), PayloadIssue.empty);
    });

    test('正常载荷返回 null', () {
      expect(JsSourceConfig.validatePayload('var config = {};'), isNull);
    });

    test('超过 1MB 返回 tooLarge', () {
      final big = 'var a = "${'x' * (1024 * 1024 + 10)}";';
      expect(JsSourceConfig.validatePayload(big), PayloadIssue.tooLarge);
    });
  });

  group('JsSourceConfig.extract', () {
    test('最小合法书源：提取字段并剥离托管字段', () {
      const text = '''
var config = {
  bookSourceUrl: "https://a.com",
  bookSourceName: "测试源",
  bookSourceGroup: "分组",
  enabled: true,
  enabledExplore: false,
  bookSourceType: 0,
  ruleSearch: { bookList: "@css:.item" },
  mainJs: "should-be-stripped",
  exploreUrl: "",
};
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
''';
      final source = JsSourceConfig.extract(text);
      expect(source.bookSourceUrl, 'https://a.com');
      expect(source.bookSourceName, '测试源');
      expect(source.bookSourceGroup, '分组');
      expect(source.enabled, true);
      // 托管字段被剥离：规则回退为默认空规则
      expect(source.ruleSearch, isNull);
      expect(source.ruleContent, isNull);
      // 整段源码入库
      expect(source.mainJs, text);
    });

    test('旧版 source 属性兼容', () {
      const text = '''
var source = {
  bookSourceUrl: "https://legacy.com",
  bookSourceName: "旧版源",
};
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
''';
      final source = JsSourceConfig.extract(text);
      expect(source.bookSourceUrl, 'https://legacy.com');
      expect(source.bookSourceName, '旧版源');
    });

    test('缺少顶层 config 抛错', () {
      const text = 'function search() {}';
      expect(
        () => JsSourceConfig.extract(text),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('缺少顶层 config'),
          ),
        ),
      );
    });

    test('缺少必备函数抛错', () {
      const text = '''
var config = { bookSourceUrl: "https://a.com", bookSourceName: "缺函数" };
function search(key, page) { return []; }
''';
      expect(
        () => JsSourceConfig.extract(text),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('缺少必备函数 getChapters'),
          ),
        ),
      );
    });

    test('bookSourceUrl 为空抛错', () {
      const text = '''
var config = { bookSourceUrl: "", bookSourceName: "无名" };
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
''';
      expect(
        () => JsSourceConfig.extract(text),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('bookSourceUrl 不能为空'),
          ),
        ),
      );
    });

    test('声明 exploreUrl 缺少 explore 函数抛错', () {
      const text = '''
var config = {
  bookSourceUrl: "https://a.com",
  bookSourceName: "发现源",
  exploreUrl: "https://a.com/explore,{{page}}",
};
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
''';
      expect(
        () => JsSourceConfig.extract(text),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('explore'),
          ),
        ),
      );
    });

    test('loginUi 函数缺少 loginAction 抛错', () {
      const text = '''
var config = {
  bookSourceUrl: "https://a.com",
  bookSourceName: "登录源",
};
function loginUi() { return []; }
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
''';
      expect(
        () => JsSourceConfig.extract(text),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('loginAction'),
          ),
        ),
      );
    });

    test('段评函数需成对声明', () {
      const text = '''
var config = { bookSourceUrl: "https://a.com", bookSourceName: "段评源" };
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
function getReviewSummary(book, chapter) { return {}; }
''';
      expect(
        () => JsSourceConfig.extract(text),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('getReviewDetail'),
          ),
        ),
      );
    });

    test('段评函数成对时可通过 declaresReviewFunctions 识别', () {
      const text = '''
var config = { bookSourceUrl: "https://a.com", bookSourceName: "段评源" };
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
function getReviewSummary(book, chapter) { return {}; }
function getReviewDetail(book, chapter) { return {}; }
''';
      final source = JsSourceConfig.extract(text);
      // ruleReview 是托管字段被剥离；段评能力由函数声明决定（对应上游能力缓存）
      expect(source.ruleReview, isNull);
      expect(JsSourceConfig.declaresReviewFunctions(source.mainJs!), true);
      expect(JsSourceConfig.declaresReviewRepliesFunction(source.mainJs!), false);
    });

    test('未声明段评函数时 declaresReviewFunctions 为 false', () {
      const text = '''
var config = { bookSourceUrl: "https://a.com", bookSourceName: "普通源" };
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
''';
      final source = JsSourceConfig.extract(text);
      expect(JsSourceConfig.declaresReviewFunctions(source.mainJs!), false);
    });

    test('声明回复函数时可被识别', () {
      const text = '''
var config = { bookSourceUrl: "https://a.com", bookSourceName: "段评源" };
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
function getReviewSummary(book, chapter) { return {}; }
function getReviewDetail(book, chapter) { return {}; }
function getReviewReplies(book, chapter, data) { return []; }
''';
      final source = JsSourceConfig.extract(text);
      expect(
        JsSourceConfig.declaresReviewRepliesFunction(source.mainJs!),
        true,
      );
    });

    test('空源码的段评声明检测为 false', () {
      expect(JsSourceConfig.declaresReviewFunctions(''), false);
      expect(JsSourceConfig.declaresReviewRepliesFunction(''), false);
    });

    test('maxBatchSize 与 getContentBatch 需成对', () {
      const text = '''
var config = {
  bookSourceUrl: "https://a.com",
  bookSourceName: "批量源",
  maxBatchSize: 3,
};
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
''';
      expect(
        () => JsSourceConfig.extract(text),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('getContentBatch'),
          ),
        ),
      );
    });

    test('maxBatchSize 合法时回填 ruleContent', () {
      const text = '''
var config = {
  bookSourceUrl: "https://a.com",
  bookSourceName: "批量源",
  maxBatchSize: 3,
};
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
function getContentBatch(book, chapters) { return []; }
''';
      final source = JsSourceConfig.extract(text);
      expect(source.ruleContent, isNotNull);
      expect(source.ruleContent!.maxBatchSize, 3);
    });

    test('maxBatchSize 必须大于 1', () {
      const text = '''
var config = {
  bookSourceUrl: "https://a.com",
  bookSourceName: "批量源",
  maxBatchSize: 1,
};
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
function getContentBatch(book, chapters) { return []; }
''';
      expect(
        () => JsSourceConfig.extract(text),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('必须大于1'),
          ),
        ),
      );
    });

    test('文件书源必备函数为 search/getBookInfo', () {
      const text = '''
var config = {
  bookSourceUrl: "https://a.com",
  bookSourceName: "文件源",
  bookSourceType: 3,
};
function search(key, page) { return []; }
function getBookInfo(book) { return book; }
''';
      final source = JsSourceConfig.extract(text);
      expect(source.bookSourceType, 3);
      expect(source.mainJs, isNotNull);
    });

    test('exploreUrl 数组每项需 title', () {
      const text = '''
var config = {
  bookSourceUrl: "https://a.com",
  bookSourceName: "发现源",
  exploreUrl: [{ url: "https://a.com/x" }],
};
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
function explore(url, page) { return []; }
''';
      expect(
        () => JsSourceConfig.extract(text),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('exploreUrl 第 1 项缺少 title'),
          ),
        ),
      );
    });

    test('exploreUrl 数组合法时序列化入库', () {
      const text = '''
var config = {
  bookSourceUrl: "https://a.com",
  bookSourceName: "发现源",
  exploreUrl: [{ title: "热门", url: "https://a.com/x" }],
};
function search(key, page) { return []; }
function getChapters(book) { return []; }
function getContent(chapter) { return ""; }
function explore(url, page) { return []; }
''';
      final source = JsSourceConfig.extract(text);
      expect(source.exploreUrl, contains('热门'));
    });
  });

  group('JsSourceUpsert.prepareForSave', () {
    test('新书源（old 为 null）判定为有变更', () {
      final source = BookSource(bookSourceUrl: 'https://a.com');
      expect(JsSourceUpsert.prepareForSave(source, null, stamp: 1000), true);
      expect(source.lastUpdateTime, 1000);
    });

    test('内容一致判定为无变更并保留旧时间戳', () {
      final old = BookSource(
        bookSourceUrl: 'https://a.com',
        bookSourceName: '源',
        lastUpdateTime: 500,
        mainJs: 'var config = {};',
      );
      final source = BookSource(
        bookSourceUrl: 'https://a.com',
        bookSourceName: '源',
        lastUpdateTime: 0,
        mainJs: 'var config = {};',
      );
      expect(JsSourceUpsert.prepareForSave(source, old, stamp: 999), false);
      expect(source.lastUpdateTime, 500);
    });

    test('preserveUserState 保留启用状态与排序', () {
      final old = BookSource(
        bookSourceUrl: 'https://a.com',
        enabled: false,
        enabledExplore: false,
        customOrder: 7,
        weight: 9,
        bookSourceGroup: '旧分组',
      );
      final source = BookSource(
        bookSourceUrl: 'https://a.com',
        enabled: true,
        enabledExplore: true,
        customOrder: 0,
        weight: 0,
      );
      JsSourceUpsert.preserveUserState(source, old);
      expect(source.enabled, false);
      expect(source.enabledExplore, false);
      expect(source.customOrder, 7);
      expect(source.weight, 9);
      // 新书源分组为空时继承旧分组
      expect(source.bookSourceGroup, '旧分组');
    });

    test('hasTargetConflict 仅在改名且目标存在时为真', () {
      final opened = BookSource(bookSourceUrl: 'https://old.com');
      final target = BookSource(bookSourceUrl: 'https://new.com');
      expect(
        JsSourceUpsert.hasTargetConflict(opened, target, 'https://new.com'),
        true,
      );
      expect(
        JsSourceUpsert.hasTargetConflict(opened, null, 'https://new.com'),
        false,
      );
      expect(
        JsSourceUpsert.hasTargetConflict(opened, target, 'https://old.com'),
        false,
      );
    });
  });

  group('ImportBookSourceViewModel.isJsSourceContent', () {
    test('JS 书源内容识别为 true', () {
      const js = '''
var config = { bookSourceUrl: "https://a.com", bookSourceName: "x" };
function search(key, page) { return []; }
''';
      expect(ImportBookSourceViewModel.isJsSourceContent(js), true);
    });

    test('JSON 书源内容识别为 false', () {
      const json = '{"bookSourceUrl":"https://a.com","bookSourceName":"x"}';
      expect(ImportBookSourceViewModel.isJsSourceContent(json), false);
    });

    test('JSON 数组内容识别为 false', () {
      const json = '[{"bookSourceUrl":"https://a.com"}]';
      expect(ImportBookSourceViewModel.isJsSourceContent(json), false);
    });

    test('空内容识别为 false', () {
      expect(ImportBookSourceViewModel.isJsSourceContent(''), false);
      expect(ImportBookSourceViewModel.isJsSourceContent('   '), false);
    });

    test('普通网址识别为 false', () {
      expect(
        ImportBookSourceViewModel.isJsSourceContent(
          'https://example.com/source.json',
        ),
        false,
      );
    });

    test('只有函数没有 config 识别为 false', () {
      const js = 'function hello() { return 1; }';
      expect(ImportBookSourceViewModel.isJsSourceContent(js), false);
    });

    test('只有 config 没有函数识别为 false', () {
      const js = 'var config = { a: 1 };';
      expect(ImportBookSourceViewModel.isJsSourceContent(js), false);
    });

    test('旧版 source 属性也识别为 true', () {
      const js = '''
var source = { bookSourceUrl: "https://a.com" };
function search(key, page) { return []; }
''';
      expect(ImportBookSourceViewModel.isJsSourceContent(js), true);
    });
  });
}
