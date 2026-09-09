/// 书源编辑界面 - 对应原 Android 项目的 BookSourceEditActivity.kt
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/helpers/config/theme_config.dart';
import 'package:legava_flutter/ui/book/search/book_search_activity.dart';
import 'package:legava_flutter/ui/book/source/debug/book_source_debug_activity.dart';
import 'package:legava_flutter/ui/login/source_login_activity.dart';
import 'package:legava_flutter/ui/qrcode/qrcode_result.dart';
import 'package:legava_flutter/ui/widget/dialog/text_dialog.dart';
import 'package:legava_flutter/ui/widget/dialog/url_option_dialog.dart';
import 'package:legava_flutter/ui/widget/dialog/variable_dialog.dart';
import 'package:legava_flutter/ui/widget/keyboard/keyboard_tool_pop.dart';
import 'package:legava_flutter/ui/widget/text/edit_entity.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:share_plus/share_plus.dart';

import 'book_source_edit_adapter.dart';
import 'book_source_edit_view_model.dart';

/// 书源编辑界面 - 对应原 Android 项目的 BookSourceEditActivity.kt
class BookSourceEditActivity extends ConsumerStatefulWidget {
  final String? bookSourceUrl; // null 表示新建

  const BookSourceEditActivity({super.key, this.bookSourceUrl});

  @override
  ConsumerState<BookSourceEditActivity> createState() =>
      _BookSourceEditActivityState();
}

class _BookSourceEditActivityState extends ConsumerState<BookSourceEditActivity>
    with SingleTickerProviderStateMixin
    implements KeyboardToolCallback, VariableDialogCallback {
  late TabController _tabController;
  final FocusNode _currentFocusNode = FocusNode();
  String? _activeFieldKey;

  /// 每个 Tab 对应的 Adapter GlobalKey，用于访问 CodeForgeController
  final List<GlobalKey<BookSourceEditAdapterState>> _adapterKeys =
      List.generate(6, (_) => GlobalKey<BookSourceEditAdapterState>());

  /// Tab 标签列表（对应原项目 initView 中的 tabLayout）
  static final List<String> _tabLabels = [
    AppI18n.t('base_label'),
    AppI18n.t('action_search'),
    AppI18n.t('discovery'),
    AppI18n.t('source_tab_info'),
    AppI18n.t('chapter_list'),
    AppI18n.t('main_body'),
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
    final theme = Theme.of(context);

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
            widget.bookSourceUrl == null
                ? 'new_book_source'.getString(context)
                : 'edit_book_source'.getString(context),
          ),
          actions: [
            // 保存按钮（对应原项目 menu_save，showAsAction="always"，排在调试前面）
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: () => _saveSource(notifier),
              tooltip: 'action_save'.getString(context),
            ),
            // 调试书源按钮（对应原项目 menu_debug_source，showAsAction="always"）
            IconButton(
              icon: const Icon(Icons.bug_report),
              onPressed: () => _handleMenuAction('debug', notifier),
              tooltip: 'debug_book_source'.getString(context),
            ),
            // 更多菜单（对应原项目 onCreateOptionsMenu）
            PopupMenuButton<String>(
              iconColor: Theme.of(context).appBarTheme.foregroundColor,
              tooltip: 'more_options'.getString(context),
              onSelected: (value) => _handleMenuAction(value, notifier),
              itemBuilder: (context) => [
                // 登录（仅 loginUrl 非空时显示，对应原项目 onMenuOpened）
                if (notifier.loginUrl != null &&
                    notifier.loginUrl!.trim().isNotEmpty)
                  PopupMenuItem<String>(
                    value: 'login',
                    child: Text('login'.getString(context)),
                  ),
                // 搜索（对应原项目 menu_search）
                PopupMenuItem<String>(
                  value: 'search',
                  child: Text('action_search'.getString(context)),
                ),
                // 清除Cookie（对应原项目 menu_clear_cookie）
                PopupMenuItem<String>(
                  value: 'clearCookie',
                  child: Text('clear_cookie'.getString(context)),
                ),
                // 自动补全（可勾选，对应原项目 menu_auto_complete）
                PopupMenuItem<String>(
                  value: 'autoComplete',
                  child: Row(
                    children: [
                      Expanded(child: Text('auto_complete'.getString(context))),
                      if (state.autoComplete) const Icon(Icons.check, size: 18),
                    ],
                  ),
                ),
                // 复制书源（对应原项目 menu_copy_source）
                PopupMenuItem<String>(
                  value: 'copy',
                  child: Text('copy_book_source'.getString(context)),
                ),
                // 粘贴书源（对应原项目 menu_paste_source）
                PopupMenuItem<String>(
                  value: 'paste',
                  child: Text('paste_book_source'.getString(context)),
                ),
                // 设置源变量（对应原项目 menu_set_source_variable）
                PopupMenuItem<String>(
                  value: 'setVariable',
                  child: Text('set_source_variable'.getString(context)),
                ),
                // 扫描二维码导入（对应原项目 menu_qr_code_camera）
                PopupMenuItem<String>(
                  value: 'scanQr',
                  child: Text('scan_qr_import'.getString(context)),
                ),
                // 二维码分享（对应原项目 menu_share_qr）
                PopupMenuItem<String>(
                  value: 'shareQr',
                  child: Text('qr_share'.getString(context)),
                ),
                // 文字分享（对应原项目 menu_share_str）
                PopupMenuItem<String>(
                  value: 'shareStr',
                  child: Text('text_share'.getString(context)),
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
            // 顶部控件（对应原项目 binding 中的 cbIsEnable/cbIsEnableExplore/cbIsEnableCookie/spType）
            // 原项目布局：TitleBar → HorizontalScrollView(CheckBox+Spinner) → TabLayout → RecyclerView
            _buildTopControls(context, state, notifier),
            // TabLayout - 独立于AppBar，对应原项目 TabLayout（有独立背景色和elevation）
            Material(
              color: theme.colorScheme.surface,
              elevation: 3,
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                // 对齐原项目 BookSourceEditActivity.kt:190:
                //   setSelectedTabIndicatorColor(accentColor)
                // accentColor 来自 ThemeStore.accentColor = ThemeConfig.getAccentColor()
                labelColor: Color(ThemeConfig.getAccentColor()),
                unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                indicatorColor: Color(ThemeConfig.getAccentColor()),
                tabs: _tabLabels.map((label) => Tab(text: label)).toList(),
              ),
            ),
            // Tab 内容
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildTabContent(
                    tabIndex: 0,
                    fields: sourceFieldDefs,
                    values: state.sourceFields,
                    onUpdate: notifier.updateSourceField,
                  ),
                  _buildTabContent(
                    tabIndex: 1,
                    fields: searchFieldDefs,
                    values: state.searchFields,
                    onUpdate: notifier.updateSearchField,
                  ),
                  _buildTabContent(
                    tabIndex: 2,
                    fields: exploreFieldDefs,
                    values: state.exploreFields,
                    onUpdate: notifier.updateExploreField,
                  ),
                  _buildTabContent(
                    tabIndex: 3,
                    fields: infoFieldDefs,
                    values: state.infoFields,
                    onUpdate: notifier.updateInfoField,
                  ),
                  _buildTabContent(
                    tabIndex: 4,
                    fields: tocFieldDefs,
                    values: state.tocFields,
                    onUpdate: notifier.updateTocField,
                  ),
                  _buildTabContent(
                    tabIndex: 5,
                    fields: contentFieldDefs,
                    values: state.contentFields,
                    onUpdate: notifier.updateContentField,
                  ),
                ],
              ),
            ),
            // 键盘工具栏（对应原项目 softKeyboardTool）
            KeyboardToolPop(focusNode: _currentFocusNode, callback: this),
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
          bottom: BorderSide(color: Theme.of(context).dividerColor, width: 0.5),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.start,
        spacing: 16,
        runSpacing: 4,
        children: [
          // 书源类型选择器（对应原项目 spType，原项目类型在前开关在后）
          _buildTypeSelector(context, state, notifier),
          // 启用搜索（对应原项目 cbIsEnable）
          _buildSwitchItem(
            label: 'enable_search'.getString(context),
            value: state.enabled,
            onChanged: (v) => notifier.toggleEnabled(v),
          ),
          // 启用发现（对应原项目 cbIsEnableExplore）
          _buildSwitchItem(
            label: 'enable_explore'.getString(context),
            value: state.enabledExplore,
            onChanged: (v) => notifier.toggleEnabledExplore(v),
          ),
          // 自动保存Cookie（对应原项目 cbIsEnableCookie）
          _buildSwitchItem(
            label: 'auto_save_cookie_label'.getString(context),
            value: state.enabledCookieJar,
            onChanged: (v) => notifier.toggleEnabledCookieJar(v),
          ),
        ],
      ),
    );
  }

  /// 构建开关项 - 对应原项目 ThemeCheckBox
  Widget _buildSwitchItem({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Checkbox(
          value: value,
          onChanged: (v) => onChanged(v ?? false),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        Text(label, style: const TextStyle(fontSize: 13)),
      ],
    );
  }

  /// 构建书源类型选择器（对应原项目 spType）
  Widget _buildTypeSelector(
    BuildContext context,
    BookSourceEditState state,
    BookSourceEditViewModel notifier,
  ) {
    final typeLabels = [
      'text_type'.getString(context),
      'audio'.getString(context),
      'image_type'.getString(context),
      'file_type'.getString(context),
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('type_label'.getString(context), style: const TextStyle(fontSize: 13)),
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
    required int tabIndex,
    required List<EditFieldDef> fields,
    required Map<String, String?> values,
    required void Function(String key, String? value) onUpdate,
  }) {
    final editEntities = fields.map((field) {
      return EditEntity(
        key: field.key,
        value: values[field.key],
        hint: field.label,
        maxLines: field.maxLines,
      );
    }).toList();

    return BookSourceEditAdapter(
      key: _adapterKeys[tabIndex],
      editEntities: editEntities,
      onValueChanged: onUpdate,
      onFocusChanged: (key) {
        _activeFieldKey = key;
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
        SnackBar(content: Text('book_source_saved'.getString(context))),
      );
      Navigator.pop(context, source.bookSourceUrl);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('save_failed_name_url_empty'.getString(context)),
        ),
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
          SnackBar(content: Text('cookie_cleared'.getString(context))),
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
            SnackBar(content: Text('book_source_pasted'.getString(context))),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'clipboard_no_valid_book_source'.getString(context),
              ),
            ),
          );
        }

      // 扫描二维码导入（对应原项目 qrCodeResult）
      case 'scanQr':
        final result = await QrCodeResult.launch();
        if (!mounted) return;
        if (result != null && result.isNotEmpty) {
          final source = await notifier.importSource(result);
          if (source != null) {
            // 导入成功后刷新编辑界面（对应原项目 importSource { upSourceView(it) }）
            notifier.loadSource(source);
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('book_source_imported'.getString(context)),
              ),
            );
          } else {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('qr_not_valid_book_source'.getString(context)),
              ),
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
              builder: (context) =>
                  BookSourceDebugScreen(bookSourceUrl: source.bookSourceUrl),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('save_failed_no_debug'.getString(context))),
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
            SnackBar(content: Text('save_failed_no_test'.getString(context))),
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
        SnackBar(
          content: Text('book_source_copied_to_clipboard'.getString(context)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('copy_failed_arg', [e]))),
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
          subject: AppI18n.tFormat('share_book_source_arg', [
            source.bookSourceName,
          ]),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('share_failed_arg', [e]))),
      );
    }
  }

  /// 设置源变量（对应原项目 menu_set_source_variable + setSourceVariable）
  Future<void> _setSourceVariable(BookSourceEditViewModel notifier) async {
    final source = await notifier.save();
    if (!mounted) return;
    if (source == null) return;

    final comment = source.getDisplayVariableComment(
      AppI18n.t('source_variable_js_hint'),
    );
    final variable = source.getVariable();

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => VariableDialog(
        title: AppI18n.t('set_source_variable'),
        variableKey: source.getKey(),
        variable: variable,
        comment: comment,
        callback: this,
      ),
    );
  }

  /// 显示帮助（对应原项目 menu_help -> showHelp("ruleHelp")）
  /// 显示帮助文件（对应原项目 showHelp）
  /// [helpName] 帮助文件名称：ruleHelp、jsHelp、regexHelp
  void _showHelp([String helpName = 'ruleHelp']) {
    try {
      rootBundle
          .loadString('assets/web/help/md/$helpName.md')
          .then((mdText) {
            if (!mounted) return;
            showDialog(
              context: context,
              builder: (context) => TextDialog(
                title: 'help'.getString(context),
                content: mdText,
                mode: TextDialogMode.md,
              ),
            );
          })
          .catchError((e) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(AppI18n.tFormat('load_help_failed', [e]))),
            );
          });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('load_help_failed', [e]))),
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
          SnackBar(content: Text('no_available_group'.getString(context))),
        );
        return;
      }
      showDialog(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text('insert_group'.getString(context)),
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
        SnackBar(content: Text(AppI18n.tFormat('get_groups_failed_arg', [e]))),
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
        SnackBar(content: Text(AppI18n.tFormat('select_file_failed_arg', [e]))),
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
          title: Text('book_source_qr'.getString(context)),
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
              child: Text('close'.getString(context)),
            ),
            TextButton(
              onPressed: () async {
                final navigator = Navigator.of(dialogContext);
                final messenger = ScaffoldMessenger.of(context);
                try {
                  final boundary =
                      qrKey.currentContext?.findRenderObject()
                          as RenderRepaintBoundary?;
                  if (boundary == null) {
                    if (!mounted) return;
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text('cannot_generate_qr'.getString(context)),
                      ),
                    );
                    return;
                  }
                  final image = await boundary.toImage(pixelRatio: 3.0);
                  final byteData = await image.toByteData(
                    format: ui.ImageByteFormat.png,
                  );
                  final pngBytes = byteData?.buffer.asUint8List();
                  if (pngBytes == null || pngBytes.isEmpty) {
                    if (!mounted) return;
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          'qr_image_generate_failed'.getString(context),
                        ),
                      ),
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
                    SnackBar(
                      content: Text(AppI18n.tFormat('share_failed_arg', [e])),
                    ),
                  );
                }
              },
              child: Text('share'.getString(context)),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('generate_qr_failed_arg', [e]))),
      );
    }
  }

  /// 退出确认对话框（对应原项目 finish() Line 213-226）
  ///
  /// 原项目:
  ///   alert(R.string.exit) {
  ///     setMessage(R.string.exit_no_save)  // "尚未保存，是否继续编辑"
  ///     positiveButton(R.string.yes)     // "是" - 留下继续编辑
  ///     negativeButton(R.string.no) { super.finish() }  // "否" - 退出
  ///   }
  Future<void> _showExitConfirmDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppI18n.t('exit')),
        content: Text(AppI18n.t('exit_no_save')),
        actions: [
          // negativeButton "否" - 退出页面
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppI18n.t('no')),
          ),
          // positiveButton "是" - 留下继续编辑
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppI18n.t('yes')),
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
      KeyboardHelpAction(
        label: 'help_action_insert_url_param'.getString(context),
        value: 'urlOption',
      ),
      KeyboardHelpAction(
        label: 'book_source_tutorial'.getString(context),
        value: 'ruleHelp',
      ),
      KeyboardHelpAction(
        label: 'help_action_js_tutorial'.getString(context),
        value: 'jsHelp',
      ),
      KeyboardHelpAction(
        label: 'help_action_regex_tutorial'.getString(context),
        value: 'regexHelp',
      ),
    ];
    // 根据当前焦点输入框的 tag 动态添加帮助选项（对应原项目 helpActions）
    if (_activeFieldKey == 'bookSourceGroup') {
      actions.add(
        KeyboardHelpAction(
          label: 'insert_group'.getString(context),
          value: 'addGroup',
        ),
      );
    } else {
      actions.add(
        KeyboardHelpAction(
          label: 'select_file'.getString(context),
          value: 'selectFile',
        ),
      );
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
          builder: (_) => UrlOptionDialog(callback: _UrlOptionCallback(this)),
        );
        break;
      case 'ruleHelp':
        _showHelp('ruleHelp');
        break;
      case 'jsHelp':
        _showHelp('jsHelp');
        break;
      case 'regexHelp':
        _showHelp('regexHelp');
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
    final activeKey = _activeFieldKey;
    if (activeKey == null) return;
    // 遍历所有 adapter 查找包含活跃字段的控制器
    for (final adapterKey in _adapterKeys) {
      final adapterState = adapterKey.currentState;
      if (adapterState == null) continue;
      final controller = adapterState.getController(activeKey);
      if (controller != null) {
        controller.insertAtCurrentCursor(text);
        return;
      }
    }
  }

  // ==================== VariableDialogCallback 实现 ====================

  @override
  void setVariable(String key, String? variable) {
    final notifier = ref.read(bookSourceEditViewModelProvider.notifier);
    // 更新状态中的源变量（对应原项目 viewModel.bookSource?.setVariable(variable)）
    notifier.updateSourceVariable(variable);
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
