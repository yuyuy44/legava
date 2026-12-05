part of 'book_source_activity.dart';

/// 这里按书源列出状态与错误，完整的错误文本可长按复制。
Future<void> _showCheckResultDialog(BuildContext context) async {
  // 上游 Debug 保留最近 4 个已完成会话；本端结果入口按会话查看，
  // 默认显示最新一次。无内存快照（冷启动）时才回退持久化状态。
  final sessions = Debug.recentFinishedCheckSnapshots.reversed.toList();
  int? selectedSession = sessions.isEmpty ? null : sessions.first.sessionId;
  List<Map<String, String>> results;
  if (sessions.isNotEmpty) {
    results = await CheckSourceService.resultsFromSnapshot(
      sessions.first.snapshot,
    );
  } else if (checkSourceService.results.isNotEmpty) {
    results = checkSourceService.results;
  } else {
    results = await CheckSourceService.getPersistedResults();
  }
  if (!context.mounted) return;

  final theme = Theme.of(context);
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        String statusOf(String raw) => raw.toUpperCase();
        int countOf(List<Map<String, String>> rows, String status) {
          return rows
              .where((row) => statusOf(row['status'] ?? '') == status)
              .length;
        }

        final passed = countOf(results, 'PASSED');
        final failed = countOf(results, 'FAILED');
        final uncheckable = countOf(results, 'UNCHECKABLE');
        final notCompleted = countOf(results, 'NOT_COMPLETED');

        Future<void> selectSession(int sessionId) async {
          final entry = sessions.where((e) => e.sessionId == sessionId);
          if (entry.isEmpty) return;
          final rows = await CheckSourceService.resultsFromSnapshot(
            entry.first.snapshot,
          );
          if (!ctx.mounted) return;
          setDialogState(() {
            selectedSession = sessionId;
            results = rows;
          });
        }

        return AlertDialog(
          title: Text('recent_check_result'.getString(context)),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (sessions.length > 1)
                  DropdownButton<int>(
                    value: selectedSession,
                    isDense: true,
                    isExpanded: true,
                    items: [
                      for (var i = 0; i < sessions.length; i++)
                        DropdownMenuItem<int>(
                          value: sessions[i].sessionId,
                          child: Text(
                            i == 0
                                ? '${AppI18n.t('latest_check')} · #${sessions[i].sessionId}'
                                : '#${sessions[i].sessionId}',
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) unawaited(selectSession(value));
                    },
                  ),
                Text(
                  <String>[
                    I18nFmt.checkResultTotal(results.length),
                    '${AppI18n.t('source_check_passed')} $passed',
                    '${AppI18n.t('source_check_failed')} $failed',
                    if (uncheckable > 0)
                      '${AppI18n.t('source_check_uncheckable')} $uncheckable',
                    if (notCompleted > 0)
                      I18nFmt.checkResultNotWritten(notCompleted),
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: results.length,
                    itemBuilder: (_, i) {
                      final r = results[i];
                      final status = statusOf(r['status'] ?? '');
                      final passed = status == 'PASSED';
                      final neutral =
                          status == 'UNCHECKABLE' || status == 'NOT_COMPLETED';
                      final iconColor = passed
                          ? Colors.green
                          : neutral
                          ? theme.colorScheme.onSurfaceVariant
                          : theme.colorScheme.error;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          passed
                              ? Icons.check_circle_outline
                              : neutral
                              ? Icons.help_outline
                              : Icons.error_outline,
                          size: 20,
                          color: iconColor,
                        ),
                        title: Text(
                          r['name'] ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: () {
                          final groups = (r['groups'] ?? '').replaceAll(
                            '\n',
                            '、',
                          );
                          final error = r['error'] ?? '';
                          final text = <String>[
                            if (groups.isNotEmpty) groups,
                            if (error.isNotEmpty) error,
                          ].join(' · ');
                          if (text.isEmpty) return null;
                          return Text(
                            text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          );
                        }(),
                        trailing: const Icon(Icons.chevron_right, size: 18),
                        onTap: () =>
                            unawaited(_showSingleCheckDetail(context, r)),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('close'.getString(context)),
            ),
          ],
        );
      },
    ),
  );
}

/// 与 `BookSource.getInvalidGroupNames()` 同一判据：含「失效」或等于「校验超时」。
String _invalidGroupsOf(String? group) {
  if (group == null || group.isEmpty) return '';
  return group
      .split(RegExp(r'[,;，；]'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty && (e.contains('失效') || e == '校验超时'))
      .join('\n');
}

/// 格式化校验时间（毫秒时间戳 → `yyyy-MM-dd HH:mm`）
String _formatCheckTime(int ms) {
  final dt = DateTime.fromMillisecondsSinceEpoch(ms);
  String p(int v) => v.toString().padLeft(2, '0');
  return '${dt.year}-${p(dt.month)}-${p(dt.day)} '
      '${p(dt.hour)}:${p(dt.minute)}';
}

Future<void> _showSingleCheckDetail(
  BuildContext context,
  Map<String, String> result,
) async {
  final theme = Theme.of(context);
  final passed = result['status']?.toUpperCase() == 'PASSED';
  final error = result['error'] ?? '';
  // 该源本批收集到的兼容缺口（可能为空）
  final missing =
      MissingPackageCollector.bySource[result['url'] ?? ''];
  final url = result['url'] ?? '';
  var fullLog = Debug.checkLogOf(url);
  if (fullLog.isEmpty) {
    fullLog = await CheckSourceService.getCheckLog(url) ?? '';
  }
  if (!context.mounted) return;

  unawaited(
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              passed ? Icons.check_circle_outline : Icons.error_outline,
              size: 20,
              color: passed ? Colors.green : theme.colorScheme.error,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                result['name'] ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _detailRow(
                  context,
                  AppI18n.t('check_detail_status'),
                  result['status'] ?? '',
                ),
                // 上次校验时间（对应上游 BookSourceCheckState.checkedAt）；
                // 老数据没有时间戳时不显示该行
                if ((result['checkedAt'] ?? '').isNotEmpty)
                  if (int.tryParse(result['checkedAt']!) case final ms?)
                    _detailRow(
                      context,
                      AppI18n.t('check_detail_last_check'),
                      _formatCheckTime(ms),
                    ),
                _detailRow(
                  context,
                  AppI18n.t('check_detail_url'),
                  result['url'] ?? '',
                ),
                // 一次校验可能同时命中多项（搜索失效 + 发现失效 …），
                // 逐行列出，避免被当成「只有一个错误」
                if ((result['groups'] ?? '').isNotEmpty)
                  _detailRow(
                    context,
                    AppI18n.t('check_detail_invalid_groups'),
                    result['groups']!,
                  ),

                // 完整调试日志：本次运行的每一步（请求/响应/解析结果）。
                // 由「详细校验信息」开关控制——这是本端新增的开关，此前只
                // 作用于 error 的单行 split（error 构造时已拼成单行，split
                // 恒等于原文），导致开关切换毫无变化。改为控制这块真正的
                // 详细信息，开启后弹窗会多出完整日志。
                if (AppConfig.instance.checkDetailFullMessage &&
                    fullLog.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    AppI18n.t('check_detail_full_log'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    // 日志可能很长，限制高度并允许滚动
                    constraints: const BoxConstraints(maxHeight: 240),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        fullLog,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ],
                if (error.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    // 通过时这条常常就是「校验成功」，标成「错误详情」
                    // 并着红色会自相矛盾
                    passed
                        ? AppI18n.t('check_detail_check_message')
                        : AppI18n.t('check_detail_error'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: passed
                            ? Colors.green.withValues(alpha: 0.5)
                            : theme.colorScheme.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: SelectableText(
                      // 对齐原项目 NoStackTraceException：只显示一句消息，
                      // 不带 #0/#1 调用链。error 构造时已拼成单行，split 只
                      // 是防御（万一将来含多行）；完整信息由「详细校验信息」
                      // 开关控制的完整日志块承载。
                      error.split('\n').first,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        height: 1.5,
                        color: passed
                            ? (theme.brightness == Brightness.dark
                                  ? Colors.green.shade300
                                  : Colors.green.shade800)
                            : null,
                      ),
                    ),
                  ),
                ],
                if (missing != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    AppI18n.t('check_detail_compat_gap'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    missing,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('close'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

/// 详情弹窗里的「标签 + 值」行
Widget _detailRow(BuildContext context, String label, String value) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 44,
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: SelectableText(value, style: theme.textTheme.bodySmall),
        ),
      ],
    ),
  );
}
