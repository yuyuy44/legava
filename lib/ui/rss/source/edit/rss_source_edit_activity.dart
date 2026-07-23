/// 订阅源编辑主页面 - 对应原项目的 RssSourceEditActivity.kt
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/data/entities/rss_source.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:legava_flutter/helpers/config/local_config.dart';
import 'package:legava_flutter/helpers/config/theme_config.dart';
import 'package:legava_flutter/ui/qrcode/qrcode_result.dart';
import 'package:legava_flutter/ui/login/source_login_activity.dart';
import 'package:legava_flutter/ui/rss/source/debug/rss_source_debug_activity.dart';
import 'package:legava_flutter/ui/widget/dialog/text_dialog.dart';
import 'package:legava_flutter/ui/widget/dialog/url_option_dialog.dart';
import 'package:legava_flutter/ui/widget/dialog/variable_dialog.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:share_plus/share_plus.dart';
import 'package:legava_flutter/ui/widget/keyboard/keyboard_tool_pop.dart';
import 'rss_source_edit_view_model.dart';

/// 订阅源编辑主页面
class RssSourceEditActivity extends ConsumerStatefulWidget {
  final String? sourceUrl; // null 表示新建

  const RssSourceEditActivity({super.key, this.sourceUrl});

  @override
  ConsumerState<RssSourceEditActivity> createState() =>
      _RssSourceEditActivityState();
}

class _RssSourceEditActivityState extends ConsumerState<RssSourceEditActivity>
    with SingleTickerProviderStateMixin
    implements KeyboardToolCallback {
  final _formKey = GlobalKey<FormState>();
  late TabController _tabController;
  final FocusNode _currentFocusNode = FocusNode();
  String? _activeFieldKey;

  // 标记是否已加载初始数据，避免 _isModified 在初始化时误判
  bool _initialized = false;

  // 基础字段
  late TextEditingController _sourceNameController;
  late TextEditingController _sourceUrlController;
  late TextEditingController _sourceIconController;
  late TextEditingController _sourceGroupController;
  late TextEditingController _sourceCommentController;
  late TextEditingController _sortUrlController;
  late TextEditingController _loginUrlController;
  late TextEditingController _headerController;
  late TextEditingController _loginUiController;
  late TextEditingController _loginCheckJsController;
  late TextEditingController _coverDecodeJsController;
  late TextEditingController _variableCommentController;
  late TextEditingController _concurrentRateController;
  late TextEditingController _jsLibController;
  late TextEditingController _enabledCookieJarController;
  late TextEditingController _singleUrlController;

  // 列表字段
  late TextEditingController _ruleArticlesController;
  late TextEditingController _ruleNextPageController;
  late TextEditingController _ruleTitleController;
  late TextEditingController _rulePubDateController;
  late TextEditingController _ruleDescriptionController;
  late TextEditingController _ruleImageController;
  late TextEditingController _ruleLinkController;

  // WebView 字段
  late TextEditingController _enableJsController;
  late TextEditingController _loadWithBaseUrlController;
  late TextEditingController _ruleContentController;
  late TextEditingController _styleController;
  late TextEditingController _injectJsController;
  late TextEditingController _contentWhitelistController;
  late TextEditingController _contentBlacklistController;
  late TextEditingController _shouldOverrideUrlLoadingController;

  bool _enableJs = true;
  bool _loadWithBaseUrl = true;
  bool _singleUrl = false;
  bool _enabledCookieJar = true;
  bool _enabled = true;
  int _articleStyle = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _initControllers();

    // 加载现有源（对应原项目 Line 83-85）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(rssSourceEditViewModelProvider.notifier)
          .initData(widget.sourceUrl);
      // 对应原项目 onPostCreate（Line 88-93）:
      // 若本地规则帮助版本号不是最新，则显示 "ruleHelp" 帮助
      if (!LocalConfig.ruleHelpVersionIsLast) {
        _showHelp('ruleHelp');
      }
    });
  }

  void _initControllers() {
    // 基础字段
    _sourceNameController = TextEditingController();
    _sourceUrlController = TextEditingController();
    _sourceIconController = TextEditingController();
    _sourceGroupController = TextEditingController();
    _sourceCommentController = TextEditingController();
    _sortUrlController = TextEditingController();
    _loginUrlController = TextEditingController();
    _headerController = TextEditingController();
    _loginUiController = TextEditingController();
    _loginCheckJsController = TextEditingController();
    _coverDecodeJsController = TextEditingController();
    _variableCommentController = TextEditingController();
    _concurrentRateController = TextEditingController();
    _jsLibController = TextEditingController();
    _enabledCookieJarController = TextEditingController();
    _singleUrlController = TextEditingController();

    // 列表字段
    _ruleArticlesController = TextEditingController();
    _ruleNextPageController = TextEditingController();
    _ruleTitleController = TextEditingController();
    _rulePubDateController = TextEditingController();
    _ruleDescriptionController = TextEditingController();
    _ruleImageController = TextEditingController();
    _ruleLinkController = TextEditingController();

    // WebView 字段
    _enableJsController = TextEditingController();
    _loadWithBaseUrlController = TextEditingController();
    _ruleContentController = TextEditingController();
    _styleController = TextEditingController();
    _injectJsController = TextEditingController();
    _contentWhitelistController = TextEditingController();
    _contentBlacklistController = TextEditingController();
    _shouldOverrideUrlLoadingController = TextEditingController();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _currentFocusNode.dispose();
    // 基础字段
    _sourceNameController.dispose();
    _sourceUrlController.dispose();
    _sourceIconController.dispose();
    _sourceGroupController.dispose();
    _sourceCommentController.dispose();
    _sortUrlController.dispose();
    _loginUrlController.dispose();
    _headerController.dispose();
    _loginUiController.dispose();
    _loginCheckJsController.dispose();
    _coverDecodeJsController.dispose();
    _variableCommentController.dispose();
    _concurrentRateController.dispose();
    _jsLibController.dispose();
    _enabledCookieJarController.dispose();
    _singleUrlController.dispose();
    // 列表字段
    _ruleArticlesController.dispose();
    _ruleNextPageController.dispose();
    _ruleTitleController.dispose();
    _rulePubDateController.dispose();
    _ruleDescriptionController.dispose();
    _ruleImageController.dispose();
    _ruleLinkController.dispose();
    // WebView 字段
    _enableJsController.dispose();
    _loadWithBaseUrlController.dispose();
    _ruleContentController.dispose();
    _styleController.dispose();
    _injectJsController.dispose();
    _contentWhitelistController.dispose();
    _contentBlacklistController.dispose();
    _shouldOverrideUrlLoadingController.dispose();
    super.dispose();
  }

  /// 从 ViewModel 更新 UI
  void _updateUI(RssSource? source) {
    if (source == null) return;

    // 基础字段
    _sourceNameController.text = source.sourceName;
    _sourceUrlController.text = source.sourceUrl;
    _sourceIconController.text = source.sourceIcon;
    _sourceGroupController.text = source.sourceGroup ?? '';
    _sourceCommentController.text = source.sourceComment ?? '';
    _sortUrlController.text = source.sortUrl ?? '';
    _loginUrlController.text = source.loginUrl ?? '';
    _headerController.text = source.header ?? '';
    _loginUiController.text = source.loginUi ?? '';
    _loginCheckJsController.text = source.loginCheckJs ?? '';
    _coverDecodeJsController.text = source.coverDecodeJs ?? '';
    _variableCommentController.text = source.variableComment ?? '';
    _concurrentRateController.text = source.concurrentRate ?? '';
    _jsLibController.text = source.jsLib ?? '';

    // 列表字段
    _ruleArticlesController.text = source.ruleArticles ?? '';
    _ruleNextPageController.text = source.ruleNextPage ?? '';
    _ruleTitleController.text = source.ruleTitle ?? '';
    _rulePubDateController.text = source.rulePubDate ?? '';
    _ruleDescriptionController.text = source.ruleDescription ?? '';
    _ruleImageController.text = source.ruleImage ?? '';
    _ruleLinkController.text = source.ruleLink ?? '';

    // WebView 字段
    _ruleContentController.text = source.ruleContent ?? '';
    _styleController.text = source.style ?? '';
    _injectJsController.text = source.injectJs ?? '';
    _contentWhitelistController.text = source.contentWhitelist ?? '';
    _contentBlacklistController.text = source.contentBlacklist ?? '';
    _shouldOverrideUrlLoadingController.text =
        source.shouldOverrideUrlLoading ?? '';

    // 布尔值
    setState(() {
      _enableJs = source.enableJs;
      _loadWithBaseUrl = source.loadWithBaseUrl;
      _singleUrl = source.singleUrl;
      _enabledCookieJar = source.enabledCookieJar;
      _enabled = source.enabled;
      _articleStyle = source.articleStyle;
      _initialized = true;
    });
  }

  /// 从 UI 获取 RssSource
  RssSource _getSourceFromUI() {
    final state = ref.read(rssSourceEditViewModelProvider);
    final existingSource = state.rssSource ?? RssSource();
    final viewModel = ref.read(rssSourceEditViewModelProvider.notifier);

    // 获取 ruleArticles 作为 preRule（对应原项目 source.ruleArticles）
    final ruleArticles = _ruleArticlesController.text.isEmpty
        ? null
        : _ruleArticlesController.text;

    return existingSource.copyWith(
      sourceName: _sourceNameController.text,
      sourceUrl: _sourceUrlController.text,
      sourceIcon: _sourceIconController.text,
      sourceGroup: _sourceGroupController.text.isEmpty
          ? null
          : _sourceGroupController.text,
      sourceComment: _sourceCommentController.text.isEmpty
          ? null
          : _sourceCommentController.text,
      sortUrl: _sortUrlController.text.isEmpty ? null : _sortUrlController.text,
      loginUrl: _loginUrlController.text.isEmpty
          ? null
          : _loginUrlController.text,
      header: _headerController.text.isEmpty ? null : _headerController.text,
      loginUi: _loginUiController.text.isEmpty ? null : _loginUiController.text,
      loginCheckJs: _loginCheckJsController.text.isEmpty
          ? null
          : _loginCheckJsController.text,
      coverDecodeJs: _coverDecodeJsController.text.isEmpty
          ? null
          : _coverDecodeJsController.text,
      variableComment: _variableCommentController.text.isEmpty
          ? null
          : _variableCommentController.text,
      concurrentRate: _concurrentRateController.text.isEmpty
          ? null
          : _concurrentRateController.text,
      jsLib: _jsLibController.text.isEmpty ? null : _jsLibController.text,
      enabledCookieJar: _enabledCookieJar,
      enabled: _enabled,
      singleUrl: _singleUrl,
      articleStyle: _articleStyle,
      ruleArticles: ruleArticles,
      // 对应原项目 RssSourceEditActivity.getRssSource() Line 306-331
      // ruleNextPage: type=2 (链接)
      ruleNextPage: viewModel.ruleComplete(
        _ruleNextPageController.text.isEmpty ? null : _ruleNextPageController.text,
        ruleArticles, 2,
      ),
      // ruleTitle: type=1 (文字)
      ruleTitle: viewModel.ruleComplete(
        _ruleTitleController.text.isEmpty ? null : _ruleTitleController.text,
        ruleArticles,
      ),
      // rulePubDate: type=1 (文字)
      rulePubDate: viewModel.ruleComplete(
        _rulePubDateController.text.isEmpty ? null : _rulePubDateController.text,
        ruleArticles,
      ),
      // ruleDescription: type=1 (文字)
      ruleDescription: viewModel.ruleComplete(
        _ruleDescriptionController.text.isEmpty ? null : _ruleDescriptionController.text,
        ruleArticles,
      ),
      // ruleImage: type=3 (图片)
      ruleImage: viewModel.ruleComplete(
        _ruleImageController.text.isEmpty ? null : _ruleImageController.text,
        ruleArticles, 3,
      ),
      // ruleLink: type=1 (文字，对应原项目 Line 321-322)
      ruleLink: viewModel.ruleComplete(
        _ruleLinkController.text.isEmpty ? null : _ruleLinkController.text,
        ruleArticles,
      ),
      // ruleContent: type=1 (文字，对应原项目 Line 330-331)
      ruleContent: viewModel.ruleComplete(
        _ruleContentController.text.isEmpty ? null : _ruleContentController.text,
        ruleArticles,
      ),
      contentWhitelist: _contentWhitelistController.text.isEmpty
          ? null
          : _contentWhitelistController.text,
      contentBlacklist: _contentBlacklistController.text.isEmpty
          ? null
          : _contentBlacklistController.text,
      shouldOverrideUrlLoading: _shouldOverrideUrlLoadingController.text.isEmpty
          ? null
          : _shouldOverrideUrlLoadingController.text,
      style: _styleController.text.isEmpty ? null : _styleController.text,
      enableJs: _enableJs,
      loadWithBaseUrl: _loadWithBaseUrl,
      injectJs:
          _injectJsController.text.isEmpty ? null : _injectJsController.text,
    );
  }

  /// 检查源是否被修改（对应原项目 RssSourceEditActivity.finish 中的 equal 判断）
  bool _isModified() {
    if (!_initialized) return false;
    final state = ref.read(rssSourceEditViewModelProvider);
    final originalSource = state.rssSource ?? RssSource();
    final currentSource = _getSourceFromUI();
    return !currentSource.equal(originalSource);
  }

  /// 显示退出未保存确认对话框（对应原项目 RssSourceEditActivity.kt:98-104）
  /// alert(R.string.exit, R.string.exit_no_save) { yesButton {}; noButton { super.finish() } }
  /// R.string.exit = "退出", R.string.exit_no_save = "尚未保存，是否继续编辑"
  /// R.string.yes = "是"（无动作，继续编辑）, R.string.no = "否"（退出）
  void _showExitConfirmDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('exit'.getString(context)),
        content: Text('exit_no_save'.getString(context)),
        actions: [
          // 否（退出页面）
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(this.context).pop(false);
            },
            child: Text('no'.getString(context)),
          ),
          // 是（继续编辑，仅关闭对话框）
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('yes'.getString(context)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rssSourceEditViewModelProvider);

    // 监听状态变化，更新 UI
    if (state.rssSource != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updateUI(state.rssSource);
      });
    }

    // 显示错误提示
    if (state.error != null && state.error!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(state.error!)));
      });
    }

    return PopScope(
      canPop: !_isModified(),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _showExitConfirmDialog();
      },
      child: Scaffold(
      appBar: AppBar(
        // 对齐原项目 activity_rss_source_edit.xml:15:
        //   app:title="@string/rss_source_edit" (values-zh: "编辑订阅源")
        // 原项目无论新建还是编辑均使用相同标题
        title: Text('rss_source_edit'.getString(context)),
        actions: [
          // 保存按钮（对应原项目 menu_save，showAsAction="always"，排在调试前面）
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: 'action_save'.getString(context),
            onPressed: () async {
              // 提前捕获 Navigator，避免跨 async 间隙使用 BuildContext
              final navigator = Navigator.of(context);
              final source = _getSourceFromUI();
              final success = await ref
                  .read(rssSourceEditViewModelProvider.notifier)
                  .save(source);

              if (!mounted) return;

              if (success) {
                navigator.pop(true);
              }
            },
          ),
          // 调试源按钮（对应原项目 menu_debug_source，showAsAction="always"）
          IconButton(
            icon: const Icon(Icons.bug_report),
            tooltip: 'debug_source'.getString(context),
            onPressed: () => _onMenuSelected('debug'),
          ),
          // 更多菜单
          PopupMenuButton<String>(
            onSelected: _onMenuSelected,
            itemBuilder: (context) {
              final state = ref.read(rssSourceEditViewModelProvider);
              final hasLoginUrl = state.rssSource?.loginUrl != null &&
                  state.rssSource!.loginUrl!.isNotEmpty;
              return [
                // 登录菜单 - 仅当源有 loginUrl 时显示（对应原项目 onMenuOpened Line 121）
                if (hasLoginUrl)
                  PopupMenuItem(
                    value: 'login',
                    child: Text('login'.getString(context)),
                  ), // menu_login
                // 清除Cookie（对应原项目 menu_clear_cookie）
                // R.string.cookie = "清除 Cookie"（含空格）
                PopupMenuItem(
                  value: 'clear_cookie',
                  child: Text('cookie'.getString(context)),
                ),
                // 自动补全（可勾选，对应原项目 menu_auto_complete checkable=true）
                PopupMenuItem(
                  value: 'auto_complete',
                  child: Row(
                    children: [
                      Expanded(child: Text('auto_complete'.getString(context))),
                      if (ref.read(rssSourceEditViewModelProvider).autoComplete)
                        const Icon(Icons.check, size: 18),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'copy',
                  // R.string.copy_source = "拷贝源"
                  child: Text('copy_source'.getString(context)),
                ), // menu_copy_source
                PopupMenuItem(
                  value: 'paste',
                  child: Text('paste_source'.getString(context)),
                ), // menu_paste_source
                // 设置源变量菜单（对应原项目 menu_set_source_variable）
                PopupMenuItem(
                  value: 'set_source_variable',
                  child: Text('set_source_variable'.getString(context)),
                ),
                PopupMenuItem(
                  value: 'qr_import',
                  child: Text('import_by_qr_code'.getString(context)),
                ), // menu_qr_code_camera
                PopupMenuItem(
                  value: 'share_qr',
                  child: Text('qr_share'.getString(context)),
                ), // menu_share_qr
                PopupMenuItem(
                  value: 'share_str',
                  // R.string.str_share = "字符串分享"
                  child: Text('str_share'.getString(context)),
                ), // menu_share_str
                PopupMenuItem(
                  value: 'help',
                  child: Text('help'.getString(context)),
                ), // menu_help
              ];
            },
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            // CheckBox区域 - 在Tab外部，对应原项目 HorizontalScrollView 中的 CheckBox
            // 原项目布局：TitleBar → CheckBox(HorizontalScrollView) → TabLayout → RecyclerView
            _buildCheckBoxRow(),
            // TabLayout - 独立于AppBar，对应原项目 TabLayout（有独立背景色和elevation）
            Material(
              color: Theme.of(context).colorScheme.surface,
              elevation: 3,
              child: TabBar(
                controller: _tabController,
                // 对齐原项目 RssSourceEditActivity.kt:177:
                //   binding.tabLayout.setSelectedTabIndicatorColor(accentColor)
                // labelColor 也应使用 accent（accent 强调）
                labelColor: Color(ThemeConfig.getAccentColor()),
                unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
                indicatorColor: Color(ThemeConfig.getAccentColor()),
                tabs: [
                  Tab(text: 'source_tab_base'.getString(context)),
                  Tab(text: 'source_tab_list'.getString(context)),
                  const Tab(text: 'WEB_VIEW'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // 基本 Tab
                  _buildBasicTab(),
                  // 列表 Tab
                  _buildListTab(),
                  // WebView Tab
                  _buildWebViewTab(),
                ],
              ),
            ),
            // 软键盘辅助工具（对应原项目 softKeyboardTool）
            KeyboardToolPop(focusNode: _currentFocusNode, callback: this),
          ],
        ),
      ),
    ),
    );
  }

  /// 构建带焦点追踪的 TextFormField（对应原项目 window.decorView.findFocus() 焦点追踪）
  /// 原项目使用 TextInputLayout（下划线边框风格），此处对齐使用下划线风格
  Widget _buildFormField({
    required String fieldKey,
    required TextEditingController controller,
    required InputDecoration decoration,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    // 将 InputDecoration 的边框统一设置为下划线风格，对齐原项目 TextInputLayout
    final underlineDecoration = decoration.copyWith(
      border: const UnderlineInputBorder(),
      enabledBorder: const UnderlineInputBorder(),
      focusedBorder: const UnderlineInputBorder(),
    );
    return Focus(
      onFocusChange: (hasFocus) {
        if (hasFocus) {
          _activeFieldKey = fieldKey;
        }
      },
      child: TextFormField(
        controller: controller,
        decoration: underlineDecoration,
        maxLines: maxLines,
        validator: validator,
      ),
    );
  }

  /// 构建 CheckBox 行 - 在Tab外部，对应原项目 HorizontalScrollView 中的 CheckBox
  /// 原项目有3个CheckBox：启用(checked=true)、单URL(checked=false)、CookieJar(checked=true)
  Widget _buildCheckBoxRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          CheckboxMenuButton(
            value: _enabled,
            onChanged: (value) {
              setState(() {
                _enabled = value ?? true;
              });
            },
            child: Text('is_enable'.getString(context)),
          ),
          const SizedBox(width: 8),
          CheckboxMenuButton(
            value: _singleUrl,
            onChanged: (value) {
              setState(() {
                _singleUrl = value ?? false;
              });
            },
            // R.string.single_url = "单 URL"（含空格）
            child: Text('single_url'.getString(context)),
          ),
          const SizedBox(width: 8),
          CheckboxMenuButton(
            value: _enabledCookieJar,
            onChanged: (value) {
              setState(() {
                _enabledCookieJar = value ?? true;
              });
            },
            // R.string.auto_save_cookie = "CookieJar"
            child: Text('auto_save_cookie'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 构建基本 Tab（对应原项目 RssSourceEditActivity 基本编辑区域）
  /// 字段顺序对齐原项目 sourceEntities
  Widget _buildBasicTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildFormField(
          fieldKey: 'sourceName',
          controller: _sourceNameController,
          decoration: InputDecoration(
            labelText: 'source_name'.getString(context),
            hintText: 'hint_input_source_name'.getString(context),
            prefixIcon: const Icon(Icons.title),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'error_source_name_empty'.getString(context);
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'sourceUrl',
          controller: _sourceUrlController,
          decoration: InputDecoration(
            labelText: 'source_url'.getString(context),
            hintText: 'hint_input_source_url'.getString(context),
            prefixIcon: const Icon(Icons.link),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'error_source_url_empty'.getString(context);
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'sourceIcon',
          controller: _sourceIconController,
          decoration: InputDecoration(
            labelText: 'source_icon'.getString(context),
            hintText: 'hint_input_source_icon'.getString(context),
            prefixIcon: const Icon(Icons.image),
          ),
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'sourceGroup',
          controller: _sourceGroupController,
          decoration: InputDecoration(
            labelText: 'source_group'.getString(context),
            hintText: 'hint_input_source_group'.getString(context),
            prefixIcon: const Icon(Icons.folder),
          ),
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'sourceComment',
          controller: _sourceCommentController,
          decoration: InputDecoration(
            labelText: 'comment'.getString(context),
            hintText: 'hint_input_source_comment'.getString(context),
            prefixIcon: const Icon(Icons.comment),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'sortUrl',
          controller: _sortUrlController,
          decoration: InputDecoration(
            labelText: 'sort_url'.getString(context),
            hintText: 'hint_input_sort_url'.getString(context),
            prefixIcon: const Icon(Icons.list),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'loginUrl',
          controller: _loginUrlController,
          decoration: InputDecoration(
            labelText: 'login_url'.getString(context),
            hintText: 'hint_input_login_url'.getString(context),
            prefixIcon: const Icon(Icons.login),
          ),
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'loginUi',
          controller: _loginUiController,
          decoration: InputDecoration(
            labelText: 'login_ui'.getString(context),
            hintText: 'hint_input_login_ui'.getString(context),
            prefixIcon: const Icon(Icons.login),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'loginCheckJs',
          controller: _loginCheckJsController,
          decoration: InputDecoration(
            labelText: 'login_check_js'.getString(context),
            hintText: 'hint_input_login_check_js'.getString(context),
            prefixIcon: const Icon(Icons.code),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'coverDecodeJs',
          controller: _coverDecodeJsController,
          decoration: InputDecoration(
            labelText: 'cover_decode_js'.getString(context),
            hintText: 'hint_input_cover_decode_js'.getString(context),
            prefixIcon: const Icon(Icons.lock_open),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        // header 在 variableComment 之前，对齐原项目字段顺序
        _buildFormField(
          fieldKey: 'header',
          controller: _headerController,
          decoration: InputDecoration(
            labelText: 'source_http_header'.getString(context),
            hintText: 'hint_input_header'.getString(context),
            prefixIcon: const Icon(Icons.code),
          ),
          maxLines: 5,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'variableComment',
          controller: _variableCommentController,
          decoration: InputDecoration(
            labelText: 'variable_comment'.getString(context),
            hintText: 'hint_input_variable_comment'.getString(context),
            prefixIcon: const Icon(Icons.note),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'concurrentRate',
          controller: _concurrentRateController,
          decoration: InputDecoration(
            labelText: 'concurrent_rate'.getString(context),
            hintText: 'hint_input_concurrent_rate'.getString(context),
            prefixIcon: const Icon(Icons.speed),
          ),
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'jsLib',
          controller: _jsLibController,
          decoration: InputDecoration(
            labelText: 'jsLib',
            hintText: 'hint_input_js_lib'.getString(context),
            prefixIcon: const Icon(Icons.library_books),
          ),
          maxLines: 5,
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  /// 构建列表 Tab（对应原项目 RssSourceEditActivity 列表规则编辑区域）
  Widget _buildListTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildFormField(
          fieldKey: 'ruleArticles',
          controller: _ruleArticlesController,
          decoration: InputDecoration(
            labelText: 'r_articles'.getString(context),
            hintText: 'hint_input_rule_articles'.getString(context),
            prefixIcon: const Icon(Icons.list_alt),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'ruleNextPage',
          controller: _ruleNextPageController,
          decoration: InputDecoration(
            labelText: 'r_next'.getString(context),
            hintText: 'hint_input_rule_next_page'.getString(context),
            prefixIcon: const Icon(Icons.navigate_next),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'ruleTitle',
          controller: _ruleTitleController,
          decoration: InputDecoration(
            labelText: 'r_title'.getString(context),
            hintText: 'hint_input_rule_title'.getString(context),
            prefixIcon: const Icon(Icons.title),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'rulePubDate',
          controller: _rulePubDateController,
          decoration: InputDecoration(
            labelText: 'r_date'.getString(context),
            hintText: 'hint_input_rule_pub_date'.getString(context),
            prefixIcon: const Icon(Icons.date_range),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'ruleDescription',
          controller: _ruleDescriptionController,
          decoration: InputDecoration(
            labelText: 'r_description'.getString(context),
            hintText: 'hint_input_rule_description'.getString(context),
            prefixIcon: const Icon(Icons.description),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'ruleImage',
          controller: _ruleImageController,
          decoration: InputDecoration(
            labelText: 'r_image'.getString(context),
            hintText: 'hint_input_rule_image'.getString(context),
            prefixIcon: const Icon(Icons.image),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'ruleLink',
          controller: _ruleLinkController,
          decoration: InputDecoration(
            labelText: 'r_link'.getString(context),
            hintText: 'hint_input_rule_link'.getString(context),
            prefixIcon: const Icon(Icons.link),
          ),
          maxLines: 3,
        ),
      ],
    );
  }

  /// 构建 WebView Tab（对应原项目 RssSourceEditActivity WebView 编辑区域）
  Widget _buildWebViewTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 对应原项目 item_source_edit_check_box.xml 的 CheckBox
        CheckboxListTile(
          controlAffinity: ListTileControlAffinity.leading,
          // R.string.enable_js = "启用 JavaScript"
          title: Text('enable_js'.getString(context)),
          value: _enableJs,
          onChanged: (value) {
            setState(() {
              _enableJs = value ?? true;
            });
          },
        ),
        CheckboxListTile(
          controlAffinity: ListTileControlAffinity.leading,
          // R.string.load_with_base_url = "加载 BaseUrl"
          title: Text('load_with_base_url'.getString(context)),
          value: _loadWithBaseUrl,
          onChanged: (value) {
            setState(() {
              _loadWithBaseUrl = value ?? true;
            });
          },
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'ruleContent',
          controller: _ruleContentController,
          decoration: InputDecoration(
            labelText: 'r_content'.getString(context),
            hintText: 'hint_input_rule_content'.getString(context),
            prefixIcon: const Icon(Icons.article),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'style',
          controller: _styleController,
          decoration: InputDecoration(
            labelText: 'r_style'.getString(context),
            hintText: 'hint_input_style'.getString(context),
            prefixIcon: const Icon(Icons.style),
          ),
          maxLines: 5,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'injectJs',
          controller: _injectJsController,
          decoration: InputDecoration(
            labelText: 'r_inject_js'.getString(context),
            hintText: 'hint_input_inject_js'.getString(context),
            prefixIcon: const Icon(Icons.code),
          ),
          maxLines: 5,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'contentWhitelist',
          controller: _contentWhitelistController,
          decoration: InputDecoration(
            labelText: 'c_whitelist'.getString(context),
            hintText: 'hint_input_content_whitelist'.getString(context),
            prefixIcon: const Icon(Icons.check_circle),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'contentBlacklist',
          controller: _contentBlacklistController,
          decoration: InputDecoration(
            labelText: 'c_blacklist'.getString(context),
            hintText: 'hint_input_content_blacklist'.getString(context),
            prefixIcon: const Icon(Icons.block),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'shouldOverrideUrlLoading',
          controller: _shouldOverrideUrlLoadingController,
          decoration: InputDecoration(
            labelText: 'label_should_override_url_loading'.getString(context),
            hintText: 'hint_input_should_override_url_loading'.getString(context),
            prefixIcon: const Icon(Icons.open_in_browser),
          ),
          maxLines: 3,
        ),
      ],
    );
  }

  /// 菜单选择处理（对应原项目 Line 126-162）
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'login':
        // 登录（对应原项目 Line 139-144: startActivity<SourceLoginActivity>）
        final source = _getSourceFromUI();
        final success = await ref
            .read(rssSourceEditViewModelProvider.notifier)
            .save(source);
        if (!mounted) return;
        if (success) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SourceLoginActivity(
                sourceType: 'rssSource',
                sourceKey: source.sourceUrl,
              ),
            ),
          );
        }
        break;

      case 'set_source_variable':
        // 设置源变量（对应原项目 Line 146 / setSourceVariable Line 343-359）
        final source = _getSourceFromUI();
        final success = await ref
            .read(rssSourceEditViewModelProvider.notifier)
            .save(source);
        if (!mounted || !success) return;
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
            callback: _RssSourceVariableCallback(ref),
          ),
        );
        break;

      case 'debug':
        // 先保存再跳转调试页面（对应原项目 Line 133-137: viewModel.save(getRssSource())）
        final source = _getSourceFromUI();
        if (source.sourceUrl.isEmpty) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.t('tip_input_source_url_first'))));
          return;
        }

        final success = await ref
            .read(rssSourceEditViewModelProvider.notifier)
            .save(source);
        if (!mounted || !success) return;

        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) =>
                RssSourceDebugActivity(sourceUrl: source.sourceUrl),
          ),
        );
        if (!mounted) return;
        break;

      case 'clear_cookie':
        // 清除 Cookie（对应原项目 Line 147）
        final source = _getSourceFromUI();
        await ref
            .read(rssSourceEditViewModelProvider.notifier)
            .clearCookie(source.sourceUrl);
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('tip_cookie_cleared'))));
        break;

      case 'auto_complete':
        // 切换自动补全（对应原项目 Line 148）
        ref.read(rssSourceEditViewModelProvider.notifier).toggleAutoComplete();
        final autoComplete = ref
            .read(rssSourceEditViewModelProvider)
            .autoComplete;
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.tFormat('tip_auto_complete_status',
              [autoComplete ? AppI18n.t('enable') : AppI18n.t('close')]))),
        );
        break;

      case 'copy':
        // 复制源到剪贴板（对应原项目 Line 149）
        final source = _getSourceFromUI();
        final jsonStr = jsonEncode(source.toJson());
        await Clipboard.setData(ClipboardData(text: jsonStr));
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('tip_copy_success'))));
        break;

      case 'paste':
        // 从剪贴板粘贴源（对应原项目 Line 151）
        await ref.read(rssSourceEditViewModelProvider.notifier).pasteSource();
        if (!mounted) return;
        final state = ref.read(rssSourceEditViewModelProvider);
        if (state.error != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.error!)));
        } else {
          _updateUI(state.rssSource);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.t('tip_paste_success'))));
        }
        break;

      case 'qr_import':
        // 二维码导入（对应原项目 Line 150）
        final result = await QrCodeResult.launch(context);
        if (!mounted) return;

        if (result != null && result.isNotEmpty) {
          await ref
              .read(rssSourceEditViewModelProvider.notifier)
              .importSource(result);
          if (!mounted) return;
          final state = ref.read(rssSourceEditViewModelProvider);
          if (state.error != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.error!)));
          } else {
            _updateUI(state.rssSource);
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(AppI18n.t('import_success'))));
          }
        }
        break;

      case 'share_str':
        // 文本分享（对应原项目 Line 152）
        final source = _getSourceFromUI();
        final jsonStr = jsonEncode(source.toJson());
        await SharePlus.instance.share(
          ShareParams(text: jsonStr, subject: AppI18n.tFormat('tip_share_rss_source_subject', [source.sourceName])),
        );
        break;

      case 'share_qr':
        // 二维码分享（对应原项目 Line 153-157）
        final source = _getSourceFromUI();
        final jsonStr = jsonEncode(source.toJson());

        if (!mounted) return;

        // 创建 GlobalKey 用于捕获 Widget
        final qrKey = GlobalKey();

        // 显示二维码对话框
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            // R.string.share_rss_source = "分享 RSS 源"
            title: Text('share_rss_source'.getString(context)),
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
                onPressed: () => Navigator.of(context).pop(),
                child: Text('close'.getString(context)),
              ),
              TextButton(
                onPressed: () async {
                  // 分享二维码图片
                  // 提前捕获 Navigator 和 messenger
                  final navigator = Navigator.of(context);
                  final messenger = ScaffoldMessenger.of(context);

                  try {
                    // 将 Widget 转换为图片
                    final boundary =
                        qrKey.currentContext?.findRenderObject()
                            as RenderRepaintBoundary?;
                    if (boundary == null) {
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(content: Text(AppI18n.t('cannot_generate_qr'))),
                      );
                      return;
                    }

                    final image = await boundary.toImage(pixelRatio: 3.0);
                    final byteData = await image.toByteData(
                      format: ImageByteFormat.png,
                    );
                    final pngBytes = byteData?.buffer.asUint8List();

                    if (pngBytes == null || pngBytes.isEmpty) {
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(content: Text(AppI18n.t('tip_qr_image_failed'))),
                      );
                      return;
                    }

                    // 保存到临时文件
                    final tempDir = await getTemporaryDirectory();
                    final file = File('${tempDir.path}/qr_code.png');
                    await file.writeAsBytes(pngBytes);

                    // 分享图片
                    await SharePlus.instance.share(
                      ShareParams(
                        files: [XFile(file.path)],
                        subject: source.sourceName,
                      ),
                    );

                    if (!mounted) return;
                    navigator.pop();
                  } catch (e) {
                    if (!mounted) return;
                    messenger.showSnackBar(SnackBar(content: Text(AppI18n.tFormat('share_failed_with_arg', [e]))));
                  }
                },
                child: Text('share'.getString(context)),
              ),
            ],
          ),
        );
        break;

      case 'help':
        // 显示帮助（对应原项目 Line 159）
        try {
          final mdText = await rootBundle.loadString(
            'assets/web/help/md/ruleHelp.md',
          );
          if (!mounted) return;
          showDialog(
            context: context,
            builder: (context) => TextDialog(
              title: AppI18n.t('help'),
              content: mdText,
              mode: TextDialogMode.md,
            ),
          );
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('load_help_file_failed', [e]))));
        }
        break;
    }
  }

  // ==================== KeyboardToolCallback 实现 ====================

  /// 帮助动作列表（对应原项目 RssSourceEditActivity.helpActions）
  /// 对齐原项目 Line 365-373: 固定 5 项，不根据焦点动态添加
  @override
  List<KeyboardHelpAction> helpActions() {
    return <KeyboardHelpAction>[
      KeyboardHelpAction(label: AppI18n.t('help_action_insert_url_param'), value: 'urlOption'),
      KeyboardHelpAction(label: AppI18n.t('help_action_source_tutorial'), value: 'ruleHelp'),
      KeyboardHelpAction(label: AppI18n.t('help_action_js_tutorial'), value: 'jsHelp'),
      KeyboardHelpAction(label: AppI18n.t('help_action_regex_tutorial'), value: 'regexHelp'),
      KeyboardHelpAction(label: AppI18n.t('select_file'), value: 'selectFile'),
    ];
  }

  /// 帮助动作选择回调（对应原项目 RssSourceEditActivity.onHelpActionSelect）
  /// 对齐原项目 Line 375-388: 无 addGroup 分支
  @override
  void onHelpActionSelect(String action) {
    switch (action) {
      case 'urlOption':
        showDialog(
          context: context,
          builder: (_) => UrlOptionDialog(callback: _RssUrlOptionCallback(this)),
        );
      case 'ruleHelp':
        _showHelp('ruleHelp');
      case 'jsHelp':
        _showHelp('jsHelp');
      case 'regexHelp':
        _showHelp('regexHelp');
      case 'selectFile':
        _selectFile();
    }
  }

  /// 在当前焦点输入框光标位置插入文本（对应原项目 RssSourceEditActivity.sendText）
  @override
  void sendText(String text) {
    if (text.isEmpty) return;
    final activeKey = _activeFieldKey;
    if (activeKey == null) return;

    // 根据 activeKey 找到对应的 TextEditingController 并插入文本
    final controller = _getControllerByKey(activeKey);
    if (controller != null) {
      final selection = controller.selection;
      final currentText = controller.text;
      if (selection.isValid) {
        final newText = currentText.replaceRange(
          selection.start, selection.end, text,
        );
        controller.text = newText;
        controller.selection = TextSelection.collapsed(
          offset: selection.start + text.length,
        );
      } else {
        controller.text = currentText + text;
        controller.selection = TextSelection.collapsed(
          offset: controller.text.length,
        );
      }
    }
  }

  /// 根据字段 key 获取对应的 TextEditingController
  TextEditingController? _getControllerByKey(String key) {
    switch (key) {
      case 'sourceName': return _sourceNameController;
      case 'sourceUrl': return _sourceUrlController;
      case 'sourceIcon': return _sourceIconController;
      case 'sourceGroup': return _sourceGroupController;
      case 'sourceComment': return _sourceCommentController;
      case 'sortUrl': return _sortUrlController;
      case 'loginUrl': return _loginUrlController;
      case 'header': return _headerController;
      case 'loginUi': return _loginUiController;
      case 'loginCheckJs': return _loginCheckJsController;
      case 'coverDecodeJs': return _coverDecodeJsController;
      case 'variableComment': return _variableCommentController;
      case 'concurrentRate': return _concurrentRateController;
      case 'jsLib': return _jsLibController;
      case 'ruleArticles': return _ruleArticlesController;
      case 'ruleNextPage': return _ruleNextPageController;
      case 'ruleTitle': return _ruleTitleController;
      case 'rulePubDate': return _rulePubDateController;
      case 'ruleDescription': return _ruleDescriptionController;
      case 'ruleImage': return _ruleImageController;
      case 'ruleLink': return _ruleLinkController;
      case 'ruleContent': return _ruleContentController;
      case 'style': return _styleController;
      case 'injectJs': return _injectJsController;
      case 'contentWhitelist': return _contentWhitelistController;
      case 'contentBlacklist': return _contentBlacklistController;
      case 'shouldOverrideUrlLoading': return _shouldOverrideUrlLoadingController;
      default: return null;
    }
  }

  /// 显示帮助文件（对应原项目 showHelp）
  void _showHelp([String helpName = 'ruleHelp']) {
    try {
      rootBundle
          .loadString('assets/web/help/md/$helpName.md')
          .then((mdText) {
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (context) => TextDialog(
            title: AppI18n.t('help'),
            content: mdText,
            mode: TextDialogMode.md,
          ),
        );
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('load_help_file_failed', [e]))));
    }
  }

  /// 选择文件（对应原项目 selectFile）
  Future<void> _selectFile() async {
    try {
      final result = await getDirectoryPath();
      if (result != null && result.isNotEmpty) {
        sendText(result);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('tip_select_file_failed_with_arg', [e]))));
    }
  }
}

/// 订阅源变量设置回调（对应原项目 VariableDialog.Callback）
class _RssSourceVariableCallback implements VariableDialogCallback {
  final WidgetRef _ref;

  _RssSourceVariableCallback(this._ref);

  @override
  void setVariable(String key, String? variable) {
    final state = _ref.read(rssSourceEditViewModelProvider);
    state.rssSource?.setVariable(variable);
  }
}

/// URL 参数回调（对应原项目 UrlOptionDialog.Callback）
class _RssUrlOptionCallback implements UrlOptionCallback {
  final _RssSourceEditActivityState _state;
  _RssUrlOptionCallback(this._state);

  @override
  void onSuccess(String jsonOptions) {
    _state.sendText(jsonOptions);
  }
}
