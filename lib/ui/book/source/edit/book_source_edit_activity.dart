/// 书源编辑界面 - 对应原 Android 项目的 BookSourceEditActivity.kt
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:share_plus/share_plus.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/ui/book/search/book_search_activity.dart';
import 'package:legado_flutter/ui/book/source/debug/book_source_debug_activity.dart';
import 'package:legado_flutter/ui/login/source_login_activity.dart';
import 'package:legado_flutter/ui/qrcode/qrcode_result.dart';
import 'package:legado_flutter/ui/widget/dialog/url_option_dialog.dart';
import 'package:legado_flutter/ui/widget/dialog/variable_dialog.dart';
import 'package:legado_flutter/ui/widget/dialog/text_dialog.dart';
import 'package:legado_flutter/ui/widget/keyboard/keyboard_tool_pop.dart';
import 'book_source_edit_view_model.dart';

/// 书源编辑界面 - 对应原 Android 项目的 BookSourceEditActivity.kt
class BookSourceEditActivity extends ConsumerStatefulWidget {
  final String? bookSourceUrl; // null 表示新建

  const BookSourceEditActivity({super.key, this.bookSourceUrl});

  @override
  ConsumerState<BookSourceEditActivity> createState() =>
      _BookSourceEditActivityState();
}

class _BookSourceEditActivityState
    extends ConsumerState<BookSourceEditActivity>
    with SingleTickerProviderStateMixin
    implements KeyboardToolCallback, VariableDialogCallback {
  late TabController _tabController;
  final FocusNode _currentFocusNode = FocusNode();
  FocusNode? _activeFocusNode;
  String? _activeFieldKey;

  /// Tab 标签列表（对应原项目 initView 中的 tabLayout）
  static const List<String> _tabLabels = [
    '基础',
    '搜索',
    '发现',
    '详情',
    '目录',
    '正文',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabLabels.length, vsync: this);

    // 初始化数据（对应原项目 onActivityCreated 中的 viewModel.initData）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(bookSourceEditViewModelProvider.notifier)
          .initData(widget.bookSourceUrl);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _currentFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bookSourceEditViewModelProvider);
    final notifier = ref.read(bookSourceEditViewModelProvider.notifier);

    return PopScope(
      canPop: !state.hasChanges,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _showExitConfirmDialog();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.bookSourceUrl == null ? '新书源' : '编辑书源',
          ),
          actions: [
            // 保存按钮（对应原项目 menu_save）
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: () => _saveSource(notifier),
              tooltip: '保存',
            ),
            // 更多菜单（对应原项目 onCreateOptionsMenu）
            PopupMenuButton<String>(
              onSelected: (value) =>
                  _handleMenuAction(value, notifier),
              itemBuilder: (context) => [
                // 登录（仅 loginUrl 非空时显示，对应原项目 onMenuOpened）
                if (notifier.loginUrl != null &&
                    notifier.loginUrl!.trim().isNotEmpty)
                  const PopupMenuItem<String>(
                    value: 'login',
                    child: Text('登录'),
                  ),
                // 清除Cookie（对应原项目 menu_clear_cookie）
                const PopupMenuItem<String>(
                  value: 'clearCookie',
                  child: Text('清除Cookie'),
                ),
                // 自动补全（可勾选，对应原项目 menu_auto_complete）
                PopupMenuItem<String>(
                  value: 'autoComplete',
                  child: Row(
                    children: [
                      const Expanded(child: Text('自动补全')),
                      if (state.autoComplete)
                        const Icon(Icons.check, size: 18),
                    ],
                  ),
                ),
                // 复制书源（对应原项目 menu_copy_source）
                const PopupMenuItem<String>(
                  value: 'copy',
                  child: Text('复制书源'),
                ),
                // 粘贴书源（对应原项目 menu_paste_source）
                const PopupMenuItem<String>(
                  value: 'paste',
                  child: Text('粘贴书源'),
                ),
                // 扫描二维码导入（对应原项目 qrCodeResult）
                const PopupMenuItem<String>(
                  value: 'scanQr',
                  child: Text('扫描二维码导入'),
                ),
                // 调试书源（对应原项目 menu_debug_source）
                const PopupMenuItem<String>(
                  value: 'debug',
                  child: Text('调试书源'),
                ),
                // 测试书源（对应原项目 menu_search）
                const PopupMenuItem<String>(
                  value: 'search',
                  child: Text('测试书源'),
                ),
                // 设置源变量（对应原项目 menu_set_source_variable）
                const PopupMenuItem<String>(
                  value: 'setVariable',
                  child: Text('设置源变量'),
                ),
                // 二维码分享（对应原项目 menu_share_qr）
                const PopupMenuItem<String>(
                  value: 'shareQr',
                  child: Text('二维码分享'),
                ),
                // 文字分享（对应原项目 menu_share_str）
                const PopupMenuItem<String>(
                  value: 'shareStr',
                  child: Text('文字分享'),
                ),
                // 帮助（对应原项目 menu_help）
                const PopupMenuItem<String>(
                  value: 'help',
                  child: Text('帮助'),
                ),
              ],
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: _tabLabels.map((label) => Tab(text: label)).toList(),
          ),
        ),
        body: Column(
          children: [
            // 顶部控件（对应原项目 binding 中的 cbIsEnable/cbIsEnableExplore/cbIsEnableCookie/spType）
            _buildTopControls(context, state, notifier),
            // Tab 内容
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildTabContent(
                    fields: sourceFieldDefs,
                    values: state.sourceFields,
                    onUpdate: notifier.updateSourceField,
                  ),
                  _buildTabContent(
                    fields: searchFieldDefs,
                    values: state.searchFields,
                    onUpdate: notifier.updateSearchField,
                  ),
                  _buildTabContent(
                    fields: exploreFieldDefs,
                    values: state.exploreFields,
                    onUpdate: notifier.updateExploreField,
                  ),
                  _buildTabContent(
                    fields: infoFieldDefs,
                    values: state.infoFields,
                    onUpdate: notifier.updateInfoField,
                  ),
                  _buildTabContent(
                    fields: tocFieldDefs,
                    values: state.tocFields,
                    onUpdate: notifier.updateTocField,
                  ),
                  _buildTabContent(
                    fields: contentFieldDefs,
                    values: state.contentFields,
                    onUpdate: notifier.updateContentField,
                  ),
                ],
              ),
            ),
            // 键盘工具栏（对应原项目 softKeyboardTool）
            KeyboardToolPop(
              focusNode: _currentFocusNode,
              callback: this,
            ),
          ],
        ),
      ),
    );
  }

  /// 构建顶部控件（对应原项目 binding 中的顶部控件区域）
  Widget _buildTopControls(
    BuildContext context,
    BookSourceEditState state,
    BookSourceEditViewModel notifier,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).dividerColor,
            width: 0.5,
          ),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.start,
        spacing: 16,
        runSpacing: 4,
        children: [
          // 启用搜索（对应原项目 cbIsEnable）
          _buildSwitchItem(
            label: '启用搜索',
            value: state.enabled,
            onChanged: (v) => notifier.toggleEnabled(v),
          ),
          // 启用发现（对应原项目 cbIsEnableExplore）
          _buildSwitchItem(
            label: '启用发现',
            value: state.enabledExplore,
            onChanged: (v) => notifier.toggleEnabledExplore(v),
          ),
          // 自动保存Cookie（对应原项目 cbIsEnableCookie）
          _buildSwitchItem(
            label: '自动保存Cookie',
            value: state.enabledCookieJar,
            onChanged: (v) => notifier.toggleEnabledCookieJar(v),
          ),
          // 书源类型选择器（对应原项目 spType）
          _buildTypeSelector(context, state, notifier),
        ],
      ),
    );
  }

  /// 构建开关项
  Widget _buildSwitchItem({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 13)),
        Switch(
          value: value,
          onChanged: onChanged,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ],
    );
  }

  /// 构建书源类型选择器（对应原项目 spType）
  Widget _buildTypeSelector(
    BuildContext context,
    BookSourceEditState state,
    BookSourceEditViewModel notifier,
  ) {
    const typeLabels = ['默认', '音频', '图片', '文件'];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('类型: ', style: TextStyle(fontSize: 13)),
        DropdownButton<int>(
          value: state.bookSourceType,
          isDense: true,
          underline: const SizedBox.shrink(),
          items: List.generate(
            typeLabels.length,
            (i) => DropdownMenuItem(value: i, child: Text(typeLabels[i])),
          ),
          onChanged: (value) {
            if (value != null) {
              notifier.updateBookSourceType(value);
            }
          },
        ),
      ],
    );
  }

  /// 构建 Tab 内容（对应原项目 recyclerView + adapter）
  Widget _buildTabContent({
    required List<EditFieldDef> fields,
    required Map<String, String?> values,
    required void Function(String key, String? value) onUpdate,
  }) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: fields.length,
      itemBuilder: (context, index) {
        final field = fields[index];
        final value = values[field.key] ?? '';
        return _EditFieldItem(
          key: ValueKey('edit_${field.key}'),
          field: field,
          value: value,
          onUpdate: onUpdate,
          onFocusChanged: (focusNode) {
            _activeFocusNode = focusNode;
            _activeFieldKey = field.key;
          },
        );
      },
    );
  }

  // ==================== 保存操作 ====================

  /// 保存书源（对应原项目 menu_save）
  Future<void> _saveSource(BookSourceEditViewModel notifier) async {
    final source = await notifier.save();

    if (!mounted) return;

    if (source != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('书源已保存')),
      );
      Navigator.pop(context, source.bookSourceUrl);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('保存失败，书源名称和URL不能为空')),
      );
    }
  }

  // ==================== 菜单操作 ====================

  /// 处理菜单操作（对应原项目 onCompatOptionsItemSelected）
  Future<void> _handleMenuAction(
    String action,
    BookSourceEditViewModel notifier,
  ) async {
    switch (action) {
      // 登录（对应原项目 menu_login）
      case 'login':
        final source = await notifier.save();
        if (!mounted) return;
        if (source != null) {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => SourceLoginActivity(
                sourceKey: source.bookSourceUrl,
                sourceType: 'bookSource',
              ),
            ),
          );
        }

      // 清除Cookie（对应原项目 menu_clear_cookie）
      case 'clearCookie':
        final source = notifier.buildCurrentSource();
        notifier.clearCookie(source.bookSourceUrl);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cookie已清除')),
        );

      // 自动补全（对应原项目 menu_auto_complete）
      case 'autoComplete':
        notifier.toggleAutoComplete();

      // 复制书源（对应原项目 menu_copy_source）
      case 'copy':
        _copySource(notifier);

      // 粘贴书源（对应原项目 menu_paste_source）
      case 'paste':
        final source = await notifier.pasteSource();
        if (!mounted) return;
        if (source != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('书源已粘贴')),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('剪贴板中没有有效的书源数据')),
          );
        }

      // 扫描二维码导入（对应原项目 qrCodeResult）
      case 'scanQr':
        final result = await QrCodeResult.launch();
        if (!mounted) return;
        if (result != null && result.isNotEmpty) {
          final source = notifier.importSource(result);
          if (source != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('书源已导入')),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('二维码内容不是有效的书源数据')),
            );
          }
        }

      // 调试书源（对应原项目 menu_debug_source）
      case 'debug':
        final source = await notifier.save();
        if (!mounted) return;
        if (source != null) {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => BookSourceDebugScreen(
                bookSourceUrl: source.bookSourceUrl,
              ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('保存失败，无法调试')),
          );
        }

      // 测试书源（对应原项目 menu_search）
      case 'search':
        final source = await notifier.save();
        if (!mounted) return;
        if (source != null) {
          final sourceName = source.bookSourceName.replaceAll(':', '');
          final searchScope = '$sourceName::${source.bookSourceUrl}';
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => SearchScreen(searchScope: searchScope),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('保存失败，无法测试')),
          );
        }

      // 设置源变量（对应原项目 menu_set_source_variable）
      case 'setVariable':
        _setSourceVariable(notifier);

      // 二维码分享（对应原项目 menu_share_qr）
      case 'shareQr':
        _shareSourceQr(notifier);

      // 文字分享（对应原项目 menu_share_str）
      case 'shareStr':
        _shareSourceText(notifier);

      // 帮助（对应原项目 menu_help）
      case 'help':
        _showHelp();
    }
  }

  /// 复制书源到剪贴板（对应原项目 menu_copy_source）
  void _copySource(BookSourceEditViewModel notifier) {
    try {
      final source = notifier.buildCurrentSource();
      final jsonMap = source.toJson();
      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonMap);
      Clipboard.setData(ClipboardData(text: jsonString));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('书源已复制到剪贴板')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('复制失败: $e')),
      );
    }
  }

  /// 文字分享（对应原项目 menu_share_str）
  void _shareSourceText(BookSourceEditViewModel notifier) {
    try {
      final source = notifier.buildCurrentSource();
      final jsonString = jsonEncode(source.toJson());
      SharePlus.instance.share(
        ShareParams(
          text: jsonString,
          subject: '分享书源: ${source.bookSourceName}',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('分享失败: $e')),
      );
    }
  }

  /// 设置源变量（对应原项目 menu_set_source_variable + setSourceVariable）
  Future<void> _setSourceVariable(BookSourceEditViewModel notifier) async {
    final source = await notifier.save();
    if (!mounted) return;
    if (source == null) return;

    final comment = source.getDisplayVariableComment(
      '源变量可在js中通过source.getVariable()获取',
    );
    final variable = source.getVariable();

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => VariableDialog(
        title: '设置源变量',
        variableKey: source.getKey(),
        variable: variable,
        comment: comment,
        callback: this,
      ),
    );
  }

  /// 显示帮助（对应原项目 menu_help -> showHelp("ruleHelp")）
  void _showHelp() {
    try {
      rootBundle.loadString('assets/web/help/md/ruleHelp.md').then((mdText) {
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (context) => TextDialog(
            title: '帮助',
            content: mdText,
            mode: TextDialogMode.md,
          ),
        );
      }).catchError((e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('加载帮助文件失败: $e')),
        );
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('加载帮助文件失败: $e')),
      );
    }
  }

  /// 插入分组（对应原项目 alertGroups）
  Future<void> _alertGroups() async {
    try {
      final groups = await appDb.bookSourceDao.allGroups();
      if (!mounted) return;
      if (groups.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('没有可用的分组')),
        );
        return;
      }
      showDialog(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('插入分组'),
          children: groups.map((group) {
            return SimpleDialogOption(
              child: Text(group),
              onPressed: () {
                Navigator.pop(context);
                sendText(group);
              },
            );
          }).toList(),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('获取分组失败: $e')),
      );
    }
  }

  /// 选择文件（对应原项目 selectDoc.launch）
  Future<void> _selectFile() async {
    try {
      // 使用 file_selector 选择文件
      final result = await _pickFile();
      if (result != null && result.isNotEmpty) {
        sendText(result);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('选择文件失败: $e')),
      );
    }
  }

  /// 文件选择辅助方法
  Future<String?> _pickFile() async {
    try {
      // 使用 file_selector 包选择文件
      final file = await openFile();
      if (file != null) {
        return file.path;
      }
    } catch (e) {
      // file_selector 不可用时忽略
    }
    return null;
  }

  /// 二维码分享（对应原项目 menu_share_qr）
  void _shareSourceQr(BookSourceEditViewModel notifier) {
    try {
      final source = notifier.buildCurrentSource();
      final jsonStr = jsonEncode(source.toJson());

      final qrKey = GlobalKey();

      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('书源二维码'),
          content: SizedBox(
            width: 200,
            height: 200,
            child: RepaintBoundary(
              key: qrKey,
              child: PrettyQrView.data(
                data: jsonStr,
                decoration: const PrettyQrDecoration(
                  shape: PrettyQrSmoothSymbol(roundFactor: 0),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('关闭'),
            ),
            TextButton(
              onPressed: () async {
                final navigator = Navigator.of(dialogContext);
                final messenger = ScaffoldMessenger.of(context);
                try {
                  final boundary = qrKey.currentContext
                      ?.findRenderObject() as RenderRepaintBoundary?;
                  if (boundary == null) {
                    if (!mounted) return;
                    messenger.showSnackBar(
                      const SnackBar(content: Text('无法生成二维码图片')),
                    );
                    return;
                  }
                  final image = await boundary.toImage(pixelRatio: 3.0);
                  final byteData =
                      await image.toByteData(format: ui.ImageByteFormat.png);
                  final pngBytes = byteData?.buffer.asUint8List();
                  if (pngBytes == null || pngBytes.isEmpty) {
                    if (!mounted) return;
                    messenger.showSnackBar(
                      const SnackBar(content: Text('二维码图片生成失败')),
                    );
                    return;
                  }
                  final tempDir = await getTemporaryDirectory();
                  final file = File('${tempDir.path}/qr_code.png');
                  await file.writeAsBytes(pngBytes);
                  await SharePlus.instance.share(
                    ShareParams(
                      files: [XFile(file.path)],
                      subject: source.bookSourceName,
                    ),
                  );
                  if (!mounted) return;
                  navigator.pop();
                } catch (e) {
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(content: Text('分享失败: $e')),
                  );
                }
              },
              child: const Text('分享'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('生成二维码失败: $e')),
      );
    }
  }

  /// 退出确认对话框（对应原项目 finish() 中的 alert）
  Future<void> _showExitConfirmDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('退出'),
        content: const Text('未保存的修改将丢失，确定退出吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确定'),
          ),
        ],
      ),
    );

    if (result == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  // ==================== KeyboardToolCallback 实现 ====================

  @override
  List<KeyboardHelpAction> helpActions() {
    final actions = <KeyboardHelpAction>[
      const KeyboardHelpAction(label: '插入URL参数', value: 'urlOption'),
      const KeyboardHelpAction(label: '书源教程', value: 'ruleHelp'),
      const KeyboardHelpAction(label: 'js教程', value: 'jsHelp'),
      const KeyboardHelpAction(label: '正则教程', value: 'regexHelp'),
    ];
    // 根据当前焦点输入框的 tag 动态添加帮助选项（对应原项目 helpActions）
    if (_activeFieldKey == 'bookSourceGroup') {
      actions.add(const KeyboardHelpAction(label: '插入分组', value: 'addGroup'));
    } else {
      actions.add(const KeyboardHelpAction(label: '选择文件', value: 'selectFile'));
    }
    return actions;
  }

  @override
  void onHelpActionSelect(String action) {
    switch (action) {
      case 'addGroup':
        _alertGroups();
      case 'urlOption':
        showDialog(
          context: context,
          builder: (_) => UrlOptionDialog(
            callback: _UrlOptionCallback(this),
          ),
        );
        break;
      case 'ruleHelp':
      case 'jsHelp':
      case 'regexHelp':
        _showHelp();
        break;
      case 'selectFile':
        _selectFile();
        break;
    }
  }

  @override
  void sendText(String text) {
    if (text.isEmpty) return;
    // 对应原项目 sendText：在当前焦点输入框的光标位置插入文本
    final focusNode = _activeFocusNode;
    if (focusNode == null || !focusNode.hasFocus) return;
    // 查找当前焦点对应的 EditableText state 并插入文本
    final editableContext = focusNode.context;
    if (editableContext == null) return;
    final editableState = editableContext.findAncestorStateOfType<EditableTextState>();
    if (editableState != null) {
      final textEditingValue = editableState.currentTextEditingValue;
      final selStart = textEditingValue.selection.start;
      final selEnd = textEditingValue.selection.end;
      final newText = textEditingValue.text.replaceRange(
        selStart < 0 ? 0 : selStart,
        selEnd < 0 ? 0 : selEnd,
        text,
      );
      final newSelection = TextSelection.collapsed(
        offset: (selStart < 0 ? 0 : selStart) + text.length,
      );
      editableState.userUpdateTextEditingValue(
        TextEditingValue(text: newText, selection: newSelection),
        SelectionChangedCause.keyboard,
      );
    }
  }

  // ==================== VariableDialogCallback 实现 ====================

  @override
  void setVariable(String key, String? variable) {
    final notifier = ref.read(bookSourceEditViewModelProvider.notifier);
    final source = notifier.buildCurrentSource();
    source.setVariable(variable);
  }
}

/// URL 选项回调（对应原项目 UrlOptionCallback）
class _UrlOptionCallback implements UrlOptionCallback {
  final _BookSourceEditActivityState _state;
  _UrlOptionCallback(this._state);

  @override
  void onSuccess(String jsonOptions) {
    _state.sendText(jsonOptions);
  }
}

/// 编辑字段组件（对应原项目 ItemSourceEditBinding）
///
/// 使用独立 StatefulWidget 管理 TextEditingController，
/// 避免重建时光标重置问题
class _EditFieldItem extends StatefulWidget {
  final EditFieldDef field;
  final String value;
  final void Function(String key, String? value) onUpdate;
  final void Function(FocusNode focusNode) onFocusChanged;

  const _EditFieldItem({
    super.key,
    required this.field,
    required this.value,
    required this.onUpdate,
    required this.onFocusChanged,
  });

  @override
  State<_EditFieldItem> createState() => _EditFieldItemState();
}

class _EditFieldItemState extends State<_EditFieldItem> {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant _EditFieldItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 仅在外部值变更时更新控制器（避免用户输入时重置光标）
    if (widget.value != oldWidget.value && widget.value != _controller.text) {
      _isUpdating = true;
      final selection = _controller.selection;
      _controller.text = widget.value;
      // 尝试保持光标位置
      if (selection.start >= 0 && selection.start <= widget.value.length) {
        _controller.selection = selection;
      }
      _isUpdating = false;
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus) {
      widget.onFocusChanged(_focusNode);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        decoration: InputDecoration(
          labelText: widget.field.label,
          hintText: widget.field.hint.isNotEmpty ? widget.field.hint : null,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
        maxLines: widget.field.maxLines,
        onChanged: (v) {
          if (!_isUpdating) {
            widget.onUpdate(widget.field.key, v);
          }
        },
      ),
    );
  }
}
