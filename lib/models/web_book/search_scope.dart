/// 搜索范围 - 对应原 Android 项目的 ui/book/search/SearchScope.kt
///
/// 负责管理搜索的书源范围（全部书源、分组、单个书源）
library;

import 'package:flutter/foundation.dart'; // ValueNotifier
import '../../data/entities/book_source_part.dart';
import '../../data/app_database.dart'; // appDb
import '../../helpers/config/app_config.dart'; // AppConfig
import '../../utils/string_extensions.dart'; // splitNotBlank
import '../../ui/localization_config.dart'; // AppStrings

/// 搜索范围类
class SearchScope {
  /// 搜索范围字符串
  String _scope;

  /// LiveData 用于通知 UI 更新（Flutter 中使用 ValueNotifier）
  final ValueNotifier<String> stateNotifier;

  /// 构造函数：从字符串创建
  SearchScope(this._scope) : stateNotifier = ValueNotifier(_scope);

  /// 构造函数：从分组列表创建
  factory SearchScope.fromGroups(List<String> groups) {
    return SearchScope(groups.join(','));
  }

  /// 构造函数：从 BookSource 创建
  factory SearchScope.fromBookSource(dynamic source) {
    final name = source.bookSourceName?.replaceAll(':', '') ?? '';
    final url = source.bookSourceUrl ?? '';
    return SearchScope('$name::$url');
  }

  /// 获取搜索范围字符串
  String get scope => _scope;

  /// 更新搜索范围（字符串）
  void update(String newScope, {bool postValue = true}) {
    _scope = newScope;
    if (postValue) {
      stateNotifier.value = newScope;
    }
    save();
  }

  /// 更新搜索范围（分组列表）
  void updateFromGroups(List<String> groups) {
    _scope = groups.join(',');
    stateNotifier.value = _scope;
    save();
  }

  /// 更新搜索范围（单个书源）
  void updateFromSource(dynamic source) {
    final name = source.bookSourceName ?? '';
    final url = source.bookSourceUrl ?? '';
    _scope = '$name::$url';
    stateNotifier.value = _scope;
    save();
  }

  /// 是否为单个书源
  bool isSource() {
    return _scope.contains('::');
  }

  /// 显示名称（用于 UI 展示）
  /// 
  /// 注意：此方法返回原始字符串，翻译应在 Widget 层进行
  /// 例如：Text(scope.isEmpty ? 'all_source'.getString(context) : scope.display)
  String get display {
    if (_scope.contains('::')) {
      return _scope.substringBefore('::');
    }
    if (_scope.isEmpty) {
      return ''; // 返回空字符串，由 Widget 层决定显示什么
    }
    return _scope;
  }

  /// 显示名称列表
  List<String> get displayNames {
    final list = <String>[];
    if (_scope.contains('::')) {
      list.add(_scope.substringBefore('::'));
    } else {
      _scope.splitNotBlank(',').forEach((name) {
        list.add(name);
      });
    }
    return list;
  }

  /// 移除某个范围项
  void remove(String item) {
    if (isSource()) {
      _scope = '';
    } else {
      final parts = _scope.split(',');
      final filtered = parts.where((part) => part != item).toList();
      _scope = filtered.join(',');
    }
    stateNotifier.value = _scope;
  }

  /// 获取搜索范围内的书源列表
  Future<List<BookSourcePart>> getBookSourceParts() async {
    final list = <BookSourcePart>{};

    if (_scope.isEmpty) {
      // 全部书源
      final allSources = await appDb.bookSourceDao.allEnabledPart;
      list.addAll(allSources);
    } else {
      if (_scope.contains('::')) {
        // 单个书源
        final url = _scope.substringAfter('::');
        final source = await appDb.bookSourceDao.getBookSourcePart(url);
        if (source != null) {
          list.add(source);
        }
      } else {
        // 分组
        final oldScope = _scope.splitNotBlank(',');
        final newScope = <String>[];

        for (final group in oldScope) {
          final bookSources = await appDb.bookSourceDao.getEnabledPartByGroup(
            group,
          );
          list.addAll(bookSources);
          if (bookSources.isNotEmpty) {
            newScope.add(group);
          }
        }

        // 如果有无效的分组，更新 scope
        if (oldScope.length != newScope.length) {
          updateFromGroups(newScope);
          stateNotifier.value = _scope;
        }
      }

      // 如果没有找到任何书源，重置为全部书源
      if (list.isEmpty) {
        _scope = '';
        final allSources = await appDb.bookSourceDao.allEnabledPart;
        if (allSources.isNotEmpty) {
          stateNotifier.value = _scope;
          list.addAll(allSources);
        }
      }
    }

    // 按 customOrder 排序
    return list.toList()
      ..sort((a, b) => a.customOrder.compareTo(b.customOrder));
  }

  /// 是否为全部书源
  bool isAll() {
    return _scope.isEmpty;
  }

  /// 保存搜索范围到配置
  void save() {
    AppConfig.instance.searchScope = _scope;
    if (isAll() || isSource() || _scope.contains(',')) {
      AppConfig.instance.searchGroup = '';
    } else {
      AppConfig.instance.searchGroup = _scope;
    }
  }

  @override
  String toString() {
    return _scope;
  }
}
