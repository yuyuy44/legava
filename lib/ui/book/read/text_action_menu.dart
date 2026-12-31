import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:legava/constants/prefer_key.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/text_select_menu_config.dart';
import 'package:legava/utils/string_extensions.dart'; // isAbsUrl

/// 文本操作菜单 - 对应原 Android 项目的 TextActionMenu.kt
///
/// 提供文本选择后的操作菜单，包括：复制、书签、朗读、字典、替换、
/// 全文搜索、浏览器搜索、分享等功能。
/// 支持展开/折叠切换，以及根据选区位置智能定位弹出窗口。
class TextActionMenu {
  OverlayEntry? _overlayEntry;
  bool _isShowing = false;

  /// 选中的文本
  final String selectedText;

  /// 回调接口 - 对应原项目 CallBack
  final TextActionMenuCallback callback;

  /// 是否展开文本菜单 - 对应原项目 expandTextMenu
  bool get _expandTextMenu =>
      AppConfig.instance.prefs.getBool(PreferKey.expandTextMenu) ?? false;

  TextActionMenu({required this.selectedText, required this.callback});

  bool get isShowing => _isShowing;

  /// 显示文本操作菜单 - 对应原项目 show()
  ///
  /// [overlayState] Overlay状态
  /// [selectionRect] 选区在屏幕上的位置
  /// [viewportHeight] 视口高度（对应原项目 windowHeight）
  void show(
    OverlayState overlayState,
    Rect selectionRect, {
    double viewportHeight = 0,
  }) {
    dismiss();
    _isShowing = true;

    _overlayEntry = OverlayEntry(
      builder: (context) {
        return _TextActionMenuWidget(
          selectedText: selectedText,
          expandTextMenu: _expandTextMenu,
          selectionRect: selectionRect,
          viewportHeight: viewportHeight,
          onAction: _handleAction,
          onDismiss: dismiss,
        );
      },
    );

    try {
      overlayState.insert(_overlayEntry!);
    } catch (e) {
      _isShowing = false;
      _overlayEntry = null;
    }
  }

  /// 关闭菜单 - 对应原项目 dismiss()
  void dismiss() {
    if (_overlayEntry != null) {
      _overlayEntry!.remove();
      _overlayEntry = null;
    }
    _isShowing = false;
  }

  /// 更新菜单 - 对应原项目 upMenu()
  void upMenu(
    OverlayState overlayState,
    Rect selectionRect, {
    double viewportHeight = 0,
  }) {
    if (_isShowing) {
      dismiss();
      show(overlayState, selectionRect, viewportHeight: viewportHeight);
    }
  }

  /// 处理菜单项点击 - 对应原项目 onMenuItemSelected + CallBack.onMenuItemSelected
  void _handleAction(TextAction action) {
    // 先让外部处理，如果外部返回 true 则不再内部处理
    final handled = callback.onMenuItemSelected(action);
    if (!handled) {
      _onMenuItemSelected(action);
    }
    callback.onMenuActionFinally();
  }

  /// 内部处理菜单项 - 对应原项目 onMenuItemSelected()
  void _onMenuItemSelected(TextAction action) {
    switch (action) {
      case TextAction.copy:
        unawaited(Clipboard.setData(ClipboardData(text: selectedText)));
        break;
      case TextAction.share:
        unawaited(SharePlus.instance.share(ShareParams(text: selectedText)));
        break;
      case TextAction.browser:
        unawaited(_openInBrowser());
        break;
      // 其他操作由外部 callback 处理
      // 平台差异：原项目在 default 分支处理第三方 app 文本处理菜单（item.intent），
      // 通过 Intent.EXTRA_PROCESS_TEXT 将选中文本传递给第三方 app，
      // 此功能为 Android 特有，iOS/Windows 平台无对应机制，Flutter 无法直接实现。
      default:
        break;
    }
  }

  /// 在浏览器中搜索 - 对应原项目 menu_browser
  ///
  /// 原项目使用 Intent.ACTION_WEB_SEARCH 调用系统默认搜索引擎，
  /// Flutter 无法直接调用系统搜索引擎，暂使用 Google 作为默认搜索引擎。
  // 平台差异：原项目使用 Intent.ACTION_WEB_SEARCH 系统搜索选择，
  // Flutter 应支持可配置的搜索引擎或调用系统搜索，目前硬编码 Google
  Future<void> _openInBrowser() async {
    final text = selectedText.trim();
    try {
      Uri url;
      if (_isAbsUrl(text)) {
        // 对应原项目: Intent(Intent.ACTION_VIEW).apply { data = Uri.parse(callBack.selectedText) }
        url = Uri.parse(text);
      } else {
        // 对应原项目: Intent(Intent.ACTION_WEB_SEARCH).apply { putExtra(SearchManager.QUERY, callBack.selectedText) }
        // Flutter 无法使用 ACTION_WEB_SEARCH，暂用 Google 搜索替代
        url = Uri.parse(
          'https://www.google.com/search?q=${Uri.encodeComponent(text)}',
        );
      }
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      // 对应原项目 toastOnUi
    }
  }

  /// 检查是否为绝对 URL - 对应原项目 TextActionMenu.kt Line 219: selectedText.isAbsUrl()
  ///
  /// 原项目就是 http/https 前缀判断（大小写不敏感），不是校验完整 URL 形状的正则。
  bool _isAbsUrl(String text) => text.isAbsUrl();
}

/// 菜单操作枚举 - 对应原项目菜单项 ID
enum TextAction {
  /// 替换 - menu_replace
  replace,

  /// 复制 - menu_copy
  copy,

  /// 书签 - menu_bookmark
  bookmark,

  /// 朗读 - menu_aloud
  aloud,

  /// 字典 - menu_dict
  dict,

  /// 应用辞典（ColorDict / GoldenDict）- menu_external_dict
  externalDict,

  /// 全文搜索 - menu_search_content
  searchContent,

  /// 浏览器搜索 - menu_browser
  browser,

  /// 分享 - menu_share_str
  share,

  /// 高亮（手动划线） - menu_highlight
  ///
  /// 加在枚举末尾而非按菜单顺序插入，避免改变既有成员的序号：菜单显示顺序
  /// 由 [allMenuItems] 决定，与枚举序号无关。
  highlight,
}

/// 回调接口 - 对应原项目 TextActionMenu.CallBack
abstract class TextActionMenuCallback {
  /// 当前选中的文本
  String get selectedText;

  /// 菜单项被选中回调，返回 true 表示已处理，不再内部处理
  /// 对应原项目 CallBack.onMenuItemSelected
  bool onMenuItemSelected(TextAction action);

  /// 菜单操作结束回调 - 对应原项目 CallBack.onMenuActionFinally
  void onMenuActionFinally();
}

/// TextAction 到配置 key 的映射（对应原项目 TextSelectMenuItem.key）
const _actionToKey = <TextAction, String>{
  TextAction.replace: TextSelectMenuConfig.keyReplace,
  TextAction.copy: TextSelectMenuConfig.keyCopy,
  TextAction.bookmark: TextSelectMenuConfig.keyBookmark,
  TextAction.highlight: TextSelectMenuConfig.keyHighlight,
  TextAction.aloud: TextSelectMenuConfig.keyAloud,
  TextAction.dict: TextSelectMenuConfig.keyDict,
  TextAction.externalDict: TextSelectMenuConfig.keyExternalDict,
  TextAction.searchContent: TextSelectMenuConfig.keySearch,
  TextAction.browser: TextSelectMenuConfig.keyBrowser,
  TextAction.share: TextSelectMenuConfig.keyShare,
};

/// 配置 key 到 TextAction 的反向映射（供测试使用）
const keyToAction = <String, TextAction>{
  TextSelectMenuConfig.keyReplace: TextAction.replace,
  TextSelectMenuConfig.keyCopy: TextAction.copy,
  TextSelectMenuConfig.keyBookmark: TextAction.bookmark,
  TextSelectMenuConfig.keyHighlight: TextAction.highlight,
  TextSelectMenuConfig.keyAloud: TextAction.aloud,
  TextSelectMenuConfig.keyDict: TextAction.dict,
  TextSelectMenuConfig.keyExternalDict: TextAction.externalDict,
  TextSelectMenuConfig.keySearch: TextAction.searchContent,
  TextSelectMenuConfig.keyBrowser: TextAction.browser,
  TextSelectMenuConfig.keyShare: TextAction.share,
};

/// 菜单项数据
class _MenuItemData {
  final TextAction action;

  /// i18n key（对应 assets/i18n/*.json 中的字符串资源名）
  final String labelKey;
  final IconData icon;

  const _MenuItemData({
    required this.action,
    required this.labelKey,
    required this.icon,
  });
}

@visibleForTesting
/// 所有菜单项 - 对应原项目 content_select_action.xml 中的菜单项顺序
///
/// 原项目在 init 中通过 onInitializeMenu(otherMenu) 动态添加第三方 app 文本处理菜单
/// （createProcessTextIntent + getSupportedActivities + createProcessTextIntentForResolveInfo），
/// 使用 Intent.ACTION_PROCESS_TEXT 查询系统中可处理文本的 app 并添加为菜单项。
// 平台差异：第三方 app 文本处理菜单为 Android 特有功能（依赖 PackageManager.queryIntentActivities
// 和 Intent.ACTION_PROCESS_TEXT），iOS/Windows 平台无对应机制，Flutter 无法直接实现。
/// 当前仅包含原项目 content_select_action.xml 中定义的静态菜单项。
const allMenuItems = [
  _MenuItemData(
    action: TextAction.replace,
    labelKey: 'replace',
    icon: Icons.find_replace,
  ),
  _MenuItemData(
    action: TextAction.copy,
    labelKey: 'copy_label',
    icon: Icons.copy,
  ),
  _MenuItemData(
    action: TextAction.bookmark,
    labelKey: 'bookmark',
    icon: Icons.bookmark_add,
  ),
  // 对应原项目 menu_highlight
  _MenuItemData(
    action: TextAction.highlight,
    labelKey: 'highlight',
    icon: Icons.border_color,
  ),
  _MenuItemData(
    action: TextAction.aloud,
    labelKey: 'read_aloud',
    icon: Icons.volume_up,
  ),
  _MenuItemData(
    action: TextAction.dict,
    labelKey: 'dict',
    icon: Icons.menu_book,
  ),
  _MenuItemData(
    action: TextAction.externalDict,
    labelKey: 'external_dict',
    icon: Icons.translate,
  ),
  _MenuItemData(
    action: TextAction.searchContent,
    labelKey: 'search_content',
    icon: Icons.search,
  ),
  _MenuItemData(
    action: TextAction.browser,
    labelKey: 'browser',
    icon: Icons.language,
  ),
  _MenuItemData(action: TextAction.share, labelKey: 'share', icon: Icons.share),
];

/// 文本操作菜单 Widget - 对应原项目 popup_action_menu.xml 布局
class _TextActionMenuWidget extends StatefulWidget {
  final String selectedText;
  final bool expandTextMenu;
  final Rect selectionRect;
  final double viewportHeight;
  final ValueChanged<TextAction> onAction;
  final VoidCallback onDismiss;

  const _TextActionMenuWidget({
    required this.selectedText,
    required this.expandTextMenu,
    required this.selectionRect,
    required this.viewportHeight,
    required this.onAction,
    required this.onDismiss,
  });

  @override
  State<_TextActionMenuWidget> createState() => _TextActionMenuWidgetState();
}

class _TextActionMenuWidgetState extends State<_TextActionMenuWidget> {
  /// 是否显示更多菜单 - 对应原项目 recyclerViewMore.isVisible
  bool _showMore = false;

  /// 朗读模式 - 对应原项目 AppConfig.contentSelectSpeakMod
  /// 0: 朗读选择内容, 1: 从选择的地方开始一直朗读
  int _contentSelectSpeakMod = 0;

  /// 浮动条菜单项（由配置决定）
  late List<_MenuItemData> _barItems;

  /// 「更多」分组菜单项（由配置决定）
  late List<_MenuItemData> _moreItems;

  @override
  void initState() {
    super.initState();
    _contentSelectSpeakMod =
        AppConfig.instance.prefs.getInt(PreferKey.contentSelectSpeakMod) ?? 0;
    _partitionMenuItems();
  }

  /// 根据配置分区菜单项（对应原项目 buildPartition）
  void _partitionMenuItems() {
    final configJson = AppConfig.instance.textSelectMenuConfig;
    final config = configJson.isEmpty
        ? TextSelectMenuConfig.migrateFrom(widget.expandTextMenu)
        : TextSelectMenuConfig.fromJson(configJson);

    final builtInItems = <String, _MenuItemData>{
      for (final item in allMenuItems)
        if (_actionToKey.containsKey(item.action))
          _actionToKey[item.action]!: item,
    };

    final partition = config.partitionItems<_MenuItemData>(
      builtInItems: builtInItems,
      processTextItems: const [],
      allItems: allMenuItems,
    );

    _barItems = partition.bar;
    _moreItems = partition.more;
  }

  /// 计算弹出菜单位置 - 对应原项目 show() 中的定位逻辑
  _MenuPosition _calculateMenuPosition() {
    final selectionRect = widget.selectionRect;
    final expandTextMenu = widget.expandTextMenu;

    final double menuHeight = expandTextMenu ? 100.0 : 52.0;
    final double menuWidth = expandTextMenu ? 360.0 : 280.0;
    final screenSize = MediaQuery.of(context).size;
    final screenWidth = screenSize.width;
    final screenHeight = widget.viewportHeight > 0
        ? widget.viewportHeight
        : screenSize.height;

    double left =
        (selectionRect.left + selectionRect.right) / 2 - menuWidth / 2;
    double top;

    final spaceAbove = selectionRect.top;
    final spaceBelow = screenHeight - selectionRect.bottom;

    if (spaceAbove > menuHeight + 8) {
      top = selectionRect.top - menuHeight - 4;
    } else if (spaceBelow > menuHeight + 8) {
      top = selectionRect.bottom + 4;
    } else {
      top = (screenHeight - menuHeight) / 2;
    }

    if (left + menuWidth > screenWidth - 8) {
      left = screenWidth - menuWidth - 8;
    }
    if (left < 8) {
      left = 8;
    }
    if (top < 8) {
      top = 8;
    }
    if (top + menuHeight > screenHeight - 8) {
      top = screenHeight - menuHeight - 8;
    }

    return _MenuPosition(left: left, top: top);
  }

  /// 处理菜单项点击 - 对应原项目 Adapter.registerListener
  void _onItemTap(TextAction action) {
    widget.onAction(action);
  }

  /// 处理朗读按钮长按 - 对应原项目长按朗读按钮切换模式
  void _onAloudLongPress() {
    setState(() {
      if (_contentSelectSpeakMod == 0) {
        _contentSelectSpeakMod = 1;
        unawaited(
          AppConfig.instance.prefs.setInt(PreferKey.contentSelectSpeakMod, 1),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('switch_aloud_from_selection'.getString(context)),
            duration: const Duration(seconds: 1),
          ),
        );
      } else {
        _contentSelectSpeakMod = 0;
        unawaited(
          AppConfig.instance.prefs.setInt(PreferKey.contentSelectSpeakMod, 0),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('switch_aloud_selection'.getString(context)),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    });
  }

  /// 切换更多菜单 - 对应原项目 ivMenuMore.setOnClickListener
  void _toggleMore() {
    setState(() {
      _showMore = !_showMore;
    });
  }

  @override
  Widget build(BuildContext context) {
    final position = _calculateMenuPosition();

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: widget.onDismiss,
              behavior: HitTestBehavior.translucent,
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            left: position.left,
            top: position.top,
            child: _buildMenu(context),
          ),
        ],
      ),
    );
  }

  /// 构建菜单 - 对应原项目 popup_action_menu.xml
  Widget _buildMenu(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(8),
      color: colorScheme.surface,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.3),
          ),
        ),
        child: widget.expandTextMenu
            ? _buildExpandedMenu(context)
            : _buildCollapsedMenu(context),
      ),
    );
  }

  /// 构建展开模式菜单 - 对应原项目 expandTextMenu == true
  /// 所有菜单项在一行中显示（使用 Wrap 自动换行）
  Widget _buildExpandedMenu(BuildContext context) {
    return Wrap(
      runSpacing: 0,
      children: _barItems.map((item) {
        return _buildMenuItem(
          context: context,
          item: item,
          isAloud: item.action == TextAction.aloud,
        );
      }).toList(),
    );
  }

  /// 构建折叠模式菜单 - 对应原项目 expandTextMenu == false
  /// 显示浮动条项 + 更多按钮，点击更多显示剩余项
  Widget _buildCollapsedMenu(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 主菜单行 - 对应原项目 recyclerView
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ..._barItems.map((item) {
              return _buildMenuItem(
                context: context,
                item: item,
                isAloud: item.action == TextAction.aloud,
              );
            }),
            // 更多按钮 - 对应原项目 ivMenuMore
            if (_moreItems.isNotEmpty) _buildMoreButton(context),
          ],
        ),

        // 更多菜单 - 对应原项目 recyclerViewMore
        if (_showMore && _moreItems.isNotEmpty)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _moreItems.map((item) {
              return _buildMenuItem(
                context: context,
                item: item,
                isAloud: item.action == TextAction.aloud,
                isVertical: true,
              );
            }).toList(),
          ),
      ],
    );
  }

  /// 构建单个菜单项 - 对应原项目 item_text.xml
  Widget _buildMenuItem({
    required BuildContext context,
    required _MenuItemData item,
    bool isAloud = false,
    bool isVertical = false,
  }) {
    final theme = Theme.of(context);
    final textStyle = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurface,
    );

    Widget child = InkWell(
      onTap: () => _onItemTap(item.action),
      onLongPress: isAloud ? _onAloudLongPress : null,
      borderRadius: BorderRadius.circular(4),
      child: isVertical
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(item.icon, size: 18, color: theme.colorScheme.onSurface),
                  const SizedBox(width: 8),
                  Text(item.labelKey.getString(context), style: textStyle),
                ],
              ),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(item.icon, size: 20, color: theme.colorScheme.onSurface),
                  const SizedBox(height: 2),
                  Text(
                    item.labelKey.getString(context),
                    style: textStyle?.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
    );

    return child;
  }

  /// 构建更多按钮 - 对应原项目 ivMenuMore
  Widget _buildMoreButton(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: _toggleMore,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _showMore ? Icons.arrow_back : Icons.more_vert,
              size: 20,
              color: theme.colorScheme.onSurface,
            ),
            const SizedBox(height: 2),
            Text(
              _showMore
                  ? 'back'.getString(context)
                  : 'label_more'.getString(context),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 菜单位置
class _MenuPosition {
  final double left;
  final double top;

  const _MenuPosition({required this.left, required this.top});
}
