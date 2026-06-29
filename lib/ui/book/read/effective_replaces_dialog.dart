import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/models/read_book.dart'; // ReadBook, readBookProvider
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/helpers/book/book_help.dart'; // BookHelp
import 'package:legado_flutter/helpers/book/content_processor.dart'; // ContentProcessor
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/data/entities/replace_rule.dart'; // ReplaceRule
import 'package:legado_flutter/ui/replace/edit/replace_edit_activity.dart'; // ReplaceEditActivity

/// 生效替换规则对话框 - 对应原 Android 项目的 EffectiveReplacesDialog.kt
///
/// 显示当前章节应用的替换规则列表
class EffectiveReplacesDialog extends ConsumerStatefulWidget {
  const EffectiveReplacesDialog({super.key});

  @override
  ConsumerState<EffectiveReplacesDialog> createState() =>
      _EffectiveReplacesDialogState();
}

class _EffectiveReplacesDialogState
    extends ConsumerState<EffectiveReplacesDialog> {
  List<ReplaceRule> _effectiveRules = [];
  bool _isLoading = true;
  bool _isEdit = false;

  @override
  void initState() {
    super.initState();
    _loadEffectiveRules();
  }

  /// 加载有效替换规则（对应原项目 Line 58-63）
  Future<void> _loadEffectiveRules() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final readState = ref.read(readBookProvider);
      final book = readState.book;

      if (book == null) {
        debugPrint('EffectiveReplacesDialog - 没有打开书籍');
        setState(() {
          _isLoading = false;
        });
        return;
      }

      // 获取当前章节
      final chapter = await appDb.bookChapterDao.getChapterByIndex(
        book.bookUrl,
        readState.durChapterIndex,
      );

      if (chapter == null) {
        debugPrint('EffectiveReplacesDialog - 章节不存在');
        if (!mounted) return;
        setState(() {
          _isLoading = false;
        });
        return;
      }

      // 获取章节内容
      final content = await BookHelp.getContent(book, chapter);

      if (content != null) {
        // 使用 ContentProcessor 处理内容并获取有效替换规则
        final contentProcessor = await ContentProcessor.getAsync(book);
        final processedResult = await contentProcessor.getContent(
          book,
          chapter,
          content,
          includeTitle: false,
        );

        // 获取有效替换规则
        _effectiveRules = processedResult.effectiveReplaceRules ?? [];

        // 如果启用了中文转换器，添加"繁简转换"规则（对应原项目 Line 59-63）
        if (AppConfig.instance.chineseConverterType > 0) {
          _effectiveRules.add(ReplaceRule(id: 0, name: '繁简转换'));
        }
      }
    } catch (e) {
      debugPrint('EffectiveReplacesDialog - 加载有效替换规则失败: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 替换规则修改后刷新（对应原项目 ReadBookViewModel.replaceRuleChanged Line 544-551）
  Future<void> _replaceRuleChanged() async {
    final readState = ref.read(readBookProvider);
    final book = readState.book;

    if (book == null) {
      debugPrint('EffectiveReplacesDialog - 没有打开书籍');
      return;
    }

    try {
      // 更新 ContentProcessor 的替换规则
      final contentProcessor = await ContentProcessor.getAsync(book);
      await contentProcessor.upReplaceRules();

      // 重新加载内容
      final readNotifier = ref.read(readBookProvider.notifier);
      await readNotifier.loadContent(false, () {});

      debugPrint('EffectiveReplacesDialog - 替换规则已更新，内容已重新加载');
    } catch (e) {
      debugPrint('EffectiveReplacesDialog - 更新替换规则失败: $e');
    }
  }

  /// 显示中文转换器配置对话框（对应原项目 showChineseConvertAlert Line 73-82）
  Future<void> _showChineseConvertAlert() async {
    final modes = ['关闭', '简体转繁体', '繁体转简体'];

    var currentValue = AppConfig.instance.chineseConverterType;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('繁简转换'),
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: modes.asMap().entries.map((entry) {
                final index = entry.key;
                final mode = entry.value;
                return ListTile(
                  leading: Icon(
                    currentValue == index
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: currentValue == index
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                  title: Text(mode),
                  onTap: () {
                    setDialogState(() {
                      currentValue = index;
                    });
                    AppConfig.instance.chineseConverterType = index;
                    setState(() {
                      _isEdit = true;
                    });
                    Navigator.pop(context);
                  },
                );
              }).toList(),
            );
          },
        ),
      ),
    );
  }

  /// 编辑替换规则（对应原项目 Line 98）
  Future<void> _editRule(ReplaceRule rule) async {
    if (rule.id == 0 && rule.name == '繁简转换') {
      // 繁简转换规则，显示配置对话框
      await _showChineseConvertAlert();
      return;
    }

    // 跳转到编辑页面
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ReplaceEditActivity(id: rule.id)),
    );

    if (result == true) {
      setState(() {
        _isEdit = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // 对应原项目 setLayout(0.9f, WRAP_CONTENT) - 宽度 90%，高度自适应
    return Dialog(
      child: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '生效的替换规则',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                    onPressed: () async {
                      // 如果有编辑操作，通知 ViewModel（对应原项目 Line 66-71）
                      if (_isEdit) {
                        await _replaceRuleChanged();
                      }
                      if (!context.mounted) return;
                      final navigator = Navigator.of(context);
                      navigator.pop();
                    },
                  ),
                ],
              ),
            ),

            // 加载指示器或列表
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_effectiveRules.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: Text('当前章节没有应用任何替换规则')),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.6,
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _effectiveRules.length,
                  itemBuilder: (context, index) {
                    final rule = _effectiveRules[index];
                    // 对应原项目 Item1lineTextBinding 仅显示文字，无图标
                    return ListTile(
                      title: Text(rule.name),
                      onTap: () => _editRule(rule),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
