import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 订阅源页搜索对齐书源页 SearchView：搜索框在 AppBar、清除按钮随输入刷新、
/// 搜索词与分组过滤分离可叠加。
void main() {
  late String src;

  setUpAll(() {
    src = File(
      'lib/ui/rss/source/manage/rss_source_activity.dart',
    ).readAsStringSync();
  });

  test('搜索框在 AppBar 而非常驻 body', () {
    expect(src.contains('AppBar _buildSearchAppBar('), isTrue);
    expect(src.contains('autofocus: true'), isTrue);
    // body 里不再有常驻搜索框
    expect(src.contains("hintText: 'search_rss_source'.getString(context)"),
        isTrue);
    expect(src.contains('Icons.search'), isTrue, reason: '应有搜索入口按钮');
  });

  test('清除按钮用 ValueListenableBuilder 驱动', () {
    expect(src.contains('ValueListenableBuilder<TextEditingValue>'), isTrue);
    expect(src.contains('valueListenable: _searchController'), isTrue);
    // 旧写法直接读 controller.text 不会在输入时 rebuild
    expect(src.contains('suffixIcon: _searchController.text.isNotEmpty'),
        isFalse);
  });

  test('搜索词与分组过滤分离且可组合', () {
    expect(src.contains("String _searchKey = '';"), isTrue);
    expect(src.contains("String _filterKey = '';"), isTrue);
    expect(src.contains('List<RssSource> _allSources = [];'), isTrue);
    expect(src.contains('_applySearchAndSort('), isTrue);
    expect(src.contains('_listenSourcesStream(searchKey:'), isFalse);
  });

  test('分组过滤走独立 filterKey，搜索框文本不被占用', () {
    expect(src.contains("_setFilterKey('enabled')"), isTrue);
    expect(src.contains("_setFilterKey('disabled')"), isTrue);
    expect(src.contains("_setFilterKey('need_login')"), isTrue);
    expect(src.contains("_setFilterKey('no_group')"), isTrue);
    expect(src.contains("_searchController.text = label"), isFalse);
  });

  test('过滤态有常驻标识且可一键清除', () {
    expect(src.contains('if (_filterKey.isNotEmpty)'), isTrue);
    expect(src.contains("onPressed: () => _setFilterKey('')"), isTrue);
  });

  test('返回键逐层退出：先关搜索再清过滤', () {
    final index = src.indexOf('onPopInvokedWithResult:');
    expect(index, greaterThan(0));
    final block = src.substring(index, index + 300);
    expect(block.indexOf('_closeSearch()'), lessThan(block.indexOf('_setFilterKey')));
  });
}
