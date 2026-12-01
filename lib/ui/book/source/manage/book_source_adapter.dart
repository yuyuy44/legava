import 'package:legava/generated/i18n_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/entities/book_source_part.dart';
import 'package:legava/models/debug.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/ui/widget/compact_source_switch.dart';
import 'package:legava/ui/book/source/manage/book_source_view_model.dart';

/// 书源列表项 - 对应原 Android 项目的 BookSourceAdapter.kt / item_book_source.xml
///
/// 与上游一致：
/// - 标题本身就是 ThemeCheckBox，复选框常显，点击标题切换选中；
/// - 编辑、更多各有独立按钮，点击标题不进入编辑；
/// - 长按整行排序由公共列表的拖拽手势处理，不占用独立手柄列；
/// - 启用开关、编辑、更多按钮紧凑排列，发现圆点叠加在更多按钮上。
class BookSourceItem extends StatelessWidget {
  final BookSourcePart source;
  final bool isSelected;
  final bool showSourceHost;
  final bool isHeader; // 是否为分组头部项（对应原项目 Line 300-305）
  final ValueChanged<bool>? onEnabledChanged;
  final ValueChanged<bool>? onSelectionChanged; // CheckBox 选中变化回调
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
    this.onEnabledChanged,
    this.onSelectionChanged,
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
        isPendingCheck && (debugMessage.isEmpty || !hasFinalMessage);
    final theme = Theme.of(context);

    // 状态色：通过=绿，不可校验=中性，**失败**才用红色。
    // 之前 showDebugMessage 分支无差别用 error 色，
    // 于是「校验成功」也被显示成红色。
    final statusColor = switch (checkStatus) {
      'passed' || 'PASSED' => Colors.green,
      // 不可校验和未检验都不是错误，用次级文字色
      'uncheckable' ||
      'UNCHECKABLE' ||
      'NEEDS_CHECK' => theme.colorScheme.onSurfaceVariant,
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
              'passed' || 'PASSED' => AppI18n.t('source_check_passed'),
              'uncheckable' ||
              'UNCHECKABLE' => AppI18n.t('source_check_uncheckable'),
              'NEEDS_CHECK' => AppI18n.t('source_check_needed'),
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          // IntrinsicHeight 给 Row 提供明确高度约束，避免 Sliver 下 stretch
          // 在 unbounded 垂直约束中卡死。
          IntrinsicHeight(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 标题 + 复选框（对应原项目 cb_book_source）
                  Expanded(
                    child: InkWell(
                      onTap: () => onSelectionChanged?.call(!isSelected),
                      child: Row(
                        children: [
                          Checkbox(
                            value: isSelected,
                            onChanged: (value) =>
                                onSelectionChanged?.call(value ?? false),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                          const SizedBox(width: 4),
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
                                ?statusLine,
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
                        ],
                      ),
                    ),
                  ),
                  // JS 徽标（对应原项目 tv_js_badge，marginEnd 8dp）
                  if (source.hasJs)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          'JS',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  CompactSourceSwitch(
                    value: source.enabled,
                    onChanged: onEnabledChanged,
                  ),
                  const SizedBox(width: 6),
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
                  // 更多按钮 + 发现圆点（圆点叠加，不额外占宽度）
                  Stack(
                    alignment: Alignment.topRight,
                    children: [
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
                      if (source.hasExploreUrl)
                        IgnorePointer(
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
                    ],
                  ),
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
        ],
      ),
    );
  }

  /// 获取书源主机名（与排序共用同一分组键）
  String _getSourceHost(String url) =>
      BookSourceManageNotifier.getSourceHostKey(url);

  /// 检查是否包含最终消息（对应原项目 Line 41）
  bool _containsFinalMessage(String message) {
    // 上游 Adapter.finalMessageRegex 固定匹配中文调试消息。
    return message.contains(RegExp(r'成功|失败|无法校验'));
  }
}
