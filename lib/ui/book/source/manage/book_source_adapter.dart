import 'package:legava/generated/i18n_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/entities/book_source_part.dart';
import 'package:legava/models/debug.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/ui/widget/recycler/drag_select_touch_helper.dart';

/// 书源列表项 - 对应原 Android 项目的 BookSourceAdapter.kt
///
/// 拖拽与多选的区域分离设计（对齐原项目 ItemTouchHelper + DragSelectTouchHelper 协作）：
///
/// 非多选模式：
/// - dragHandle 区域（文字前方矩形，56dp 宽，高度撑满 item）→ 长按触发拖拽排序
/// - 其余区域（书名 + 右侧控件）→ 长按进入多选模式，点击跳转编辑
///
/// 多选模式（长按进入后）：
/// - CheckBox 区域（替代 dragHandle 位置）→ 点击切换选中状态
/// - 其余区域 → 点击切换选中状态
///
/// 关键实现：
/// - IntrinsicHeight 包裹 Row，给 Sliver 中的 Row 提供明确高度约束，
///   使 CrossAxisAlignment.stretch 能正常工作（避免 unbounded 高度导致卡死）
/// - InkWell 只包裹"其余区域"，不覆盖 dragHandle/CheckBox 区域，避免手势冲突
class BookSourceItem extends StatelessWidget {
  final BookSourcePart source;
  final bool isSelected;
  final bool showSourceHost;
  final bool isHeader; // 是否为分组头部项（对应原项目 Line 300-305）
  final bool isDragEnabled; // 是否可拖拽（仅在手动排序模式下）
  // 是否处于多选模式：true 时显示 CheckBox（替代 dragHandle），对齐原项目
  // "长按进入多选模式再显示多选框"的设计
  final bool isMultiSelectMode;
  // item 在 SliverReorderableList 中的索引，供 dragHandle 区域的
  // ReorderableDragStartListener 使用（仅 useExternalDragHandle=true 时使用）
  final int index;
  final ValueChanged<bool>? onEnabledChanged;
  final ValueChanged<bool>? onSelectionChanged; // CheckBox 选中变化回调
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onEdit;
  final VoidCallback? onMoreActions;

  /// 书架使用数量（对应上游 bookshelfCounts，0 不显示）
  final int bookshelfCount;

  /// 检验状态（'passed' | 'failed' | null，对应上游 showSourceCheckStatus）
  final String? checkStatus;

  /// 该书源是否在本批校验的待处理队列里（等待中或校验中）
  ///
  /// 决定这一行是否显示进度条。不能用全局 `Debug.isChecking`——
  /// 那样只要有一批在跑，所有行都会转圈。
  final bool isPendingCheck;

  /// 点击校验状态小字时的回调（查看完整错误）
  final VoidCallback? onStatusTap;

  const BookSourceItem({
    super.key,
    required this.source,
    this.isSelected = false,
    this.showSourceHost = false,
    this.isHeader = false,
    this.isDragEnabled = false,
    this.isMultiSelectMode = false,
    this.index = -1,
    this.onEnabledChanged,
    this.onSelectionChanged,
    this.onTap,
    this.onLongPress,
    this.onEdit,
    this.onMoreActions,
    this.bookshelfCount = 0,
    this.checkStatus,
    this.isPendingCheck = false,
    this.onStatusTap,
  });

  @override
  Widget build(BuildContext context) {
    // 获取校验状态消息（对应原项目 upCheckSourceMessage）：
    // 实时消息只在校验会话进行中显示；校验完成后由持久化的检验状态接管，
    // 否则最后一条调试消息会一直挂在源条目里，盖住「校验成功/失败」。
    final debugMessage = Debug.isChecking
        ? (Debug.debugMessageMap[source.bookSourceUrl] ?? '')
        : '';
    final hasFinalMessage = _containsFinalMessage(debugMessage);
    final showDebugMessage = debugMessage.isNotEmpty;
    // 只有**本批里尚未结束**的书源才显示进度条。
    // 之前用的是全局 Debug.isChecking：只要有一批在跑，
    // 列表里每一行都会转圈，看起来像"全部书源都在校验"。
    final showProgressBar =
        !hasFinalMessage && debugMessage.isEmpty && isPendingCheck;
    final theme = Theme.of(context);

    // 状态色：通过=绿，不可校验=中性，**失败**才用红色。
    // 之前 showDebugMessage 分支无差别用 error 色，
    // 于是「校验成功」也被显示成红色。
    final statusColor = switch (checkStatus) {
      'passed' => Colors.green,
      // 不可校验不是错误，用次级文字色
      'uncheckable' => theme.colorScheme.onSurfaceVariant,
      _ => theme.colorScheme.error,
    };

    // 次级行：优先调试消息，其次检验状态（对应上游 iv_debug_text）
    //
    // 保留开头的 `[mm:ss.SSS]`：上游 Debug.kt 就是
    // `debugMessageMap[sourceUrl] = "$time $printMsg"`，
    // 列表小字带耗时前缀是其原始形态。
    final Widget? rawStatusLine = showDebugMessage
        ? Text(
            debugMessage,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: statusColor),
          )
        : checkStatus != null
        ? Text(
            switch (checkStatus) {
              'passed' => AppI18n.t('source_check_passed'),
              'uncheckable' => AppI18n.t('source_check_uncheckable'),
              _ => AppI18n.t('source_check_failed'),
            },
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: statusColor),
          )
        : null;

    // 状态小字可点开看完整错误：列表里只能显示一行，
    // 而「校验失败」的真实原因往往被截断
    final Widget? statusLine = rawStatusLine == null || onStatusTap == null
        ? rawStatusLine
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onStatusTap,
            child: rawStatusLine,
          );

    // Material 提供整个 item 的背景色（含 dragHandle/CheckBox 区域）
    return Material(
      color: isSelected
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 主机名显示（作为独立行，对应原项目 Line 247-254）
          if (showSourceHost && isHeader)
            Padding(
              padding: const EdgeInsets.only(top: 8.0, bottom: 8.0, left: 16.0),
              child: Text(
                _getSourceHost(source.bookSourceUrl),
                // 主机名取自书源 URL，长度不可控，窄屏下需截断避免溢出报错
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          // IntrinsicHeight 给 Row 提供明确的高度约束，
          // 使 CrossAxisAlignment.stretch 能在 Sliver 中正常工作
          // （Sliver 的垂直约束是 unbounded 的，stretch 无 IntrinsicHeight 会卡死）
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 左侧区域（文字前方的矩形，高度撑满 item）：
                // - 多选模式：显示 CheckBox（点击切换选中）
                // - 非多选模式 + 可拖拽：显示 dragHandle（长按触发拖拽排序）
                // - 非多选模式 + 不可拖拽：不显示
                if (isMultiSelectMode)
                  Container(
                    width: 56,
                    alignment: Alignment.center,
                    child: Checkbox(
                      value: isSelected,
                      onChanged: (value) =>
                          onSelectionChanged?.call(value ?? false),
                    ),
                  )
                else if (isDragEnabled)
                  // 手柄专用 ReorderableDragStartListener：按下即拖，
                  // 不用 Delayed 版本（长按 ~500ms 才响应，≡ 区域体感迟钝）。
                  // 加宽到 64dp / 图标 28px 扩大触控目标，对齐 Material
                  // 48dp 最小触控目标并留余量。
                  ReorderDragHandle(
                    index: index,
                    enabled: isDragEnabled,
                    child: Container(
                      width: 64,
                      alignment: Alignment.center,
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.6),
                      child: Icon(
                        Icons.drag_handle,
                        size: 28,
                        color: theme.colorScheme.outline,
                      ),
                    ),
                  ),
                // 其余区域：InkWell 只包裹此部分，提供点击/长按水波纹
                // 长按此区域 → onLongPress 进入多选模式（非多选模式下）
                // 点击此区域 → 跳转编辑 / 多选模式下切换选中
                Expanded(
                  child: InkWell(
                    onTap: onTap,
                    onLongPress: onLongPress,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16.0,
                        vertical: 8.0,
                      ),
                      child: Row(
                        children: [
                          // 书源名称和分组（对应原项目 cb_book_source）
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  source.getDisPlayNameGroup(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyLarge,
                                ),
                                // 调试消息 / 检验状态（对应原项目 iv_debug_text
                                // 与上游 showSourceCheckStatus；Dart 集合 if 不支持
                                // else if 链，故先计算再条件插入）
                                ?statusLine,
                                // 书架使用数量（对应上游书架使用数量实时显示）
                                if (bookshelfCount > 0)
                                  Text(
                                    I18nFmt.sourceUseCountArg(bookshelfCount),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                          // ---- 标志区：紧贴开关左侧（对应原项目 tv_js_badge
                          // 的 constraintRight_toLeftOf="@id/swt_enabled"）----

                          // JS 单文件源徽标（对应原项目 tv_js_badge）
                          // 原项目：AccentTextView，10sp、bold、paddingHorizontal 4dp、
                          // marginEnd 8dp；非 JS 源 gone
                          if (source.hasJs)
                            Padding(
                              // marginEnd 8dp
                              padding: const EdgeInsets.only(right: 8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: Text(
                                  'JS',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    // AccentTextView 用强调色
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                            ),
                          // 发现规则圆点（对应原项目 iv_explore）
                          // 原项目：8dp CircleImageView，启用绿 / 禁用红，
                          // 无发现规则则 invisible
                          if (source.hasExploreUrl)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: source.enabledExplore
                                      ? Colors.green.shade600
                                      : Colors.red,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          // 启用状态开关（对应原项目 swt_enabled）
                          //
                          // 原用默认尺寸（含较大的触控外边距），与后面两个按钮
                          // 一起把书名区域挤得过窄。这里缩小整体尺寸并收紧
                          // 触控目标，为文本让出空间。
                          Transform.scale(
                            scale: 0.75,
                            child: Switch(
                              value: source.enabled,
                              onChanged: onEnabledChanged,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          // 编辑按钮（对应原项目 iv_edit）
                          //
                          // 原先 padding 与 constraints 都清零，图标紧贴难点击；
                          // 改为固定 36x36 的点击区域，既保证可点又不浪费宽度。
                          SizedBox(
                            width: 36,
                            height: 36,
                            child: IconButton(
                              icon: const Icon(Icons.edit, size: 20),
                              onPressed: onEdit,
                              padding: EdgeInsets.zero,
                              tooltip: 'edit'.getString(context),
                            ),
                          ),
                          // 更多操作按钮（对应原项目 iv_menu_more）
                          // 更多按钮（对应原项目 iv_menu_more）
                          SizedBox(
                            width: 36,
                            height: 36,
                            child: IconButton(
                              icon: const Icon(Icons.more_vert, size: 20),
                              onPressed: onMoreActions,
                              padding: EdgeInsets.zero,
                              tooltip: 'more_options'.getString(context),
                            ),
                          ),
                          // 进度条（对应原项目 iv_progressBar）
                          if (showProgressBar)
                            const SizedBox(
                              width: 25,
                              height: 25,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 获取书源主机名
  String _getSourceHost(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host;
    } catch (e) {
      return url;
    }
  }

  /// 检查是否包含最终消息（对应原项目 Line 41）
  bool _containsFinalMessage(String message) {
    return message.contains(AppI18n.t('success')) ||
        message.contains(AppI18n.t('failed_label'));
  }
}
