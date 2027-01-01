/// 文本选择菜单配置 - 对应原项目 help/TextSelectMenuConfig.kt
///
/// 控制浮动条（bar）和「更多」分组中菜单项的顺序。
/// 用户可通过设置对话框自定义每个分组中的项目及其排列。
library;

import 'dart:convert';

/// 文本选择菜单配置数据类
class TextSelectMenuConfig {
  /// 浮动条中的菜单项 key 列表
  final List<String> bar;

  /// 「更多」分组中的菜单项 key 列表
  final List<String> more;

  const TextSelectMenuConfig({this.bar = const [], this.more = const []});

  /// 从 JSON 字符串解析
  factory TextSelectMenuConfig.fromJson(String? json) {
    if (json == null || json.isEmpty) {
      return TextSelectMenuConfig.defaultConfig();
    }
    try {
      final map = jsonDecode(json) as Map<String, dynamic>;
      return TextSelectMenuConfig(
        bar: (map['bar'] as List?)?.cast<String>() ?? [],
        more: (map['more'] as List?)?.cast<String>() ?? [],
      );
    } catch (_) {
      return TextSelectMenuConfig.defaultConfig();
    }
  }

  /// 序列化为 JSON 字符串
  String toJson() => jsonEncode({'bar': bar, 'more': more});

  /// 规范化：去重、过滤未知 key、确保所有已知 key 都被包含
  ///
  /// 未出现在 bar/more 中的已知 key 会被追加到 more 末尾。
  TextSelectMenuConfig normalized() {
    final known = allKeys.toSet();
    final seen = <String>{};
    final normalizedBar = <String>[];
    final normalizedMore = <String>[];

    for (final key in bar) {
      if (known.contains(key) && seen.add(key)) {
        normalizedBar.add(key);
      }
    }
    for (final key in more) {
      if (known.contains(key) && seen.add(key)) {
        normalizedMore.add(key);
      }
    }
    // 未配置的已知 key 追加到 more 末尾
    for (final key in allKeys) {
      if (seen.add(key)) {
        normalizedMore.add(key);
      }
    }

    return TextSelectMenuConfig(bar: normalizedBar, more: normalizedMore);
  }

  /// 根据配置分区菜单项
  ///
  /// [builtInItems] 是内置菜单项的 map（key -> item）
  /// [processTextItems] 是系统 PROCESS_TEXT 菜单项列表
  /// [allItems] 是所有菜单项（含未知项，会被放入 more）
  TextSelectMenuPartition<T> partitionItems<T>({
    required Map<String, T> builtInItems,
    required List<T> processTextItems,
    required List<T> allItems,
  }) {
    final config = normalized();
    final placed = <T>{};
    final barItems = <T>[];
    final moreItems = <T>[];

    void addItems(String key, List<T> target) {
      final items = key == keyProcessText
          ? processTextItems
          : [if (builtInItems.containsKey(key)) builtInItems[key]!];
      for (final item in items) {
        if (placed.add(item)) {
          target.add(item);
        }
      }
    }

    for (final key in config.bar) {
      addItems(key, barItems);
    }
    for (final key in config.more) {
      addItems(key, moreItems);
    }
    // 未匹配的项放入 more
    for (final item in allItems) {
      if (placed.add(item)) {
        moreItems.add(item);
      }
    }

    return TextSelectMenuPartition(bar: barItems, more: moreItems);
  }

  /// 默认配置
  factory TextSelectMenuConfig.defaultConfig() =>
      const TextSelectMenuConfig(bar: defaultBar, more: defaultMore);

  /// 从 expandTextMenu 迁移（对应原项目 migrateFrom）
  factory TextSelectMenuConfig.migrateFrom(bool expandTextMenu) {
    if (expandTextMenu) {
      return const TextSelectMenuConfig(bar: allKeys, more: []);
    }
    return TextSelectMenuConfig.defaultConfig();
  }

  static const String keyReplace = 'replace';
  static const String keyCopy = 'copy';
  static const String keyBookmark = 'bookmark';
  static const String keyHighlight = 'highlight';
  static const String keyAloud = 'aloud';
  static const String keyDict = 'dict';
  static const String keyExternalDict = 'externalDict';
  static const String keySearch = 'search';
  static const String keyBrowser = 'browser';
  static const String keyShare = 'share';
  static const String keyProcessText = 'processText';

  static const List<String> allKeys = [
    keyReplace,
    keyCopy,
    keyBookmark,
    keyHighlight,
    keyAloud,
    keyDict,
    keyExternalDict,
    keySearch,
    keyBrowser,
    keyShare,
    keyProcessText,
  ];

  static const List<String> defaultBar = [
    keyReplace,
    keyCopy,
    keyBookmark,
    keyHighlight,
    keyAloud,
  ];

  static const List<String> defaultMore = [
    keyDict,
    keyExternalDict,
    keySearch,
    keyBrowser,
    keyShare,
    keyProcessText,
  ];
}

/// 菜单分区结果
class TextSelectMenuPartition<T> {
  final List<T> bar;
  final List<T> more;

  const TextSelectMenuPartition({required this.bar, required this.more});
}
