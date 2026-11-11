import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/book/searchContent/content_search_anchor.dart';
import 'package:legava/ui/book/searchContent/content_search_scope.dart';
import 'package:legava/ui/book/searchContent/search_result.dart';

/// 方向性全文搜索锚点回归（对应上游 ContentSearchScope.kt）。
///
/// 锁住三件事：
/// 1. 重建搜索文本时标题行与排版一致（含隐藏标题 / 拆分标题）；
/// 2. 锚点在文本未变时按偏移定位，文本变化时用唯一上下文定位，
///    上下文不唯一就返回 null（绝不猜位置）；
/// 3. 向上/向下按阅读位置裁剪章内命中，向上反转顺序。
void main() {
  String read(String path) => File(path).readAsStringSync();

  SearchResult hit(int position, {int chapter = 0, String query = '关键词'}) =>
      SearchResult(
        chapterIndex: chapter,
        queryIndexInChapter: position,
        query: query,
        matchLength: query.length,
        resultText: '...$query...',
        queryIndexInResult: 3,
      );

  group('重建方向性搜索文本', () {
    test('标题 + 换行 + 正文，titleLength 指向正文起点', () {
      const body = '正文第一段\n正文第二段';
      const content = '第一章 起点\n$body';
      final rebuilt = directionalContentSearchText(
        content: content,
        titleLength: '第一章 起点\n'.length,
        displayTitle: '第一章 起点',
        splitTitle: false,
        hideTitle: false,
        isVolume: false,
      );
      expect(rebuilt.text, content, reason: '标题行与排版一致时文本不变');
      expect(rebuilt.titleLength, '第一章 起点\n'.length);
    });

    test('隐藏标题时去掉标题，只留正文', () {
      const title = '第一章 起点';
      const body = '正文';
      final rebuilt = directionalContentSearchText(
        content: '$title\n$body',
        titleLength: title.length + 1,
        displayTitle: title,
        splitTitle: false,
        hideTitle: true,
        isVolume: false,
      );
      expect(rebuilt.text, body);
      expect(rebuilt.titleLength, 0);
    });

    test('卷标题即使隐藏也要保留标题行', () {
      const title = '第一卷';
      const body = '正文';
      final rebuilt = directionalContentSearchText(
        content: '$title\n$body',
        titleLength: title.length + 1,
        displayTitle: title,
        splitTitle: false,
        hideTitle: true,
        isVolume: true,
      );
      expect(rebuilt.text, '$title\n$body');
      expect(rebuilt.titleLength, title.length + 1);
    });

    test('拆分标题按前缀 + 名称两行重建', () {
      const title = '第一章 起点';
      const body = '正文';
      final rebuilt = directionalContentSearchText(
        content: '$title\n$body',
        titleLength: title.length + 1,
        displayTitle: title,
        splitTitle: true,
        hideTitle: false,
        isVolume: false,
      );
      expect(rebuilt.text, '第一章\n起点\n$body');
      expect(rebuilt.titleLength, '第一章\n起点\n'.length);
    });

    test('无标题时保持原文，不额外补缩进', () {
      // 本端排版与处理器共用 textList，补缩进会让坐标比排版多 2 个字符
      final rebuilt = directionalContentSearchText(
        content: '正文',
        titleLength: 0,
        displayTitle: '',
        splitTitle: false,
        hideTitle: false,
        isVolume: false,
      );
      expect(rebuilt.text, '正文');
      expect(rebuilt.titleLength, 0);
    });
  });

  group('位置锚点', () {
    const text = '第一章\n这是正文，包含关键词，后面还有内容。';
    const titleLength = 4; // '第一章\n'

    test('文本未变时按偏移精确还原', () {
      final anchor = ContentSearchAnchor.capture(
        chapterIndex: 3,
        text: text,
        titleLength: titleLength,
        position: text.indexOf('关键词'),
      )!;
      expect(anchor.chapterIndex, 3);
      expect(anchor.inTitle, isFalse);
      expect(anchor.resolve(text, titleLength), text.indexOf('关键词'));
    });

    test('标题内位置单独分段，不与正文混用', () {
      final anchor = ContentSearchAnchor.capture(
        chapterIndex: 0,
        text: text,
        titleLength: titleLength,
        position: 1,
      )!;
      expect(anchor.inTitle, isTrue);
      expect(anchor.resolve(text, titleLength), 1);
    });

    test('改动在前后文窗口之外时，靠唯一上下文仍能定位', () {
      final position = text.indexOf('关键词');
      final anchor = ContentSearchAnchor.capture(
        chapterIndex: 0,
        text: text,
        titleLength: titleLength,
        position: position,
      )!;
      // 只在章末追加内容：锚点前后 32/64 字符不变，但整段长度变了，
      // 指纹失配 → 走上下文匹配，且上下文唯一
      const changed = '$text\n新增结尾';
      final resolved = anchor.resolve(changed, titleLength);
      expect(resolved, position);
    });

    test('改动落在前后文窗口内时返回 null（不猜位置）', () {
      final position = text.indexOf('关键词');
      final anchor = ContentSearchAnchor.capture(
        chapterIndex: 0,
        text: text,
        titleLength: titleLength,
        position: position,
      )!;
      // 紧邻命中位置前插入字符，前后文已对不上
      final changed = text.replaceFirst('这是正文，', '这是修改后的正文，');
      expect(anchor.resolve(changed, titleLength), isNull);
    });

    test('上下文重复时拒绝猜测', () {
      // 三次命中，前两次的 96 字符窗口完全相同（后一次后面 A 不够 64 个，
      // 窗口不同），用来构造「上下文不唯一」
      final body =
          '${'A' * 32}关键词${'A' * 64}关键词${'A' * 64}关键词${'A' * 64}';
      final duplicated = '第一章\n$body';
      final anchor = ContentSearchAnchor.capture(
        chapterIndex: 0,
        text: duplicated,
        titleLength: 4,
        position: 4 + 32,
      )!;
      // 标题变了、正文长度也变了 → 指纹失配，只能靠上下文；
      // 前两次命中的上下文完全相同 → 拒绝猜测
      final changed = '第一章改\n$body尾';
      expect(anchor.resolve(changed, 5), isNull);
    });

    test('章节不匹配返回 null', () {
      final anchor = ContentSearchAnchor.capture(
        chapterIndex: 1,
        text: text,
        titleLength: titleLength,
        position: 5,
      )!;
      // 用另一章的 ContentSearchText 解析（阅读器跳转时的真实用法）
      expect(ContentSearchText(0, text, titleLength).resolve(anchor), isNull);
      expect(ContentSearchText(1, text, titleLength).resolve(anchor), 5);
    });
  });

  group('章内命中按阅读位置裁剪', () {
    final results = [hit(10), hit(50), hit(90)];

    test('全书不裁剪', () {
      expect(
        selectContentSearchResults(results, ContentSearchScope.all),
        hasLength(3),
      );
    });

    test('向下只保留阅读位置之后的命中', () {
      final selected = selectContentSearchResults(
        results,
        ContentSearchScope.down,
        anchorPosition: 50,
      );
      expect(selected.map((r) => r.queryIndexInChapter), [50, 90]);
    });

    test('向上只保留阅读位置之前的命中并反转', () {
      final selected = selectContentSearchResults(
        results,
        ContentSearchScope.up,
        anchorPosition: 50,
      );
      expect(selected.map((r) => r.queryIndexInChapter), [50, 10]);
    });

    test('没有锚点时不做章内过滤（其他章节）', () {
      expect(
        selectContentSearchResults(results, ContentSearchScope.down),
        hasLength(3),
      );
    });
  });

  group('锚点解析命中区间', () {
    const text = '第一章\n前面关键词后面\n';
    const titleLength = 4;

    test('普通关键词返回起点与长度', () {
      final position = text.indexOf('关键词');
      final anchor = ContentSearchAnchor.capture(
        chapterIndex: 0,
        text: text,
        titleLength: titleLength,
        position: position,
      )!;
      final result = SearchResult(
        chapterIndex: 0,
        query: '关键词',
        queryIndexInChapter: position,
        contentAnchor: anchor,
      );
      final match = resolveContentSearchMatch(result, text, titleLength)!;
      expect(match.start, position);
      expect(match.length, 3);
    });

    test('正则命中返回真实命中长度', () {
      const regexText = '第一章\n第12章 标题\n';
      final position = regexText.indexOf('第12章');
      final anchor = ContentSearchAnchor.capture(
        chapterIndex: 0,
        text: regexText,
        titleLength: titleLength,
        position: position,
      )!;
      final result = SearchResult(
        chapterIndex: 0,
        query: r'第\d+章',
        isRegex: true,
        queryIndexInChapter: position,
        contentAnchor: anchor,
      );
      final match = resolveContentSearchMatch(result, regexText, titleLength)!;
      expect(match.start, position);
      expect(match.length, 4);
    });

    test('没有锚点返回 null', () {
      expect(
        resolveContentSearchMatch(
          const SearchResult(query: 'a'),
          text,
          titleLength,
        ),
        isNull,
      );
    });
  });

  group('链路护栏', () {
    test('搜索文本包含标题，坐标与排版同一坐标系', () {
      final vm = read(
        'lib/ui/book/searchContent/search_content_view_model.dart',
      );
      expect(vm.contains('includeTitle: true'), isTrue);
      expect(vm.contains('buildDirectionalSearchText'), isTrue);
      expect(vm.contains('selectContentSearchResults'), isTrue);
      expect(vm.contains('contentAnchor: searchText?.anchor(start)'), isTrue);
      expect(vm.contains('resultCountWithinChapter: index'), isTrue,
          reason: '章内序号必须是 index，不能是命中总数');
    });

    test('阅读器捕获锚点并传给搜索页', () {
      final parts = read('lib/ui/book/read/read_book_activity_parts.dart');
      expect(parts.contains('ContentSearchAnchor.capture('), isTrue);
      expect(parts.contains('titleLength: curTextChapter.layoutTitleLength'),
          isTrue);
      expect(parts.contains('position: readState.durChapterPos'), isTrue);
      expect(parts.contains('anchor: anchor'), isTrue);
    });

    test('跳转时用锚点纠正坐标，解析失败给明确提示', () {
      final parts = read('lib/ui/book/read/read_book_activity_parts.dart');
      expect(parts.contains('resolveContentSearchMatch('), isTrue);
      expect(parts.contains('content_search_result_unavailable'), isTrue);
      expect(parts.contains('target.matchLength > 0'), isTrue);
    });

    test('排版把标题长度写进 TextChapter', () {
      final provider =
          read('lib/view_models/read/page/provider/chapter_provider.dart');
      expect(provider.contains('layoutTitleLength: titleLength'), isTrue);
      final chapter = read('lib/view_models/read/page/entities/text_chapter.dart');
      expect(chapter.contains('final int layoutTitleLength'), isTrue);
    });

    test('锚点失效文案 8 语言齐全', () {
      for (final name in [
        'zh.json',
        'zh_TW.json',
        'zh_HK.json',
        'en.json',
        'es.json',
        'pt.json',
        'vi.json',
        'ja.json',
      ]) {
        final raw = read('assets/i18n/$name');
        expect(raw.contains('content_search_anchor_unavailable'), isTrue,
            reason: name);
        expect(raw.contains('content_search_result_unavailable'), isTrue,
            reason: name);
      }
    });
  });

  group('代码编辑器页内查找', () {
    test('CodeView 接上 finderBuilder 与搜索条', () {
      final src = read('lib/ui/widget/code/code_view.dart');
      expect(src.contains('finderBuilder'), isTrue);
      expect(src.contains('_CodeFinderBar'), isTrue);
      expect(src.contains('controller.findInputController'), isTrue);
      expect(src.contains('controller.next()'), isTrue);
      expect(src.contains('controller.previous()'), isTrue);
      expect(src.contains('controller.isActive = false'), isTrue);
    });
  });
}
