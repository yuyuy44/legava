import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/utils/markdown_theme_bridge.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book_memo.dart';
import 'package:legava/utils/app_i18n.dart';

/// 书籍备忘录对话框 - 对应原项目 `ui/widget/dialog/BookMemoDialog.kt`
///
/// 上游是占屏高 50% 的底部弹窗，查看态用 Markwon 渲染 Markdown，
/// 编辑态切到多行输入框；清空会写一条空 content 的带时间戳记录，
/// 防止旧备份把旧文本恢复回来（BookMemoDao.save 的语义）。
Future<void> showBookMemoDialog(BuildContext context, String bookUrl) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => FractionallySizedBox(
      // 上游 setLayout(MATCH_PARENT, 0.5f)
      heightFactor: 0.5,
      child: BookMemoSheet(bookUrl: bookUrl),
    ),
  );
}

/// 备忘录内容面板（独立成类便于测试直接挂载）
class BookMemoSheet extends StatefulWidget {
  const BookMemoSheet({super.key, required this.bookUrl});

  final String bookUrl;

  @override
  State<BookMemoSheet> createState() => _BookMemoSheetState();
}

class _BookMemoSheetState extends State<BookMemoSheet> {
  final TextEditingController _editor = TextEditingController();
  StreamSubscription<BookMemo?>? _subscription;

  BookMemo? _memo;
  bool _loaded = false;
  bool _editing = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // 上游用 Flow 订阅：保存后 updateControls + renderMemo 都靠它
    _subscription = appDb.bookMemoDao.flow(widget.bookUrl).listen((memo) {
      if (!mounted) return;
      setState(() {
        _memo = memo;
        _loaded = true;
        if (_editing) {
          // 编辑中收到外部更新（例如另一处保存）不改用户草稿
          return;
        }
      });
    });
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    _editor.dispose();
    super.dispose();
  }

  bool get _hasContent => (_memo?.content ?? '').isNotEmpty;

  /// 对应上游 updateControls：编辑/保存中不可取消，按钮文案随状态切换
  bool get _editSaveEnabled => _loaded && !_saving;

  bool get _clearCancelEnabled =>
      _loaded && !_saving && (_editing || _hasContent);

  Future<void> _save(String content) async {
    setState(() => _saving = true);
    try {
      final saved = await appDb.bookMemoDao.save(widget.bookUrl, content);
      if (!mounted) return;
      setState(() {
        _memo = saved;
        _editing = false;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.tFormat('book_memo_save_failed', [
              error is StateError ? error.message : error,
            ]),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// 对应上游 memoEditSave：编辑态保存，查看态进入编辑
  void _onEditSave() {
    if (_editing) {
      unawaited(_save(_editor.text));
      return;
    }
    setState(() {
      _editing = true;
      _editor.text = _memo?.content ?? '';
      _editor.selection = TextSelection.collapsed(offset: _editor.text.length);
    });
  }

  /// 对应上游 memoClearCancel：编辑态取消编辑，查看态清空（需二次确认）
  Future<void> _onClearCancel() async {
    if (_editing) {
      setState(() => _editing = false);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text('book_memo_clear_confirm'.getString(dialogContext)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('cancel'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('ok'.getString(dialogContext)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _save('');
  }

  /// 对应上游 memoClose：编辑中有草稿时先确认放弃
  Future<void> _onClose() async {
    if (_editing) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          content: Text('book_memo_discard'.getString(dialogContext)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text('cancel'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text('ok'.getString(dialogContext)),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }
    if (mounted) Navigator.pop(context);
  }

  String _formatUpdated(int millis) {
    final date = DateTime.fromMillisecondsSinceEpoch(millis);
    final local = date.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 标题行
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'book_memo'.getString(context),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: _saving ? null : () => unawaited(_onClose()),
                  icon: const Icon(Icons.close),
                  tooltip: 'close'.getString(context),
                ),
              ],
            ),
          ),
          if (_memo != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                AppI18n.tFormat('book_memo_updated', [
                  _formatUpdated(_memo!.updatedAt),
                ]),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.hintColor,
                ),
              ),
            ),
          // 内容区：查看态 Markdown / 编辑态输入框
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: _editing
                  ? TextField(
                      controller: _editor,
                      enabled: !_saving,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      autofocus: true,
                      style: theme.textTheme.bodyMedium,
                      decoration: InputDecoration(
                        hintText: 'book_memo_hint'.getString(context),
                        border: const OutlineInputBorder(),
                      ),
                    )
                  : _buildMarkdown(context, theme),
            ),
          ),
          // 按钮行
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _clearCancelEnabled
                      ? () => unawaited(_onClearCancel())
                      : null,
                  child: Text(
                    _editing
                        ? 'cancel'.getString(context)
                        : 'clear'.getString(context),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _editSaveEnabled ? _onEditSave : null,
                  child: Text(
                    _editing
                        ? 'book_memo_save'.getString(context)
                        : 'edit'.getString(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMarkdown(BuildContext context, ThemeData theme) {
    if (!_loaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_hasContent) {
      return Center(
        child: Text(
          'book_memo_empty'.getString(context),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
        ),
      );
    }
    return SingleChildScrollView(
      child: MarkdownBody(
        data: _memo!.content,
        selectable: true,
        styleSheet: MarkdownStyleSheet.fromTheme(markdownThemeData(theme)),
      ),
    );
  }
}
