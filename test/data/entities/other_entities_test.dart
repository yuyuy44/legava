import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/bookmark.dart';
import 'package:legava/data/entities/cookie.dart';
import 'package:legava/data/entities/dict_rule.dart';
import 'package:legava/data/entities/http_tts.dart';
import 'package:legava/data/entities/txt_toc_rule.dart';
import 'package:legava/data/entities/read_record.dart';
import 'package:legava/data/entities/rss_star.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/data/entities/search_keyword.dart';
import 'package:legava/data/entities/server.dart';
import 'package:legava/data/entities/rule_sub.dart';
import 'package:legava/data/entities/cache.dart';
import 'package:legava/data/entities/keyboard_assist.dart';
import 'package:legava/data/entities/book_source_part.dart';
import 'package:legava/data/entities/book_progress.dart';
import 'package:legava/data/entities/book_chapter_review.dart';
import 'package:legava/data/entities/read_record_show.dart';
import 'package:legava/helpers/rule_big_data_help.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  RuleBigDataHelp.enableMemoryStorage();
  group('Bookmark', () {
    test('default values', () {
      final bm = Bookmark();
      expect(bm.bookName, '');
      expect(bm.bookAuthor, '');
      expect(bm.chapterIndex, 0);
      expect(bm.chapterPos, 0);
      expect(bm.chapterName, '');
      expect(bm.bookText, '');
      expect(bm.content, '');
    });

    test('custom values', () {
      final bm = Bookmark(
        time: 1000,
        bookName: '书名',
        bookAuthor: '作者',
        chapterIndex: 5,
        chapterPos: 100,
        chapterName: '第五章',
        bookText: '内容',
        content: '笔记',
      );
      expect(bm.time, 1000);
      expect(bm.bookName, '书名');
      expect(bm.chapterIndex, 5);
    });

    test('equality based on time', () {
      final bm1 = Bookmark(time: 1000);
      final bm2 = Bookmark(time: 1000, bookName: 'different');
      final bm3 = Bookmark(time: 2000);
      expect(bm1 == bm2, true);
      expect(bm1 == bm3, false);
    });

    test('copyWith', () {
      final bm = Bookmark(time: 1000, bookName: '书名');
      final copied = bm.copyWith(bookName: '新书名');
      expect(copied.time, 1000);
      expect(copied.bookName, '新书名');
    });

    test('toJson fromJson round-trip', () {
      final bm = Bookmark(time: 1000, bookName: '书名', chapterIndex: 3);
      final json = bm.toJson();
      final restored = Bookmark.fromJson(json);
      expect(restored.bookName, bm.bookName);
      expect(restored.chapterIndex, bm.chapterIndex);
    });
  });

  group('Cookie', () {
    test('default values', () {
      final cookie = Cookie();
      expect(cookie.url, '');
      expect(cookie.cookie, '');
    });

    test('custom values', () {
      final cookie = Cookie(url: 'https://example.com', cookie: 'key=value');
      expect(cookie.url, 'https://example.com');
      expect(cookie.cookie, 'key=value');
    });

    test('equality based on url', () {
      final c1 = Cookie(url: 'https://example.com');
      final c2 = Cookie(url: 'https://example.com', cookie: 'different');
      final c3 = Cookie(url: 'https://other.com');
      expect(c1 == c2, true);
      expect(c1 == c3, false);
    });

    test('copyWith', () {
      final cookie = Cookie(url: 'https://example.com', cookie: 'old');
      final copied = cookie.copyWith(cookie: 'new');
      expect(copied.url, 'https://example.com');
      expect(copied.cookie, 'new');
    });
  });

  group('DictRule', () {
    test('default values', () {
      final rule = DictRule();
      expect(rule.name, '');
      expect(rule.urlRule, '');
      expect(rule.showRule, '');
      expect(rule.enabled, true);
      expect(rule.sortNumber, 0);
    });

    test('equality based on name', () {
      final r1 = DictRule(name: '测试');
      final r2 = DictRule(name: '测试', urlRule: 'different');
      final r3 = DictRule(name: '其他');
      expect(r1 == r2, true);
      expect(r1 == r3, false);
    });

    test('copyWith', () {
      final rule = DictRule(name: '测试', urlRule: 'url');
      final copied = rule.copyWith(urlRule: 'new_url');
      expect(copied.name, '测试');
      expect(copied.urlRule, 'new_url');
    });

    test('toJson fromJson round-trip', () {
      final rule = DictRule(name: '测试', urlRule: 'url', enabled: false);
      final json = rule.toJson();
      final restored = DictRule.fromJson(json);
      expect(restored.name, rule.name);
      expect(restored.urlRule, rule.urlRule);
      expect(restored.enabled, rule.enabled);
    });
  });

  group('HttpTTS', () {
    test('default values', () {
      final tts = HttpTTS(id: 1);
      expect(tts.id, 1);
      expect(tts.name, '');
      expect(tts.url, '');
      expect(tts.enabledCookieJar, false);
    });

    test('getTag returns name', () {
      final tts = HttpTTS(id: 1, name: '测试TTS');
      expect(tts.getTag(), '测试TTS');
    });

    test('getKey returns httpTTS:id', () {
      final tts = HttpTTS(id: 42);
      expect(tts.getKey(), 'httpTTS:42');
    });

    test('equality based on id', () {
      final tts1 = HttpTTS(id: 1);
      final tts2 = HttpTTS(id: 1, name: 'different');
      final tts3 = HttpTTS(id: 2);
      expect(tts1 == tts2, true);
      expect(tts1 == tts3, false);
    });

    test('copyWith', () {
      final tts = HttpTTS(id: 1, name: '测试');
      final copied = tts.copyWith(name: '新名称');
      expect(copied.id, 1);
      expect(copied.name, '新名称');
    });
  });

  group('TxtTocRule', () {
    test('default values', () {
      final rule = TxtTocRule(id: 1);
      expect(rule.id, 1);
      expect(rule.name, '');
      expect(rule.rule, '');
      expect(rule.example, isNull);
      expect(rule.serialNumber, -1);
      expect(rule.enable, true);
    });

    test('equality based on id', () {
      final r1 = TxtTocRule(id: 1);
      final r2 = TxtTocRule(id: 1, name: 'different');
      final r3 = TxtTocRule(id: 2);
      expect(r1 == r2, true);
      expect(r1 == r3, false);
    });

    test('copyWith', () {
      final rule = TxtTocRule(id: 1, name: '测试', rule: r'\d+');
      final copied = rule.copyWith(name: '新名称');
      expect(copied.id, 1);
      expect(copied.name, '新名称');
      expect(copied.rule, r'\d+');
    });
  });

  group('ReadRecord', () {
    test('default values', () {
      final record = ReadRecord();
      expect(record.deviceId, '');
      expect(record.bookName, '');
      expect(record.readTime, 0);
    });

    test('equality based on deviceId and bookName', () {
      final r1 = ReadRecord(deviceId: 'dev1', bookName: '书名');
      final r2 = ReadRecord(deviceId: 'dev1', bookName: '书名', readTime: 100);
      final r3 = ReadRecord(deviceId: 'dev2', bookName: '书名');
      expect(r1 == r2, true);
      expect(r1 == r3, false);
    });

    test('copyWith', () {
      final record = ReadRecord(deviceId: 'dev1', bookName: '书名');
      final copied = record.copyWith(readTime: 500);
      expect(copied.deviceId, 'dev1');
      expect(copied.readTime, 500);
    });
  });

  group('RssStar', () {
    test('default values', () {
      final star = RssStar();
      expect(star.origin, '');
      expect(star.sort, '');
      expect(star.title, '');
      expect(star.starTime, 0);
      expect(star.link, '');
      expect(star.group, '默认分组');
    });

    test('variableMap with valid JSON', () {
      final star = RssStar(variable: '{"key":"value"}');
      expect(star.variableMap, {'key': 'value'});
    });

    test('variableMap with null variable', () {
      final star = RssStar();
      expect(star.variableMap, {});
    });

    test('toRssArticle conversion', () {
      final star = RssStar(
        origin: 'https://source.com',
        title: '文章标题',
        link: 'https://example.com/article',
        description: '描述',
        group: '新闻',
      );
      final article = star.toRssArticle();
      expect(article, isA<RssArticle>());
      expect(article.origin, 'https://source.com');
      expect(article.title, '文章标题');
      expect(article.link, 'https://example.com/article');
      expect(article.description, '描述');
      expect(article.group, '新闻');
    });

    test('equality based on origin and link', () {
      final s1 = RssStar(origin: 'src1', link: 'link1');
      final s2 = RssStar(origin: 'src1', link: 'link1', title: 'different');
      final s3 = RssStar(origin: 'src2', link: 'link1');
      expect(s1 == s2, true);
      expect(s1 == s3, false);
    });

    test('copyWith', () {
      final star = RssStar(origin: 'src', title: '标题');
      final copied = star.copyWith(title: '新标题');
      expect(copied.origin, 'src');
      expect(copied.title, '新标题');
    });
  });

  group('SearchKeyword', () {
    test('default values', () {
      final kw = SearchKeyword();
      expect(kw.word, '');
      expect(kw.usage, 1);
    });

    test('incrementUsage increases usage', () {
      final kw = SearchKeyword(word: '测试', usage: 5);
      kw.incrementUsage();
      expect(kw.usage, 6);
    });

    test('equality based on word', () {
      final kw1 = SearchKeyword(word: '测试');
      final kw2 = SearchKeyword(word: '测试', usage: 10);
      final kw3 = SearchKeyword(word: '其他');
      expect(kw1 == kw2, true);
      expect(kw1 == kw3, false);
    });

    test('copyWith', () {
      final kw = SearchKeyword(word: '测试', usage: 5);
      final copied = kw.copyWith(usage: 10);
      expect(copied.word, '测试');
      expect(copied.usage, 10);
    });
  });

  group('Server', () {
    test('default values', () {
      final server = Server(id: 1);
      expect(server.id, 1);
      expect(server.name, '');
      expect(server.type, 0);
      expect(server.config, isNull);
      expect(server.sortNumber, 0);
    });

    test('getWebDavConfig with null config', () {
      final server = Server(id: 1);
      expect(server.getWebDavConfig(), isNull);
    });

    test('getWebDavConfig with non-zero type', () {
      final server = Server(
        id: 1,
        type: 1,
        config: '{"url":"https://dav.com"}',
      );
      expect(server.getWebDavConfig(), isNull);
    });

    test('equality based on id', () {
      final s1 = Server(id: 1);
      final s2 = Server(id: 1, name: 'different');
      final s3 = Server(id: 2);
      expect(s1 == s2, true);
      expect(s1 == s3, false);
    });

    test('copyWith', () {
      final server = Server(id: 1, name: '测试');
      final copied = server.copyWith(name: '新名称');
      expect(copied.id, 1);
      expect(copied.name, '新名称');
    });
  });

  group('RuleSub', () {
    test('default values', () {
      final sub = RuleSub(id: 1);
      expect(sub.id, 1);
      expect(sub.name, '');
      expect(sub.url, '');
      expect(sub.type, 0);
      expect(sub.customOrder, 0);
      expect(sub.autoUpdate, false);
    });

    test('equality based on id', () {
      final s1 = RuleSub(id: 1);
      final s2 = RuleSub(id: 1, name: 'different');
      final s3 = RuleSub(id: 2);
      expect(s1 == s2, true);
      expect(s1 == s3, false);
    });

    test('copyWith', () {
      final sub = RuleSub(id: 1, name: '测试');
      final copied = sub.copyWith(name: '新名称');
      expect(copied.id, 1);
      expect(copied.name, '新名称');
    });
  });

  group('Cache', () {
    test('default values', () {
      final cache = Cache();
      expect(cache.key, '');
      expect(cache.value, isNull);
      expect(cache.deadline, 0);
    });

    test('isExpired with zero deadline returns false', () {
      final cache = Cache(key: 'test');
      expect(cache.isExpired(), false);
    });

    test('isExpired with future deadline returns false', () {
      final futureTime = DateTime.now().millisecondsSinceEpoch + 100000;
      final cache = Cache(key: 'test', deadline: futureTime);
      expect(cache.isExpired(), false);
    });

    test('isExpired with past deadline returns true', () {
      final pastTime = DateTime.now().millisecondsSinceEpoch - 100000;
      final cache = Cache(key: 'test', deadline: pastTime);
      expect(cache.isExpired(), true);
    });

    test('equality based on key', () {
      final c1 = Cache(key: 'test');
      final c2 = Cache(key: 'test', value: 'different');
      final c3 = Cache(key: 'other');
      expect(c1 == c2, true);
      expect(c1 == c3, false);
    });

    test('copyWith', () {
      final cache = Cache(key: 'test', value: 'old');
      final copied = cache.copyWith(value: 'new');
      expect(copied.key, 'test');
      expect(copied.value, 'new');
    });
  });

  group('KeyboardAssist', () {
    test('default values', () {
      final ka = KeyboardAssist();
      expect(ka.type, 0);
      expect(ka.key, '');
      expect(ka.value, '');
      expect(ka.serialNo, 0);
    });

    test('equality based on type and key', () {
      final ka1 = KeyboardAssist(type: 1, key: 'a');
      final ka2 = KeyboardAssist(type: 1, key: 'a', value: 'different');
      final ka3 = KeyboardAssist(type: 2, key: 'a');
      final ka4 = KeyboardAssist(type: 1, key: 'b');
      expect(ka1 == ka2, true);
      expect(ka1 == ka3, false);
      expect(ka1 == ka4, false);
    });

    test('copyWith', () {
      final ka = KeyboardAssist(type: 1, key: 'a', value: 'old');
      final copied = ka.copyWith(value: 'new');
      expect(copied.type, 1);
      expect(copied.key, 'a');
      expect(copied.value, 'new');
    });
  });

  group('BookSourcePart', () {
    test('default values', () {
      final part = BookSourcePart();
      expect(part.bookSourceUrl, '');
      expect(part.bookSourceName, '');
      expect(part.bookSourceGroup, isNull);
      expect(part.customOrder, 0);
      expect(part.enabled, true);
      expect(part.enabledExplore, true);
      expect(part.hasLoginUrl, false);
      expect(part.hasExploreUrl, false);
    });

    test('getDisPlayNameGroup without group', () {
      final part = BookSourcePart(bookSourceName: '测试');
      expect(part.getDisPlayNameGroup(), '测试');
    });

    test('getDisPlayNameGroup with group', () {
      final part = BookSourcePart(bookSourceName: '测试', bookSourceGroup: '默认');
      expect(part.getDisPlayNameGroup(), '测试 (默认)');
    });

    test('addGroup adds new group', () {
      final part = BookSourcePart(bookSourceGroup: '默认');
      part.addGroup('推荐');
      expect(part.bookSourceGroup, contains('默认'));
      expect(part.bookSourceGroup, contains('推荐'));
    });

    test('removeGroup removes group', () {
      final part = BookSourcePart(bookSourceGroup: '默认,推荐');
      part.removeGroup('推荐');
      expect(part.bookSourceGroup, '默认');
    });

    test('equality based on bookSourceUrl', () {
      final p1 = BookSourcePart(bookSourceUrl: 'https://example.com');
      final p2 = BookSourcePart(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'different',
      );
      final p3 = BookSourcePart(bookSourceUrl: 'https://other.com');
      expect(p1 == p2, true);
      expect(p1 == p3, false);
    });

    test('copyWith', () {
      final part = BookSourcePart(bookSourceUrl: 'url', bookSourceName: '名称');
      final copied = part.copyWith(bookSourceName: '新名称');
      expect(copied.bookSourceUrl, 'url');
      expect(copied.bookSourceName, '新名称');
    });
  });

  group('BookProgress', () {
    test('constructor values', () {
      const progress = BookProgress(
        name: '书名',
        author: '作者',
        durChapterIndex: 5,
        durChapterPos: 100,
        durChapterTime: 200,
        durChapterTitle: '第五章',
      );
      expect(progress.name, '书名');
      expect(progress.author, '作者');
      expect(progress.durChapterIndex, 5);
      expect(progress.durChapterPos, 100);
      expect(progress.durChapterTime, 200);
      expect(progress.durChapterTitle, '第五章');
    });

    test('equality compares all fields', () {
      const p1 = BookProgress(
        name: '书名',
        author: '作者',
        durChapterIndex: 5,
        durChapterPos: 100,
        durChapterTime: 200,
      );
      const p2 = BookProgress(
        name: '书名',
        author: '作者',
        durChapterIndex: 5,
        durChapterPos: 100,
        durChapterTime: 200,
      );
      const p3 = BookProgress(
        name: '书名',
        author: '作者',
        durChapterIndex: 6,
        durChapterPos: 100,
        durChapterTime: 200,
      );
      expect(p1 == p2, true);
      expect(p1 == p3, false);
    });

    test('copyWith', () {
      const progress = BookProgress(
        name: '书名',
        author: '作者',
        durChapterIndex: 5,
        durChapterPos: 100,
        durChapterTime: 200,
      );
      final copied = progress.copyWith(durChapterIndex: 10);
      expect(copied.name, '书名');
      expect(copied.durChapterIndex, 10);
    });

    test('toString contains fields', () {
      const progress = BookProgress(
        name: '书名',
        author: '作者',
        durChapterIndex: 5,
        durChapterPos: 100,
        durChapterTime: 200,
      );
      final str = progress.toString();
      expect(str, contains('书名'));
      expect(str, contains('5'));
    });
  });

  group('BookChapterReview', () {
    test('default values', () {
      const review = BookChapterReview();
      expect(review.bookId, 0);
      expect(review.chapterId, 0);
      expect(review.summaryUrl, '');
    });

    test('equality compares all fields', () {
      const r1 = BookChapterReview(bookId: 1, chapterId: 2, summaryUrl: 'url');
      const r2 = BookChapterReview(bookId: 1, chapterId: 2, summaryUrl: 'url');
      const r3 = BookChapterReview(bookId: 1, chapterId: 3, summaryUrl: 'url');
      expect(r1 == r2, true);
      expect(r1 == r3, false);
    });

    test('copyWith', () {
      const review = BookChapterReview(bookId: 1, chapterId: 2);
      final copied = review.copyWith(chapterId: 5);
      expect(copied.bookId, 1);
      expect(copied.chapterId, 5);
    });
  });

  group('ReadRecordShow', () {
    test('default values', () {
      final record = ReadRecordShow();
      expect(record.bookName, '');
      expect(record.readTime, 0);
      expect(record.lastRead, 0);
    });

    test('equality based on bookName', () {
      final r1 = ReadRecordShow(bookName: '书名');
      final r2 = ReadRecordShow(bookName: '书名', readTime: 100);
      final r3 = ReadRecordShow(bookName: '其他');
      expect(r1 == r2, true);
      expect(r1 == r3, false);
    });

    test('copyWith', () {
      final record = ReadRecordShow(bookName: '书名', readTime: 100);
      final copied = record.copyWith(readTime: 200);
      expect(copied.bookName, '书名');
      expect(copied.readTime, 200);
    });
  });
}
