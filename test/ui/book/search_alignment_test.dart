import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/book/search/search_scope.dart';
import 'package:legava/ui/book/searchContent/search_result.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 搜索 P0 修复回归：
/// 1) 搜索范围持久化语义（外部临时范围不落盘、主动选择才落盘）
/// 2) 正则全文搜索高亮（按命中位置 + 命中长度切分，不用 indexOf(pattern)）
/// 3) WebSocket 搜索完成/取消关闭连接
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  String read(String path) => File(path).readAsStringSync();

  group('搜索范围持久化', () {
    test('外部临时范围不写配置', () {
      AppConfig.instance.searchScope = 'savedGroup';
      final scope = SearchScope(AppConfig.instance.searchScope);

      scope.update('temp::https://example.com', postValue: false, save: false);

      expect(scope.toString(), 'temp::https://example.com',
          reason: '本次搜索要生效');
      expect(AppConfig.instance.searchScope, 'savedGroup',
          reason: '临时范围不能覆盖已保存的范围');
    });

    test('用户主动选择的范围会落盘（多分组不写 searchGroup）', () {
      final scope = SearchScope('');
      scope.update('分组A,分组B');

      expect(AppConfig.instance.searchScope, '分组A,分组B');
      // 上游 save()：多分组 / 全部 / 单书源时 searchGroup 置空，
      // 只有单个分组才写进 searchGroup（供换源复用）
      expect(AppConfig.instance.searchGroup, '');
    });

    test('单个分组会写进 searchGroup 供换源复用', () {
      final scope = SearchScope('');
      scope.update('分组A');

      expect(AppConfig.instance.searchScope, '分组A');
      expect(AppConfig.instance.searchGroup, '分组A');
    });

    test('全部书源会清空 searchGroup', () {
      AppConfig.instance.searchGroup = '旧分组';
      final scope = SearchScope('');
      scope.update('');
      expect(AppConfig.instance.searchScope, '');
      expect(AppConfig.instance.searchGroup, '');
    });

    test('源码护栏：外部入口传 save: false，对话框确认调 update', () {
      final src = read('lib/ui/book/search/book_search_activity.dart');
      expect(src.contains('save: false'), isTrue);
      expect(src.contains('_searchScope.update(scope.toString())'), isTrue);
    });
  });

  group('正则全文搜索高亮', () {
    test('普通模式按 query 长度切分', () {
      const result = SearchResult(
        resultText: '前缀关键词后缀',
        query: '关键词',
        queryIndexInResult: 2,
      );
      final parts = highlightParts(result)!;
      expect(parts.left, '前缀');
      expect(parts.matched, '关键词');
      expect(parts.right, '后缀');
    });

    test('正则模式用命中长度，而不是模式串长度', () {
      const result = SearchResult(
        resultText: '前面第12章后面',
        query: r'第\d+章',
        queryIndexInResult: 2,
        matchLength: 4,
      );
      final parts = highlightParts(result)!;
      expect(parts.matched, '第12章', reason: '不能拿模式串去 indexOf');
      expect(parts.left, '前面');
      expect(parts.right, '后面');
    });

    test('命中长度越界或空命中不高亮', () {
      // 0 + 4 > 3，命中超出结果文本
      expect(
        highlightParts(
          const SearchResult(resultText: 'abc', query: 'abcd'),
        ),
        isNull,
      );
      // 2 + 3 > 3
      expect(
        highlightParts(
          const SearchResult(
            resultText: 'abc',
            query: 'abc',
            queryIndexInResult: 2,
          ),
        ),
        isNull,
      );
    });

    test('源码护栏：适配器不再用 indexOf(query)', () {
      final src = read('lib/ui/book/searchContent/search_content_adapter.dart');
      expect(src.contains('indexOf(result.query)'), isFalse);
      expect(src.contains('highlightParts(result)'), isTrue);
      final vm = read('lib/ui/book/searchContent/search_content_view_model.dart');
      expect(vm.contains('matchLength: hitLength'), isTrue);
    });
  });

  group('WebSocket 搜索收尾', () {
    test('完成与取消回调都已接上并关闭连接', () {
      final src = read('lib/web/socket/book_search_websocket.dart');
      expect(src.contains('onSearchFinish = _onSearchFinish'), isTrue);
      expect(src.contains('onSearchCancel = _onSearchCancel'), isTrue);
      expect(src.contains('void _onSearchFinish('), isTrue);
      expect(src.contains('void _onSearchCancel('), isTrue);
      expect(src.contains('webSocket.readyState != WebSocket.open'), isTrue,
          reason: '重复关闭要跳过');
    });
  });

  group('P1：文本对话框查找 / 目录高亮 / 并发上限', () {
    test('TextDialog 有搜索栏、高亮、上下导航与计数', () {
      final src = read('lib/ui/widget/dialog/text_dialog.dart');
      expect(src.contains('_toggleSearch'), isTrue);
      expect(src.contains('_buildSearchBar'), isTrue);
      expect(src.contains('_buildHighlightedText'), isTrue);
      expect(src.contains('cycleTextMatchIndex'), isTrue);
      expect(src.contains('SelectableText.rich'), isTrue);
      expect(src.contains('help_search_prev'), isTrue);
      expect(src.contains('help_search_next'), isTrue);
      // 含标签的 WebView 无法注入高亮，不显示查找入口
      expect(src.contains('_supportsSearch'), isTrue);
    });

    test('目录搜索把 searchKey 传给列表项并高亮标题', () {
      final fragment = read('lib/ui/book/toc/chapter_list_fragment.dart');
      expect(fragment.contains('searchKey: tocState.searchKey'), isTrue);
      final adapter = read('lib/ui/book/toc/chapter_list_adapter.dart');
      expect(adapter.contains('final String searchKey'), isTrue);
      expect(adapter.contains('findTextRanges(title, searchKey)'), isTrue);
      expect(adapter.contains('Text.rich'), isTrue);
    });

    test('搜索并发上限对齐上游 MAX_THREAD = 9', () {
      final src = read('lib/view_models/search_model.dart');
      expect(src.contains('clamp(1, 9)'), isTrue);
      expect(src.contains('clamp(1, 16)'), isFalse);
    });

    test('查找导航文案 8 语言齐全', () {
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
        final map = jsonDecode(read('assets/i18n/$name')) as Map<String, dynamic>;
        expect(map.containsKey('help_search_prev'), isTrue, reason: name);
        expect(map.containsKey('help_search_next'), isTrue, reason: name);
      }
    });
  });

  group('P2：死代码清理与注释准确性', () {
    test('无引用的旧搜索组件已删除', () {
      expect(
        File('lib/ui/book/read/search_menu.dart').existsSync(),
        isFalse,
        reason: '旧简化版全文搜索，已被 SearchContentScreen 取代',
      );
      expect(
        File('lib/ui/widget/search_view.dart').existsSync(),
        isFalse,
        reason: 'AppSearchView 零业务引用',
      );
      expect(
        File('test/ui/widget/search_view_test.dart').existsSync(),
        isFalse,
      );
    });

    test('搜索结果定位的异常不再静默吞掉', () {
      final src = read('lib/ui/book/read/read_book_activity_parts.dart');
      expect(src.contains('平台限制：[ContentTextView]'), isFalse,
          reason: '相关方法真实存在，旧注释是误导');
      expect(src.contains("AppLog().put('搜索结果字符级定位失败'"), isTrue);
    });
  });
}
