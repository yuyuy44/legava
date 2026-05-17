import 'package:flutter/foundation.dart'; // ChangeNotifier
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/book_source_part.dart'; // BookSourcePart
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/ui/localization_config.dart'; // AppStrings

/// 搜索范围 - 对应原 Android 项目的 SearchScope.kt
class SearchScope extends ChangeNotifier {
  String _scope;

  SearchScope(String scope) : _scope = scope;

  /// 从分组列表创建
  factory SearchScope.fromGroups(List<String> groups) {
    return SearchScope(groups.join(','));
  }

  /// 从书源创建
  factory SearchScope.fromBookSourcePart(BookSourcePart source) {
    final name = source.bookSourceName.replaceAll(':', '');
    return SearchScope('$name::${source.bookSourceUrl}');
  }

  /// 获取当前范围字符串
  String get scope => _scope;

  /// 更新搜索范围
  void update(String newScope, {bool postValue = true}) {
    _scope = newScope;
    if (postValue) {
      notifyListeners();
    }
    save();
  }

  /// 从分组列表更新
  void updateFromGroups(List<String> groups) {
    _scope = groups.join(',');
    notifyListeners();
    save();
  }

  /// 从书源更新
  void updateFromBookSourcePart(BookSourcePart source) {
    final name = source.bookSourceName.replaceAll(':', '');
    _scope = '$name::${source.bookSourceUrl}';
    notifyListeners();
    save();
  }

  /// 是否为书源类型（包含 ::）
  bool isSource() {
    return _scope.contains('::');
  }

  /// 显示名称（对应原项目 display Line 56-65）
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

  /// 显示名称列表（对应原项目 displayNames Line 70-81）
  List<String> get displayNames {
    final list = <String>[];
    if (_scope.contains('::')) {
      list.add(_scope.substringBefore('::'));
    } else {
      final parts = _scope.splitNotBlank(',');
      list.addAll(parts);
    }
    return list;
  }

  /// 移除某个范围（对应原项目 remove Line 83-99）
  void remove(String scopeToRemove) {
    if (isSource()) {
      _scope = '';
    } else {
      final parts = _scope.split(',');
      final remaining = parts.where((it) => it != scopeToRemove).toList();
      _scope = remaining.join(',');
    }
    notifyListeners();
  }

  /// 获取搜索范围的书源列表（对应原项目 getBookSourceParts Line 104-138）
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
        // 分组书源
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

        // 如果有无效分组，更新范围
        if (oldScope.length != newScope.length) {
          updateFromGroups(newScope);
        }
      }

      // 如果没有找到书源，使用全部启用的书源
      if (list.isEmpty) {
        _scope = '';
        final allSources = await appDb.bookSourceDao.allEnabledPart;
        if (allSources.isNotEmpty) {
          notifyListeners();
          list.addAll(allSources);
        }
      }
    }

    // 按自定义排序
    return list.toList()
      ..sort((a, b) => a.customOrder.compareTo(b.customOrder));
  }

  /// 是否为全部书源（对应原项目 isAll Line 140-142）
  bool isAll() {
    return _scope.isEmpty;
  }

  /// 保存配置（对应原项目 save Line 144-151）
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

/// 字符串扩展方法
extension StringExt on String {
  /// 获取 :: 之前的部分
  String substringBefore(String separator) {
    final index = indexOf(separator);
    return index == -1 ? this : substring(0, index);
  }

  /// 获取 :: 之后的部分
  String substringAfter(String separator) {
    final index = indexOf(separator);
    return index == -1 ? this : substring(index + separator.length);
  }

  /// 分割字符串并过滤空白（对应原项目 splitNotBlank）
  List<String> splitNotBlank(String separator) {
    return split(
      separator,
    ).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }
}
