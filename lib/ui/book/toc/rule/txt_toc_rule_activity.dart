/// TXT 目录规则管理界面 - 对应原 Android 项目的 TxtTocRuleActivity.kt
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/txt_toc_rule.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/association/import_txt_toc_rule_dialog.dart';
import 'package:legava/ui/qrcode/qrcode_result.dart';
import 'package:legava/ui/widget/dialog/import_url_dialog.dart';
import 'package:legava/ui/widget/dialog/text_dialog.dart';
import 'package:legava/ui/widget/recycler/drag_select_touch_helper.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'txt_toc_rule_adapter.dart';
import 'txt_toc_rule_edit_dialog.dart';
import 'txt_toc_rule_view_model.dart';

class TxtTocRuleActivity extends ConsumerStatefulWidget {
  const TxtTocRuleActivity({super.key});

  @override
  ConsumerState<TxtTocRuleActivity> createState() => _TxtTocRuleActivityState();
}

class _TxtTocRuleActivityState extends ConsumerState<TxtTocRuleActivity> {
  /// 是否处于选择模式（控制 item 视觉：Checkbox vs CircleAvatar）
  ///
  /// 对齐原项目 TxtTocRuleActivity：
  /// - 页面打开时不显示多选 UI（原项目 activeSlideSelect() 仅设置 DragSelectTouchHelper
  ///   内部状态，不改变 item 视觉外观）
  /// - SelectActionBar 始终可见（对齐原项目 XML 中始终存在的 selectActionBar）
  ///   按钮通过 hasSelection 禁用（对齐原项目 setMenuClickable(selectCount > 0)）
  /// - 用户长按 item 进入多选模式（显示 Checkbox）
  bool _isSelectionMode = false;

  /// TXT 目录规则搜索关键字（对应上游 07/13：按名称/示例搜索）
  final TextEditingController _searchController = TextEditingController();
  String _searchKeyword = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.watch(txtTocRuleViewModelProvider.notifier);
    final state = ref.watch(txtTocRuleViewModelProvider);

    // 对齐原项目 TxtTocRuleActivity：
    // - SelectActionBar 始终可见（XML 中始终存在），按钮根据选择数禁用
    // - activeSlideSelect() 仅设置 DragSelectTouchHelper 内部状态，不改变 item 视觉
    // - 用户长按 item 才进入视觉上的多选模式（显示 Checkbox）

    return Scaffold(
      appBar: AppBar(
        title: Text('text_chapter_list_rule'.getString(context)),
        actions: [
          // 添加按钮（对应原项目 menu_add showAsAction="always"）
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'add'.getString(context),
            onPressed: () {
              _showEditDialog(null, notifier);
            },
          ),
          // 更多操作菜单（对应原项目 txt_toc_rule.xml）
          PopupMenuButton<String>(
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'more_options'.getString(context),
            onSelected: (value) {
              unawaited(_handleMenuAction(value, notifier, state));
            },
            itemBuilder: (context) => [
              // 本地导入（对应原项目 menu_import_local）
              PopupMenuItem<String>(
                value: 'import_local',
                child: Text('import_local'.getString(context)),
              ),
              // 网络导入（对应原项目 menu_import_onLine，R.string.import_on_line = "网络导入"）
              PopupMenuItem<String>(
                value: 'import_online',
                child: Text('import_on_line'.getString(context)),
              ),
              // 二维码导入（对应原项目 menu_import_qr）
              PopupMenuItem<String>(
                value: 'import_qr',
                child: Text('import_by_qr_code'.getString(context)),
              ),
              // 导入默认规则（对应原项目 menu_import_default）
              PopupMenuItem<String>(
                value: 'import_default',
                child: Text('import_default_rule'.getString(context)),
              ),
              // 帮助（对应原项目 menu_help）
              PopupMenuItem<String>(
                value: 'help',
                child: Text('help'.getString(context)),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 对应原项目 activity_txt_toc_rule.xml 的顺序：
          //   TitleBar → search_bar → FrameLayout(RecyclerView) → SelectActionBar
          // 选择操作栏是**底部**栏，之前放在列表上方会顶出一段空白。
          // 搜索栏（对应上游 07/13：按名称/示例搜索规则）
          if (state.rules.isNotEmpty) _buildSearchField(),
          // 规则列表
          Expanded(child: _buildBody(context, state, notifier)),
          // 选择操作栏（对齐原项目 SelectActionBar 始终可见，位于底部）
          _buildSelectActionBar(state, notifier),
        ],
      ),
    );
  }

  /// 构建选择操作栏（对应原项目 SelectActionBar + txt_toc_rule_sel.xml）
  ///
  /// 对齐原项目 upCountView + setMenuClickable：
  /// - 选择数为 0 时，反选/删除/更多操作按钮禁用（对应 setMenuClickable(false)）
  /// - 全选按钮始终可用（原项目 cbSelectedAll 不受 setMenuClickable 控制）
  Widget _buildSelectActionBar(
    TxtTocRuleState state,
    TxtTocRuleViewModel notifier,
  ) {
    final hasSelection = state.selectedRules.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(8),
      color: Color(ThemeConfig.getAccentColor()).withValues(alpha: 0.1),
      child: Row(
        children: [
          // 已选数量显示（对应原项目 upCountView）
          Text(
            AppI18n.tFormat('selected_count_total', [
              state.selectedRules.length,
              state.rules.length,
            ]),
          ),
          const Spacer(),
          // 全选（对应原项目 selectAll）- 始终可用
          IconButton(
            icon: const Icon(Icons.select_all),
            tooltip: 'select_all'.getString(context),
            onPressed: () {
              notifier.selectAll();
            },
          ),
          // 反选（对应原项目 revertSelection）- 选择数为 0 时禁用
          IconButton(
            icon: const Icon(Icons.deselect),
            tooltip: 'revert_selection'.getString(context),
            onPressed: hasSelection
                ? () {
                    notifier.revertSelection();
                  }
                : null,
          ),
          // 更多选择操作菜单（对应原项目 txt_toc_rule_sel.xml）- 选择数为 0 时禁用
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'select_action'.getString(context),
            enabled: hasSelection,
            onSelected: (value) =>
                _onSelectionMenuSelected(value, state, notifier),
            itemBuilder: (context) => [
              // 启用选中（对应原项目 menu_enable_selection）
              PopupMenuItem<String>(
                value: 'enable_selection',
                child: Row(
                  children: [
                    const Icon(Icons.check_circle),
                    const SizedBox(width: 8),
                    Text('enable_selected'.getString(context)),
                  ],
                ),
              ),
              // 禁用选中（对应原项目 menu_disable_selection）
              PopupMenuItem<String>(
                value: 'disable_selection',
                child: Row(
                  children: [
                    const Icon(Icons.block),
                    const SizedBox(width: 8),
                    Text('disable_selected'.getString(context)),
                  ],
                ),
              ),
              // 导出选中（对应原项目 menu_export_selection）
              PopupMenuItem<String>(
                value: 'export_selection',
                child: Row(
                  children: [
                    const Icon(Icons.file_upload),
                    const SizedBox(width: 8),
                    Text('export_selected'.getString(context)),
                  ],
                ),
              ),
            ],
          ),
          // 删除选中（对应原项目 selectActionBar.setMainActionText(R.string.delete)）
          // 选择数为 0 时禁用（对应 setMenuClickable(false)）
          IconButton(
            icon: const Icon(Icons.delete),
            tooltip: 'delete_selected'.getString(context),
            onPressed: hasSelection
                ? () => _deleteSelection(state, notifier)
                : null,
          ),
        ],
      ),
    );
  }

  /// 构建搜索框（对应上游 07/13：按名称/示例搜索）
  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          isDense: true,
          prefixIcon: const Icon(Icons.search, size: 20),
          hintText: 'search'.getString(context),
          border: const OutlineInputBorder(),
          suffixIcon: _searchKeyword.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear, size: 20),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _searchKeyword = '';
                    });
                  },
                ),
        ),
        onChanged: (value) {
          setState(() {
            _searchKeyword = value.trim();
          });
        },
      ),
    );
  }

  /// 构建主体内容
  Widget _buildBody(
    BuildContext context,
    TxtTocRuleState state,
    TxtTocRuleViewModel notifier,
  ) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // 空状态：此前为完全空白，用户无法判断是「加载中」还是「真的没有规则」
    if (state.rules.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.rule_outlined,
                size: 64,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 16),
              Text(
                'no_valid_txt_toc_rule'.getString(context),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 搜索分支：过滤名称/示例，搜索时禁用拖拽排序，避免索引错位
    final keyword = _searchKeyword.toLowerCase();
    if (keyword.isNotEmpty) {
      final filtered = state.rules
          .where(
            (rule) =>
                rule.name.toLowerCase().contains(keyword) ||
                (rule.example ?? '').toLowerCase().contains(keyword),
          )
          .toList();
      if (filtered.isEmpty) {
        return Center(
          child: Text(
            'no_valid_txt_toc_rule'.getString(context),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        );
      }
      return ListView.builder(
        itemCount: filtered.length,
        itemBuilder: (context, index) {
          final rule = filtered[index];
          return TxtTocRuleAdapter(
            key: ValueKey(rule.id),
            rule: rule,
            isSelected: state.selectedRules.contains(rule),
            isDragEnabled: false,
            isSelectionMode: _isSelectionMode,
            index: -1,
            onEnabledChanged: (value) {
              if (value) {
                unawaited(notifier.enableSelection([rule]));
              } else {
                unawaited(notifier.disableSelection([rule]));
              }
            },
            onSelectionChanged: (selected) {
              if (selected && !_isSelectionMode) {
                setState(() {
                  _isSelectionMode = true;
                });
              }
              notifier.selectRule(rule, selected);
            },
            onTap: () {
              if (_isSelectionMode) {
                notifier.toggleRuleSelection(rule);
              } else {
                _showEditDialog(rule, notifier);
              }
            },
            onLongPress: () {
              if (!_isSelectionMode) {
                setState(() {
                  _isSelectionMode = true;
                });
              }
              notifier.toggleRuleSelection(rule);
            },
            onMoreActions: () {
              _showRuleActions(rule, notifier);
            },
          );
        },
      );
    }

    // 使用 DragSelectReorderableListView（方案 A 实现）
    // 对应原项目 RecyclerView + DragSelectTouchHelper + ItemTouchHelper 三组件协作
    // 页面打开即处于 SLIDE 选择模式（对齐原项目 activeSlideSelect()）
    //
    // 区域分离设计（useExternalDragHandle=true）：
    // - 长按 dragHandle 区域（文字前方矩形，高度撑满 item）→ 触发拖拽排序
    // - 长按其余区域（规则名 + 右侧控件）→ 进入多选模式
    return DragSelectReorderableListView(
      itemCount: state.rules.length,
      useExternalDragHandle: true,
      callback: _DragSelectCallbackImpl(
        state: state,
        notifier: notifier,
        onSelectionStart: () {
          if (!_isSelectionMode) {
            setState(() {
              _isSelectionMode = true;
            });
          }
        },
      ),
      selectedIndices: _getSelectedIndices(state),
      onReorder: (oldIndex, newIndex) async {
        // 实现拖拽排序（对应原项目 ItemTouchHelper + upOrder）
        final rule = state.rules.removeAt(oldIndex);
        state.rules.insert(newIndex, rule);
        await notifier.reorder();
      },
      keyBuilder: (index) => ValueKey(state.rules[index].id),
      itemBuilder: (context, index) {
        final rule = state.rules[index];
        final isSelected = state.selectedRules.contains(rule);
        return TxtTocRuleAdapter(
          key: ValueKey(rule.id),
          rule: rule,
          isSelected: isSelected,
          // 多选模式下显示 CheckBox（替代 dragHandle），对齐原项目
          // "长按进入多选模式再显示多选框"的设计
          isSelectionMode: _isSelectionMode,
          index: index,
          onEnabledChanged: (value) {
            if (value) {
              unawaited(notifier.enableSelection([rule]));
            } else {
              unawaited(notifier.disableSelection([rule]));
            }
          },
          onSelectionChanged: (selected) {
            // 点击 CheckBox 切换选中状态（对齐原项目 cbSource 点击）
            if (selected && !_isSelectionMode) {
              setState(() {
                _isSelectionMode = true;
              });
            }
            notifier.selectRule(rule, selected);
          },
          onTap: () {
            if (_isSelectionMode) {
              // 选择模式下切换选中状态
              notifier.toggleRuleSelection(rule);
            } else {
              _showEditDialog(rule, notifier);
            }
          },
          onLongPress: () {
            // 长按其余区域（非 dragHandle）进入选择模式并选中当前项
            // 对应原项目 DragSelectTouchHelper.activeDragSelect(position)
            if (!_isSelectionMode) {
              setState(() {
                _isSelectionMode = true;
              });
            }
            notifier.toggleRuleSelection(rule);
          },
          onMoreActions: () {
            _showRuleActions(rule, notifier);
          },
        );
      },
    );
  }

  /// 获取已选中项的索引集合（将 `Set<TxtTocRule>` 转换为 `Set<int>`）
  Set<int> _getSelectedIndices(TxtTocRuleState state) {
    final indices = <int>{};
    for (var i = 0; i < state.rules.length; i++) {
      if (state.selectedRules.contains(state.rules[i])) {
        indices.add(i);
      }
    }
    return indices;
  }

  /// 处理菜单操作（对应原项目 onCompatOptionsItemSelected Line 126-141）
  Future<void> _handleMenuAction(
    String action,
    TxtTocRuleViewModel notifier,
    TxtTocRuleState state,
  ) async {
    switch (action) {
      case 'import_local':
        // 本地导入（对应原项目 menu_import_local）
        await _importLocalFile();
        break;
      case 'import_online':
        // 网络导入（对应原项目 menu_import_onLine）
        await _showImportDialog(notifier);
        break;
      case 'import_qr':
        // 二维码导入（对应原项目 menu_import_qr）
        await _importFromQrCode();
        break;
      case 'import_default':
        // 导入默认规则（对应原项目 menu_import_default）
        unawaited(notifier.importDefault());
        break;
      case 'help':
        // 帮助（对应原项目 menu_help -> showHelp("txtTocRuleHelp")）
        await _showHelp('txtTocRuleHelp');
        break;
    }
  }

  /// 选择操作菜单处理（对应原项目 onMenuItemClick Line 241-261）
  Future<void> _onSelectionMenuSelected(
    String value,
    TxtTocRuleState state,
    TxtTocRuleViewModel notifier,
  ) async {
    final selectedRules = state.selectedRules;
    if (selectedRules.isEmpty) return;

    switch (value) {
      // 启用选中（对应原项目 menu_enable_selection）
      case 'enable_selection':
        await notifier.enableSelection(selectedRules.toList());
        break;
      // 禁用选中（对应原项目 menu_disable_selection）
      case 'disable_selection':
        await notifier.disableSelection(selectedRules.toList());
        break;
      // 导出选中（对应原项目 menu_export_selection）
      case 'export_selection':
        await _exportSelection(selectedRules.toList());
        break;
    }
  }

  /// 显示编辑对话框（对应原项目 showDialogFragment(TxtTocRuleEditDialog)）
  void _showEditDialog(TxtTocRule? rule, TxtTocRuleViewModel notifier) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => TxtTocRuleEditDialog(
          rule: rule,
          onSave: (newRule) {
            if (rule == null) {
              unawaited(notifier.save(newRule));
            } else {
              unawaited(notifier.update([newRule]));
            }
          },
        ),
      ),
    );
  }

  /// 显示规则操作菜单
  void _showRuleActions(TxtTocRule rule, TxtTocRuleViewModel notifier) {
    unawaited(
      showModalBottomSheet(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit),
                title: Text('edit'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  _showEditDialog(rule, notifier);
                },
              ),
              ListTile(
                leading: const Icon(Icons.arrow_upward),
                title: Text('to_top'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(notifier.toTop([rule]));
                },
              ),
              ListTile(
                leading: const Icon(Icons.arrow_downward),
                title: Text('to_bottom'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(notifier.toBottom([rule]));
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete),
                title: Text('action_del'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  _showDeleteConfirmDialog(rule, notifier);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 显示删除确认对话框（对应原项目 del Line 143-151）
  ///
  /// 原项目: alert(R.string.draw) { setMessage(R.string.sure_del + "\n" + name); noButton(); yesButton() }
  void _showDeleteConfirmDialog(TxtTocRule rule, TxtTocRuleViewModel notifier) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('draw'.getString(context)),
          content: Text(
            AppI18n.tFormat('confirm_delete_with_name', [rule.name]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('no'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                unawaited(notifier.delete([rule]));
                Navigator.pop(context);
              },
              child: Text('yes'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示网络导入对话框（对应原项目 showImportDialog Line 206-239）
  Future<void> _showImportDialog(TxtTocRuleViewModel notifier) async {
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => ImportUrlDialog(
        title: AppI18n.t('import_on_line'),
        hintText: AppI18n.t('input_json_file_url'),
        cacheKey: 'txtTocRuleRecordKey',
      ),
    );

    if (url == null || url.isEmpty || !mounted) return;

    // 显示导入对话框（对话框内部会更新数据库，ViewModel 会自动刷新）
    await showDialog(
      context: context,
      builder: (context) => ImportTxtTocRuleDialog(source: url),
    );
  }

  /// 本地导入文件（对应原项目 menu_import_local -> importDoc.launch Line 129-132）
  ///
  /// 使用 file_selector 选择 txt/json 文件，读取内容后调用 importRules
  Future<void> _importLocalFile() async {
    // 定义允许的文件类型（对应原项目 allowExtensions = arrayOf("txt", "json")）
    final XTypeGroup typeGroup = XTypeGroup(
      label: 'txt_toc_rule_file'.getString(context),
      extensions: ['txt', 'json'],
    );

    try {
      final XFile? file = await openFile(acceptedTypeGroups: [typeGroup]);

      if (!mounted) return;

      if (file != null) {
        // 获取文件路径并显示导入对话框（对应原项目 showDialogFragment(ImportTxtTocRuleDialog(uri.toString()))）
        final uri = file.path;
        await showDialog(
          context: context,
          builder: (context) => ImportTxtTocRuleDialog(source: uri),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('file_select_failed_arg', [e]))),
      );
    }
  }

  /// 二维码导入（对应原项目 menu_import_qr -> qrCodeResult.launch Line 135）
  ///
  /// 调用二维码扫描功能，扫描结果传入 ImportTxtTocRuleDialog
  Future<void> _importFromQrCode() async {
    final result = await QrCodeResult.launch(context);

    if (!mounted) return;

    if (result != null && result.isNotEmpty) {
      // 显示导入对话框（对应原项目 showDialogFragment(ImportTxtTocRuleDialog(it))）
      await showDialog(
        context: context,
        builder: (context) => ImportTxtTocRuleDialog(source: result),
      );
    }
  }

  /// 显示帮助对话框（对应原项目 menu_help -> showHelp("txtTocRuleHelp") Line 137）
  Future<void> _showHelp(String fileName) async {
    try {
      // 从 assets 加载 Markdown 文件（对应原项目 assets.open("web/help/md/${fileName}.md")）
      final mdText = await rootBundle.loadString(
        'assets/web/help/md/$fileName.md',
      );

      if (!mounted) return;

      // 显示文本对话框（对应原项目 showDialogFragment(TextDialog(getString(R.string.help), mdText, TextDialog.Mode.MD))）
      await showDialog(
        context: context,
        builder: (context) => TextDialog(
          title: 'help'.getString(context),
          content: mdText,
          mode: TextDialogMode.md,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('load_help_failed', [e]))),
      );
    }
  }

  /// 删除选中规则（对应原项目 delSourceDialog Line 198-203）
  ///
  /// 原项目: alert(titleResource = R.string.draw, messageResource = R.string.sure_del) { yesButton { ... }; noButton() }
  Future<void> _deleteSelection(
    TxtTocRuleState state,
    TxtTocRuleViewModel notifier,
  ) async {
    final selectedRules = state.selectedRules;
    if (selectedRules.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppI18n.t('draw')),
        content: Text(AppI18n.t('del_msg')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppI18n.t('no')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppI18n.t('yes')),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await notifier.delete(selectedRules.toList());
      // 不退出选择模式：对齐原项目行为
      // 原项目 SelectActionBar 始终可见，删除后仅 selection 被清空，
      // 按钮通过 setMenuClickable(selectCount > 0) 自动禁用
    }
  }

  /// 导出选中规则到文件（对应原项目 menu_export_selection -> exportResult.launch Line 251-258）
  ///
  /// Android: 导出的是选中项到文件
  /// 如果没有选中项，导出全部规则
  Future<void> _exportSelection(List<TxtTocRule> selectedRules) async {
    try {
      // 如果没有选中项，导出全部规则（对齐原项目行为：导出 adapter.selection）
      final rulesToExport = selectedRules.isNotEmpty ? selectedRules : null;

      if (rulesToExport == null || rulesToExport.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('no_rule_to_export'.getString(context))),
        );
        return;
      }

      // 转换为 JSON 格式（对应原项目 GSON.toJson(adapter.selection)）
      final jsonList = rulesToExport.map((rule) => rule.toJson()).toList();
      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonList);

      // 使用 file_selector 选择保存位置（对应原项目 exportResult.launch HandleFileContract.EXPORT）
      const fileName = 'exportTxtTocRule.json';
      final outputLocation = await getSaveLocation(
        suggestedName: fileName,
        acceptedTypeGroups: const [
          XTypeGroup(label: 'JSON', extensions: ['json']),
        ],
      );

      if (outputLocation == null) return;

      // 写入文件
      final file = File(outputLocation.path);
      await file.writeAsString(jsonString);

      // 复制路径到剪贴板（对应原项目 sendToClip(uri.toString())）
      await Clipboard.setData(ClipboardData(text: outputLocation.path));

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.tFormat('export_success_path_copied_arg', [
              outputLocation.path,
            ]),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('export_failed_arg', [e]))),
      );
    }
  }
}

/// DragSelectReorderableListView 的回调实现
///
/// 对应原项目 `TxtTocRuleAdapter.dragSelectCallback`（`AdvanceCallback<TxtTocRule>`）
/// 将基于索引的拖拽多选操作转换为基于 TxtTocRule 的操作。
class _DragSelectCallbackImpl extends DragSelectCallback {
  final TxtTocRuleState state;
  final TxtTocRuleViewModel notifier;
  final VoidCallback onSelectionStart;

  _DragSelectCallbackImpl({
    required this.state,
    required this.notifier,
    required this.onSelectionStart,
  });

  @override
  bool isIndexSelectable(int index) => index >= 0 && index < state.rules.length;

  @override
  void onSelectChange(int index, bool selected) {
    if (index < 0 || index >= state.rules.length) return;
    final rule = state.rules[index];
    notifier.selectRule(rule, selected);
  }

  @override
  void onMultiSelectStart() {
    // 拖拽多选开始时，通知 Activity 进入选择模式（显示 SelectActionBar）
    onSelectionStart();
  }
}
