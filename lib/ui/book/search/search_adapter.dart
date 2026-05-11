import 'package:legado_flutter/data/entities/search_book.dart';

/// 搜索适配器 - 对应原 Android 项目的 SearchAdapter.kt
///
/// TODO: 需要实现完整的搜索结果适配器（支持分组、加载更多等）
class SearchAdapter {
  final List<SearchBook> _items = [];
  final Map<String, List<SearchBook>> _groupedItems = {};

  List<SearchBook> get items => _items;
  int get itemCount => _items.length;

  /// 提交搜索结果列表
  void submitList(List<SearchBook> newItems) {
    _items.clear();
    _items.addAll(newItems);
  }

  /// 添加更多结果
  void addMore(List<SearchBook> moreItems) {
    _items.addAll(moreItems);
  }

  /// 清空列表
  void clear() {
    _items.clear();
    _groupedItems.clear();
  }

  /// 按书源分组
  void groupByOrigin() {
    _groupedItems.clear();
    for (final book in _items) {
      final origin = book.originName;
      if (!_groupedItems.containsKey(origin)) {
        _groupedItems[origin] = [];
      }
      _groupedItems[origin]!.add(book);
    }
  }

  /// 获取分组后的数据
  Map<String, List<SearchBook>> get groupedItems => _groupedItems;

  /// 判断是否为空
  bool isEmpty() => _items.isEmpty;

  /// 判断是否非空
  bool isNotEmpty() => !isEmpty();
}
