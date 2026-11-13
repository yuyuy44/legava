/// 设置搜索结果定位与高亮
///
/// 上游 `ConfigActivity.scrollToPreference` 会滚动到具体 Preference。
/// 本端设置项是 6 个页面里 100+ 个手写 Widget，索引又是独立静态表；
/// 与其给每个控件手工加 key，这里让列表容器统一处理：
/// 搜索页把「目标标题的翻译文本」暂存到 [SettingsScrollTarget]，
/// [SettingsAnchorList] 构建时按标题匹配 children，滚动到该项并短暂高亮。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// 一次性的定位请求（搜索页 → 设置页）。
///
/// 用静态暂存而不是构造参数，是因为各设置页都是 const 构造且被多处复用，
/// 改签名会牵动「我的」页、封面子页等一堆跳转点。
class SettingsScrollTarget {
  SettingsScrollTarget._();

  static String? _pendingTag;
  static String? _pendingTitle;

  static void request({required String configTag, required String title}) {
    _pendingTag = configTag;
    _pendingTitle = title;
  }

  /// 取出目标并清空；只有请求的目标分类与当前页面一致才算命中。
  static String? consume(String configTag) {
    if (_pendingTag != configTag) return null;
    final title = _pendingTitle;
    _pendingTag = null;
    _pendingTitle = null;
    return title;
  }

  @visibleForTesting
  static void clearForTest() {
    _pendingTag = null;
    _pendingTitle = null;
  }
}

/// 收集一个设置项 Widget 里所有可见文本。
///
/// 只递归常见的无状态容器与列表项；`Builder` / `ValueListenableBuilder`
/// 之类需要 BuildContext 才能展开的包装器跳过（这类条目匹配不到时
/// 退化为不滚动，不会报错）。
@visibleForTesting
List<String> collectSettingsItemTexts(Widget widget) {
  final texts = <String>[];
  void add(Widget? w) {
    if (w == null) return;
    if (w is Text) {
      if (w.data != null) texts.add(w.data!);
      return;
    }
    if (w is ListTile) {
      add(w.title);
      add(w.subtitle);
      return;
    }
    if (w is SwitchListTile) {
      add(w.title);
      add(w.subtitle);
      return;
    }
    if (w is CheckboxListTile) {
      add(w.title);
      add(w.subtitle);
      return;
    }
    if (w is KeyedSubtree) {
      add(w.child);
      return;
    }
    if (w is Padding) {
      add(w.child);
      return;
    }
    if (w is SizedBox) {
      add(w.child);
      return;
    }
    if (w is Container) {
      add(w.child);
      return;
    }
    if (w is DecoratedBox) {
      add(w.child);
      return;
    }
    if (w is InkWell) {
      add(w.child);
      return;
    }
    if (w is GestureDetector) {
      add(w.child);
      return;
    }
    if (w is Column || w is Row || w is Wrap || w is Stack) {
      final children = switch (w) {
        Column() => w.children,
        Row() => w.children,
        Wrap() => w.children,
        Stack() => w.children,
        _ => const <Widget>[],
      };
      for (final child in children) {
        add(child);
      }
    }
  }

  add(widget);
  return texts;
}

/// 在设置项列表里找到标题对应的索引：先精确匹配，再退化为包含匹配。
/// 找不到返回 -1。
@visibleForTesting
int findSettingsAnchorIndex(List<Widget> children, String title) {
  if (title.isEmpty) return -1;
  for (var i = 0; i < children.length; i++) {
    if (collectSettingsItemTexts(children[i]).contains(title)) return i;
  }
  for (var i = 0; i < children.length; i++) {
    if (collectSettingsItemTexts(children[i]).any((t) => t.contains(title))) {
      return i;
    }
  }
  return -1;
}

/// 带定位能力的设置列表，替代各设置页的 `ListView(children: [...])`。
class SettingsAnchorList extends StatefulWidget {
  final List<Widget> children;
  final String configTag;
  final ScrollController? controller;

  const SettingsAnchorList({
    super.key,
    required this.children,
    required this.configTag,
    this.controller,
  });

  @override
  State<SettingsAnchorList> createState() => _SettingsAnchorListState();
}

class _SettingsAnchorListState extends State<SettingsAnchorList> {
  late List<GlobalKey> _itemKeys;
  String? _targetTitle;
  int _highlightIndex = -1;
  bool _highlight = false;
  Timer? _highlightTimer;

  @override
  void dispose() {
    // widget 销毁时取消高亮复位，避免遗留定时器
    _highlightTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _itemKeys = List<GlobalKey>.generate(
      widget.children.length,
      (_) => GlobalKey(),
    );
    _targetTitle = SettingsScrollTarget.consume(widget.configTag);
    if (_targetTitle != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  Future<void> _reveal() async {
    final title = _targetTitle;
    if (title == null || !mounted) return;
    final index = findSettingsAnchorIndex(widget.children, title);
    if (index < 0) return;
    final itemContext = _itemKeys[index].currentContext;
    if (itemContext != null) {
      await Scrollable.ensureVisible(
        itemContext,
        duration: const Duration(milliseconds: 300),
        alignment: 0.15,
      );
    }
    if (!mounted) return;
    setState(() {
      _highlightIndex = index;
      _highlight = true;
    });
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _highlight = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final highlightColor = Theme.of(context).colorScheme.primaryContainer;
    // 用 SingleChildScrollView + Column 而不是 ListView：ListView 懒加载，
    // 靠后的设置项在首帧根本没 build，Scrollable.ensureVisible 拿不到
    // currentContext 就无法滚动。设置页最多百来个轻量条目，一次构建
    // 的代价可以接受，换来的是「任何位置都能精确定位」。
    return SingleChildScrollView(
      controller: widget.controller,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < widget.children.length; i++)
            KeyedSubtree(
              key: _itemKeys[i],
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                color: _highlight && i == _highlightIndex
                    ? highlightColor.withValues(alpha: 0.7)
                    : Colors.transparent,
                child: widget.children[i],
              ),
            ),
        ],
      ),
    );
  }
}
