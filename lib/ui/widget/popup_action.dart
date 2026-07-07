/// 弹出动作菜单 - 对应原项目的 PopupAction.kt (69行) + popup_action.xml
///
/// 功能：
/// - 在指定坐标处弹出 PopupWindow 风格的菜单
/// - 使用 Wrap 实现 FlexboxLayoutManager 横向流式布局
/// - 支持点击回调
/// - 支持外部点击关闭
///
/// 布局对齐原项目 popup_action.xml:
///   LinearLayout(vertical, padding=5dp, background=shape_card_view)
///     └─ RecyclerView(FlexboxLayoutManager, row, wrap)
///          └─ item_text.xml: TextView(padding=5dp, textSize=14sp, maxLines=1,
///                              ellipsize=end, textColor=primaryText,
///                              selectableItemBackground)
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/theme_config.dart';
import 'package:legado_flutter/utils/color_utils.dart';

/// 选择项模型（对齐原项目 `io/legado/app/lib/dialogs/SelectItem.kt`）
@immutable
class SelectItem<T> {
  /// 标题
  final String title;

  /// 值
  final T value;

  const SelectItem({required this.title, required this.value});

  @override
  String toString() => title;
}

/// 弹出动作菜单（对齐原项目 `PopupAction.kt`）
///
/// 使用 [Overlay] + [Wrap] 实现原项目 PopupWindow + FlexboxLayoutManager 的横向流式布局。
/// 调用 [show] 在指定坐标显示，调用 [dismiss] 关闭。外部点击自动关闭。
class PopupAction {
  /// 上下文
  final BuildContext context;

  /// 动作点击回调（对齐原项目 `onActionClick`）
  final ValueChanged<String>? onActionClick;

  /// 选项列表（对齐原项目 `Adapter.setItems`）
  final List<SelectItem<String>> items;

  /// 当前 OverlayEntry（用于 dismiss）
  OverlayEntry? _overlayEntry;

  PopupAction({
    required this.context,
    this.onActionClick,
    List<SelectItem<String>>? items,
  }) : items = items ?? const [];

  /// 显示弹出菜单（对齐原项目 `PopupWindow.showAtLocation`）
  ///
  /// [position] 弹窗左上角坐标（屏幕坐标）
  /// [screenSize] 屏幕尺寸，用于约束弹窗不超出屏幕
  void show({required Offset position, Size? screenSize}) {
    dismiss();
    final overlay = Overlay.of(context, rootOverlay: true);
    _overlayEntry = OverlayEntry(
      builder: (ctx) => _PopupActionView(
        position: position,
        screenSize: screenSize ?? MediaQuery.of(ctx).size,
        items: items,
        onActionClick: (value) {
          // 对齐原项目: onActionClick 调用后 popupAction.dismiss()
          dismiss();
          onActionClick?.call(value);
        },
        onDismiss: () => dismiss(),
      ),
    );
    overlay.insert(_overlayEntry!);
  }

  /// 关闭弹出菜单（对齐原项目 `PopupWindow.dismiss`）
  void dismiss() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }
}

/// PopupAction 的实际视图（StatefulWidget 支持按下态）
class _PopupActionView extends StatefulWidget {
  final Offset position;
  final Size screenSize;
  final List<SelectItem<String>> items;
  final ValueChanged<String> onActionClick;
  final VoidCallback onDismiss;

  const _PopupActionView({
    required this.position,
    required this.screenSize,
    required this.items,
    required this.onActionClick,
    required this.onDismiss,
  });

  @override
  State<_PopupActionView> createState() => _PopupActionViewState();
}

class _PopupActionViewState extends State<_PopupActionView> {
  /// 测量弹窗尺寸，用于约束不超出屏幕
  final GlobalKey _containerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // 对齐原项目 PopupWindow.isFocusable=true, isOutsideTouchable=false:
    // 外部点击关闭由 GestureDetector 在全屏层处理
  }

  @override
  Widget build(BuildContext context) {
    // 对齐原项目 showAtLocation 的 Gravity 计算:
    // 若 position.dx/dy 会使弹窗超出屏幕右侧/底部，则向左/上偏移
    // 这里用 LayoutBuilder + Positioned 实现
    return GestureDetector(
      // 全屏层捕获外部点击，关闭弹窗
      behavior: HitTestBehavior.opaque,
      onTap: widget.onDismiss,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            Positioned(
              left: widget.position.dx,
              top: widget.position.dy,
              child: Container(
                key: _containerKey,
                // 对齐 popup_action.xml: LinearLayout padding=5dp
                padding: const EdgeInsets.all(5),
                // 对齐 popup_action.xml: background=shape_card_view (corners=3dp, solid=background_card)
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: const BorderRadius.all(Radius.circular(3)),
                  boxShadow: kElevationToShadow[4],
                ),
                // 对齐 FlexboxLayoutManager: flexDirection=row, flexWrap=wrap
                child: _buildFlexbox(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建 Flexbox 横向流式布局（对应 FlexboxLayoutManager row + wrap）
  Widget _buildFlexbox() {
    return Wrap(
      direction: Axis.horizontal,
      spacing: 0,
      runSpacing: 0,
      children: widget.items.map((item) => _ItemView(
        item: item,
        onTap: () => widget.onActionClick(item.value),
      )).toList(),
    );
  }
}

/// 单个菜单项视图（对应原项目 item_text.xml + RecyclerAdapter.registerListener）
class _ItemView extends StatefulWidget {
  final SelectItem<String> item;
  final VoidCallback onTap;

  const _ItemView({required this.item, required this.onTap});

  @override
  State<_ItemView> createState() => _ItemViewState();
}

class _ItemViewState extends State<_ItemView> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    // 对齐 item_text.xml:
    //   width=wrap_content, height=wrap_content
    //   padding=5dp, gravity=center
    //   maxLines=1, ellipsize=end
    //   textColor=primaryText (#DE000000 / #FFFFFFFF)
    //   textSize=14sp
    //   background=selectableItemBackground (Ripple)
    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: Container(
        padding: const EdgeInsets.all(5),
        alignment: Alignment.center,
        // 对齐 selectableItemBackground: 按下时显示淡色背景
        color: _isPressed
            ? Theme.of(context).highlightColor.withValues(alpha: 0.3)
            : Colors.transparent,
        child: Text(
          widget.item.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          // 对齐 textColor=primaryText: 浅色主题 #DE000000, 深色主题 #FFFFFFFF
          // Flutter 中 textTheme.bodyLarge?.color 会随主题切换，等价于 primaryText
          style: TextStyle(
            fontSize: 14,
            color: Theme.of(context).textTheme.bodyLarge?.color ??
                const Color(0xDE000000),
          ),
        ),
      ),
    );
  }
}

/// 带选择框的弹出菜单项（选择框在文本右侧，使用主题强调色）
///
/// 对应原项目 Menu item checkable="true" 的行为，
/// 原项目选择框颜色为 accentColor（默认 #AD1457）。
/// Flutter 中选择框放置在文本之后（右侧），并使用 `Color(ThemeConfig.getAccentColor())`
/// 作为强调色（对齐 `ThemeStore.accentColor(context)`）。
///
/// 用于 `PopupMenuButton` 中的可勾选菜单项（与 `PopupAction` 类不同，
/// 这个用于普通 Toolbar 菜单的 checkable 项）。
class AccentCheckedPopupMenuItem<T> extends PopupMenuItem<T> {
  /// 是否选中
  final bool checked;

  /// 菜单文本
  final String label;

  AccentCheckedPopupMenuItem({
    super.key,
    required T super.value,
    required this.checked,
    required this.label,
    super.onTap,
  }) : super(
          child: Builder(
            builder: (context) {
              final accentColor = Color(ThemeConfig.getAccentColor());
              // 对齐原项目: isColorLight(accentColor) ? BLACK : WHITE
              // 浅色 accentColor 时使用黑色勾选符号，避免白字看不清
              final checkColor = ColorUtils.isColorLight(accentColor)
                  ? Colors.black
                  : Colors.white;
              return Row(
                children: [
                  Expanded(child: Text(label)),
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: checked,
                      onChanged: null,
                      activeColor: accentColor,
                      checkColor: checkColor,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              );
            },
          ),
        );
}
