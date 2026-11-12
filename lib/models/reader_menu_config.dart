import 'dart:convert';

/// 阅读页溢出菜单的动作定义
///
/// 对应上游 `ui/book/read/ReaderMenuItem.kt`：一个**逻辑动作**可能对应
/// 多个菜单项（典型是 `replace` → 启用替换 + 手动替换规则），
/// 配置按逻辑动作保存，渲染时再展开成具体菜单项。
enum ReaderMenuVisibility {
  /// 始终可见
  always,

  /// 仅在线书籍（上游 menu_group_on_line）
  onlineOnly,

  /// 仅书架中且 WebDAV 可用（上游 menu_get_progress / cover_progress）
  syncProgress,

  /// 仅 EPUB（上游 menu_group_epub）
  epubOnly,
}

class ReaderMenuItemDef {
  const ReaderMenuItemDef({
    required this.key,
    required this.labelKey,
    required this.values,
    this.checkable = false,
    this.visibility = ReaderMenuVisibility.always,
  });

  /// 稳定逻辑键，与上游 `ReaderMenuItem.key` 一致
  final String key;

  /// 文案 key
  final String labelKey;

  /// 展开后对应的 PopupMenu value（顺序即渲染顺序）
  final List<String> values;

  /// 是否为可勾选项（渲染成带勾选状态的菜单项）
  final bool checkable;

  final ReaderMenuVisibility visibility;
}

/// 阅读菜单分区与顺序
///
/// 对应上游 `help/ReaderMenuConfig.kt`：`primary` 是一级菜单，`more` 收进
/// 「更多」子菜单。当前书籍用不到的动作渲染时直接省略，但**保留在配置里**，
/// 这样换一本书仍能沿用同一份偏好，不需要迁移。
class ReaderMenuConfig {
  const ReaderMenuConfig({this.primary = const [], this.more = const []});

  final List<String> primary;
  final List<String> more;

  /// 上游 `ReaderMenuItem.entries` 的顺序
  static const List<ReaderMenuItemDef> allItems = [
    ReaderMenuItemDef(
      key: 'bookmark',
      labelKey: 'bookmark_add',
      values: ['add_bookmark'],
    ),
    ReaderMenuItemDef(
      key: 'highlightRule',
      labelKey: 'highlight_rule',
      values: ['highlight_rule'],
    ),
    ReaderMenuItemDef(
      key: 'editContent',
      labelKey: 'edit_content',
      values: ['edit_content'],
    ),
    ReaderMenuItemDef(
      key: 'pageAnim',
      labelKey: 'page_anim',
      values: ['page_anim'],
    ),
    ReaderMenuItemDef(
      key: 'getProgress',
      labelKey: 'get_progress',
      values: ['get_progress'],
      visibility: ReaderMenuVisibility.syncProgress,
    ),
    ReaderMenuItemDef(
      key: 'coverProgress',
      labelKey: 'cover_progress',
      values: ['cover_progress'],
      visibility: ReaderMenuVisibility.syncProgress,
    ),
    ReaderMenuItemDef(
      key: 'reverseContent',
      labelKey: 'reverse_content',
      values: ['reverse_content'],
      visibility: ReaderMenuVisibility.onlineOnly,
    ),
    ReaderMenuItemDef(
      key: 'simulatedReading',
      labelKey: 'simulated_reading_label',
      values: ['simulated_reading'],
    ),
    ReaderMenuItemDef(
      key: 'replace',
      labelKey: 'replace_rule',
      values: ['toggle_replace', 'manual_replace_rule'],
      checkable: true,
    ),
    ReaderMenuItemDef(
      key: 'sameTitleRemoved',
      labelKey: 'same_title_removed',
      values: ['same_title_removed'],
      checkable: true,
    ),
    ReaderMenuItemDef(
      key: 'reSegment',
      labelKey: 're_segment',
      values: ['re_segment'],
      checkable: true,
    ),
    ReaderMenuItemDef(
      key: 'delRubyTag',
      labelKey: 'del_ruby_tag',
      values: ['del_ruby_tag'],
      checkable: true,
      visibility: ReaderMenuVisibility.epubOnly,
    ),
    ReaderMenuItemDef(
      key: 'delHTag',
      labelKey: 'del_h_tag',
      values: ['del_h_tag'],
      checkable: true,
      visibility: ReaderMenuVisibility.epubOnly,
    ),
    ReaderMenuItemDef(
      key: 'imageStyle',
      labelKey: 'image_style',
      values: ['image_style'],
    ),
    ReaderMenuItemDef(
      key: 'reimportSource',
      labelKey: 'reimport_source',
      values: ['reimport_source'],
      visibility: ReaderMenuVisibility.onlineOnly,
    ),
    ReaderMenuItemDef(
      key: 'updateToc',
      labelKey: 'update_toc',
      values: ['update_toc'],
    ),
    ReaderMenuItemDef(
      key: 'effectiveReplaces',
      labelKey: 'effective_replaces',
      values: ['effective_replaces'],
    ),
    ReaderMenuItemDef(key: 'log', labelKey: 'log', values: ['log']),
    ReaderMenuItemDef(key: 'help', labelKey: 'help', values: ['help']),
  ];

  static final List<String> allKeys = allItems
      .map((item) => item.key)
      .toList(growable: false);

  static final Map<String, ReaderMenuItemDef> byKey = {
    for (final item in allItems) item.key: item,
  };

  /// 默认全部放在一级菜单（上游 `default() = ReaderMenuConfig(primary = ALL_KEYS)`）
  factory ReaderMenuConfig.defaultConfig() =>
      ReaderMenuConfig(primary: List<String>.from(allKeys));

  /// 去重、剔除非已知键，未出现的新动作补到一级菜单末尾
  ///
  /// 与上游 `normalized()` 逐条对应。
  ReaderMenuConfig normalized({List<String>? knownKeys}) {
    final known = (knownKeys ?? allKeys).toSet();
    final seen = <String>{};
    final normalizedPrimary = <String>[];
    final normalizedMore = <String>[];
    for (final key in primary) {
      if (known.contains(key) && seen.add(key)) normalizedPrimary.add(key);
    }
    for (final key in more) {
      if (known.contains(key) && seen.add(key)) normalizedMore.add(key);
    }
    for (final key in (knownKeys ?? allKeys)) {
      if (seen.add(key)) normalizedPrimary.add(key);
    }
    return ReaderMenuConfig(primary: normalizedPrimary, more: normalizedMore);
  }

  /// 当前书籍下可见的一级/更多动作
  ///
  /// [visible] 由调用方按书籍状态计算，避免模型层依赖 UI。
  ({List<ReaderMenuItemDef> primary, List<ReaderMenuItemDef> more}) resolve(
    bool Function(ReaderMenuItemDef item) visible,
  ) {
    final config = normalized();
    List<ReaderMenuItemDef> pick(List<String> keys) {
      final result = <ReaderMenuItemDef>[];
      for (final key in keys) {
        final item = byKey[key];
        if (item != null && visible(item)) result.add(item);
      }
      return result;
    }
    return (
      primary: pick(config.primary),
      more: pick(config.more),
    );
  }

  /// 勾选状态 + 拖动排序后的新配置
  ///
  /// [orderedKeys] 是列表当前顺序，[primaryKeys] 是其中被勾为一级的键。
  factory ReaderMenuConfig.fromOrdered({
    required List<String> orderedKeys,
    required Set<String> primaryKeys,
  }) {
    return ReaderMenuConfig(
      primary: [
        for (final key in orderedKeys)
          if (primaryKeys.contains(key)) key,
      ],
      more: [
        for (final key in orderedKeys)
          if (!primaryKeys.contains(key)) key,
      ],
    ).normalized();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'primary': primary,
    'more': more,
  };

  factory ReaderMenuConfig.fromJson(Object? value) {
    if (value is String) {
      if (value.trim().isEmpty) return ReaderMenuConfig.defaultConfig();
      try {
        return ReaderMenuConfig.fromJson(jsonDecode(value));
      } catch (_) {
        return ReaderMenuConfig.defaultConfig();
      }
    }
    if (value is Map) {
      List<String> read(String key) {
        final raw = value[key];
        if (raw is! List) return const [];
        return [
          for (final item in raw)
            if (item is String) item,
        ];
      }

      return ReaderMenuConfig(
        primary: read('primary'),
        more: read('more'),
      ).normalized();
    }
    return ReaderMenuConfig.defaultConfig();
  }

  String toJsonString() => jsonEncode(toJson());

  @override
  bool operator ==(Object other) =>
      other is ReaderMenuConfig &&
      _listEquals(other.primary, primary) &&
      _listEquals(other.more, more);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(primary),
    Object.hashAll(more),
  );

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
