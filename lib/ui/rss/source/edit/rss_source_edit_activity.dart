/// 订阅源编辑主页面 - 对应原项目的 RssSourceEditActivity.kt
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/ui/qrcode/qrcode_result.dart';
import 'package:legado_flutter/ui/login/source_login_dialog.dart';
import 'package:legado_flutter/ui/rss/source/debug/rss_source_debug_activity.dart';
import 'package:legado_flutter/ui/widget/dialog/text_dialog.dart';
import 'package:legado_flutter/ui/widget/dialog/url_option_dialog.dart';
import 'package:legado_flutter/ui/widget/dialog/variable_dialog.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:share_plus/share_plus.dart';
import 'package:legado_flutter/ui/widget/keyboard/keyboard_tool_pop.dart';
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

  /// 显示退出未保存确认对话框（对应原项目 RssSourceEditActivity.finish）
  void _showExitConfirmDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('退出'),
        content: const Text('退出将不会保存，是否确认退出？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              // 强制退出，忽略修改
              Navigator.of(this.context).pop(false);
            },
            child: const Text('确认退出'),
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
        title: Text(widget.sourceUrl == null ? '新建订阅源' : '编辑订阅源'),
        actions: [
          // 保存按钮（对应原项目 menu_save，showAsAction="always"，排在调试前面）
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: '保存',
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
            tooltip: '调试源',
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
                  const PopupMenuItem(
                    value: 'login',
                    child: Text('登录'),
                  ), // menu_login
                // 搜索菜单（对应原项目 menu_search）
                const PopupMenuItem(
                  value: 'search',
                  child: Text('搜索'),
                ),
                // 清除Cookie（对应原项目 menu_clear_cookie）
                const PopupMenuItem(
                  value: 'clear_cookie',
                  child: Text('清除Cookie'),
                ),
                // 自动补全（可勾选，对应原项目 menu_auto_complete checkable=true）
                PopupMenuItem(
                  value: 'auto_complete',
                  child: Row(
                    children: [
                      const Expanded(child: Text('自动补全')),
                      if (ref.read(rssSourceEditViewModelProvider).autoComplete)
                        const Icon(Icons.check, size: 18),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'copy',
                  child: Text('复制源'),
                ), // menu_copy_source
                const PopupMenuItem(
                  value: 'paste',
                  child: Text('粘贴源'),
                ), // menu_paste_source
                // 设置源变量菜单（对应原项目 menu_set_source_variable）
                const PopupMenuItem(
                  value: 'set_source_variable',
                  child: Text('设置源变量'),
                ),
                const PopupMenuItem(
                  value: 'qr_import',
                  child: Text('二维码导入'),
                ), // menu_qr_code_camera
                const PopupMenuItem(
                  value: 'share_qr',
                  child: Text('二维码分享'),
                ), // menu_share_qr
                const PopupMenuItem(
                  value: 'share_str',
                  child: Text('文本分享'),
                ), // menu_share_str
                const PopupMenuItem(
                  value: 'help',
                  child: Text('帮助'),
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
                labelColor: Theme.of(context).colorScheme.primary,
                unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
                indicatorColor: Theme.of(context).colorScheme.primary,
                tabs: const [
                  Tab(text: '基本'),
                  Tab(text: '列表'),
                  Tab(text: 'WEB_VIEW'),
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
            child: const Text('启用'),
          ),
          const SizedBox(width: 8),
          CheckboxMenuButton(
            value: _singleUrl,
            onChanged: (value) {
              setState(() {
                _singleUrl = value ?? false;
              });
            },
            child: const Text('单URL'),
          ),
          const SizedBox(width: 8),
          CheckboxMenuButton(
            value: _enabledCookieJar,
            onChanged: (value) {
              setState(() {
                _enabledCookieJar = value ?? true;
              });
            },
            child: const Text('自动保存Cookie'),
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
          decoration: const InputDecoration(
            labelText: '源名称',
            hintText: '输入订阅源名称',
            prefixIcon: Icon(Icons.title),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return '源名称不能为空';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'sourceUrl',
          controller: _sourceUrlController,
          decoration: const InputDecoration(
            labelText: '源URL',
            hintText: '输入订阅源URL',
            prefixIcon: Icon(Icons.link),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return '源URL不能为空';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'sourceIcon',
          controller: _sourceIconController,
          decoration: const InputDecoration(
            labelText: '源图标',
            hintText: '输入图标URL（可选）',
            prefixIcon: Icon(Icons.image),
          ),
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'sourceGroup',
          controller: _sourceGroupController,
          decoration: const InputDecoration(
            labelText: '源分组',
            hintText: '输入分组名称（可选）',
            prefixIcon: Icon(Icons.folder),
          ),
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'sourceComment',
          controller: _sourceCommentController,
          decoration: const InputDecoration(
            labelText: '注释',
            hintText: '输入注释（可选）',
            prefixIcon: Icon(Icons.comment),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'sortUrl',
          controller: _sortUrlController,
          decoration: const InputDecoration(
            labelText: '分类URL',
            hintText: '输入分类URL（可选）',
            prefixIcon: Icon(Icons.list),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'loginUrl',
          controller: _loginUrlController,
          decoration: const InputDecoration(
            labelText: '登录URL',
            hintText: '输入登录URL（可选）',
            prefixIcon: Icon(Icons.login),
          ),
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'loginUi',
          controller: _loginUiController,
          decoration: const InputDecoration(
            labelText: '登录界面',
            hintText: '输入登录UI配置（可选）',
            prefixIcon: Icon(Icons.login),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'loginCheckJs',
          controller: _loginCheckJsController,
          decoration: const InputDecoration(
            labelText: '登录检测JS',
            hintText: '输入登录检测JS（可选）',
            prefixIcon: Icon(Icons.code),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'coverDecodeJs',
          controller: _coverDecodeJsController,
          decoration: const InputDecoration(
            labelText: '封面解密JS',
            hintText: '输入封面解密JS（可选）',
            prefixIcon: Icon(Icons.lock_open),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        // header 在 variableComment 之前，对齐原项目字段顺序
        _buildFormField(
          fieldKey: 'header',
          controller: _headerController,
          decoration: const InputDecoration(
            labelText: '请求头',
            hintText: '输入JSON格式的请求头（可选）',
            prefixIcon: Icon(Icons.code),
          ),
          maxLines: 5,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'variableComment',
          controller: _variableCommentController,
          decoration: const InputDecoration(
            labelText: '变量说明',
            hintText: '输入自定义变量说明（可选）',
            prefixIcon: Icon(Icons.note),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'concurrentRate',
          controller: _concurrentRateController,
          decoration: const InputDecoration(
            labelText: '并发率',
            hintText: '输入并发率（可选）',
            prefixIcon: Icon(Icons.speed),
          ),
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'jsLib',
          controller: _jsLibController,
          decoration: const InputDecoration(
            labelText: 'JS库',
            hintText: '输入JS库（可选）',
            prefixIcon: Icon(Icons.library_books),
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
          decoration: const InputDecoration(
            labelText: '列表规则',
            hintText: '输入列表规则（可选）',
            prefixIcon: Icon(Icons.list_alt),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'ruleNextPage',
          controller: _ruleNextPageController,
          decoration: const InputDecoration(
            labelText: '下一页规则',
            hintText: '输入下一页规则（可选）',
            prefixIcon: Icon(Icons.navigate_next),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'ruleTitle',
          controller: _ruleTitleController,
          decoration: const InputDecoration(
            labelText: '标题规则',
            hintText: '输入标题规则（可选）',
            prefixIcon: Icon(Icons.title),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'rulePubDate',
          controller: _rulePubDateController,
          decoration: const InputDecoration(
            labelText: '发布日期规则',
            hintText: '输入发布日期规则（可选）',
            prefixIcon: Icon(Icons.date_range),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'ruleDescription',
          controller: _ruleDescriptionController,
          decoration: const InputDecoration(
            labelText: '描述规则',
            hintText: '输入描述规则（可选）',
            prefixIcon: Icon(Icons.description),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'ruleImage',
          controller: _ruleImageController,
          decoration: const InputDecoration(
            labelText: '图片规则',
            hintText: '输入图片规则（可选）',
            prefixIcon: Icon(Icons.image),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'ruleLink',
          controller: _ruleLinkController,
          decoration: const InputDecoration(
            labelText: '链接规则',
            hintText: '输入链接规则（可选）',
            prefixIcon: Icon(Icons.link),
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
          title: const Text('启用JS'),
          value: _enableJs,
          onChanged: (value) {
            setState(() {
              _enableJs = value ?? true;
            });
          },
        ),
        CheckboxListTile(
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('使用BaseUrl加载'),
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
          decoration: const InputDecoration(
            labelText: '正文规则',
            hintText: '输入正文规则（可选）',
            prefixIcon: Icon(Icons.article),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'style',
          controller: _styleController,
          decoration: const InputDecoration(
            labelText: '样式',
            hintText: '输入CSS样式（可选）',
            prefixIcon: Icon(Icons.style),
          ),
          maxLines: 5,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'injectJs',
          controller: _injectJsController,
          decoration: const InputDecoration(
            labelText: '注入JS',
            hintText: '输入注入JS代码（可选）',
            prefixIcon: Icon(Icons.code),
          ),
          maxLines: 5,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'contentWhitelist',
          controller: _contentWhitelistController,
          decoration: const InputDecoration(
            labelText: '正文URL白名单',
            hintText: '输入正文URL白名单（可选）',
            prefixIcon: Icon(Icons.check_circle),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'contentBlacklist',
          controller: _contentBlacklistController,
          decoration: const InputDecoration(
            labelText: '正文URL黑名单',
            hintText: '输入正文URL黑名单（可选）',
            prefixIcon: Icon(Icons.block),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildFormField(
          fieldKey: 'shouldOverrideUrlLoading',
          controller: _shouldOverrideUrlLoadingController,
          decoration: const InputDecoration(
            labelText: '跳转URL拦截',
            hintText: '输入URL拦截规则（可选）',
            prefixIcon: Icon(Icons.open_in_browser),
          ),
          maxLines: 3,
        ),
      ],
    );
  }

  /// 显示搜索对话框（对应原项目 menu_search）
  void _showSearchDialog() {
    final searchController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('搜索'),
        content: TextField(
          controller: searchController,
          decoration: const InputDecoration(
            hintText: '输入搜索关键词',
            prefixIcon: Icon(Icons.search),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              final keyword = searchController.text.trim();
              Navigator.of(dialogContext).pop();
              if (keyword.isNotEmpty) {
                _searchAndFocusField(keyword);
              }
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 搜索并聚焦到匹配的字段（对应原项目搜索功能）
  void _searchAndFocusField(String keyword) {
    final lowerKeyword = keyword.toLowerCase();
    final fieldMap = <String, TextEditingController>{
      'sourceName': _sourceNameController,
      'sourceUrl': _sourceUrlController,
      'sourceIcon': _sourceIconController,
      'sourceGroup': _sourceGroupController,
      'sourceComment': _sourceCommentController,
      'sortUrl': _sortUrlController,
      'loginUrl': _loginUrlController,
      'header': _headerController,
      'loginUi': _loginUiController,
      'loginCheckJs': _loginCheckJsController,
      'coverDecodeJs': _coverDecodeJsController,
      'variableComment': _variableCommentController,
      'concurrentRate': _concurrentRateController,
      'jsLib': _jsLibController,
      'ruleArticles': _ruleArticlesController,
      'ruleNextPage': _ruleNextPageController,
      'ruleTitle': _ruleTitleController,
      'rulePubDate': _rulePubDateController,
      'ruleDescription': _ruleDescriptionController,
      'ruleImage': _ruleImageController,
      'ruleLink': _ruleLinkController,
      'ruleContent': _ruleContentController,
      'style': _styleController,
      'injectJs': _injectJsController,
      'contentWhitelist': _contentWhitelistController,
      'contentBlacklist': _contentBlacklistController,
      'shouldOverrideUrlLoading': _shouldOverrideUrlLoadingController,
    };

    for (final entry in fieldMap.entries) {
      if (entry.value.text.toLowerCase().contains(lowerKeyword)) {
        _activeFieldKey = entry.key;
        _currentFocusNode.requestFocus();
        // 选中匹配的文本
        final index = entry.value.text.toLowerCase().indexOf(lowerKeyword);
        if (index >= 0) {
          entry.value.selection = TextSelection(
            baseOffset: index,
            extentOffset: index + keyword.length,
          );
        }
        return;
      }
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('未找到匹配内容')),
      );
    }
  }

  /// 菜单选择处理（对应原项目 Line 126-162）
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'search':
        // 搜索（对应原项目 menu_search，打开搜索对话框）
        _showSearchDialog();
        break;

      case 'login':
        // 登录（对应原项目 Line 139-144）
        // 使用 SourceLoginDialog 替代 SourceLoginActivity，对齐原项目弹窗登录方式
        final source = _getSourceFromUI();
        final success = await ref
            .read(rssSourceEditViewModelProvider.notifier)
            .save(source);
        if (!mounted) return;
        if (success) {
          showDialog(
            context: context,
            builder: (_) => SourceLoginDialog(
              sourceType: 'rssSource',
              sourceKey: source.sourceUrl,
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
          ).showSnackBar(const SnackBar(content: Text('请先输入源URL')));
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
        ).showSnackBar(const SnackBar(content: Text('Cookie 已清除')));
        break;

      case 'auto_complete':
        // 切换自动补全（对应原项目 Line 148）
        ref.read(rssSourceEditViewModelProvider.notifier).toggleAutoComplete();
        final autoComplete = ref
            .read(rssSourceEditViewModelProvider)
            .autoComplete;
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('自动补全: ${autoComplete ? "开启" : "关闭"}')),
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
        ).showSnackBar(const SnackBar(content: Text('复制成功')));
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
          ).showSnackBar(const SnackBar(content: Text('粘贴成功')));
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
            ).showSnackBar(const SnackBar(content: Text('导入成功')));
          }
        }
        break;

      case 'share_str':
        // 文本分享（对应原项目 Line 152）
        final source = _getSourceFromUI();
        final jsonStr = jsonEncode(source.toJson());
        await SharePlus.instance.share(
          ShareParams(text: jsonStr, subject: '分享订阅源: ${source.sourceName}'),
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
            title: const Text('订阅源二维码'),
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
                child: const Text('关闭'),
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
                        const SnackBar(content: Text('无法生成二维码图片')),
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
                        const SnackBar(content: Text('二维码图片生成失败')),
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
                    messenger.showSnackBar(SnackBar(content: Text('分享失败: $e')));
                  }
                },
                child: const Text('分享'),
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
              title: '帮助',
              content: mdText,
              mode: TextDialogMode.md,
            ),
          );
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('加载帮助文件失败: $e')));
        }
        break;
    }
  }

  // ==================== KeyboardToolCallback 实现 ====================

  /// 帮助动作列表（对应原项目 RssSourceEditActivity.helpActions）
  @override
  List<KeyboardHelpAction> helpActions() {
    final actions = <KeyboardHelpAction>[
      const KeyboardHelpAction(label: '插入URL参数', value: 'urlOption'),
      const KeyboardHelpAction(label: '订阅源教程', value: 'ruleHelp'),
      const KeyboardHelpAction(label: 'js教程', value: 'jsHelp'),
      const KeyboardHelpAction(label: '正则教程', value: 'regexHelp'),
    ];
    // 根据当前焦点输入框动态添加帮助选项（对应原项目 helpActions）
    if (_activeFieldKey == 'sourceGroup') {
      actions.add(const KeyboardHelpAction(label: '插入分组', value: 'addGroup'));
    } else {
      actions.add(const KeyboardHelpAction(label: '选择文件', value: 'selectFile'));
    }
    return actions;
  }

  /// 帮助动作选择回调（对应原项目 RssSourceEditActivity.onHelpActionSelect）
  @override
  void onHelpActionSelect(String action) {
    switch (action) {
      case 'addGroup':
        _alertGroups();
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
            title: '帮助',
            content: mdText,
            mode: TextDialogMode.md,
          ),
        );
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('加载帮助文件失败: $e')));
    }
  }

  /// 插入分组（对应原项目 alertGroups）
  Future<void> _alertGroups() async {
    try {
      final groups = await appDb.rssSourceDao.allGroups();
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('选择分组'),
          children: groups.map((group) {
            return SimpleDialogOption(
              onPressed: () {
                Navigator.pop(context);
                sendText(group);
              },
              child: Text(group),
            );
          }).toList(),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('获取分组失败: $e')));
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
      ).showSnackBar(SnackBar(content: Text('选择文件失败: $e')));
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
