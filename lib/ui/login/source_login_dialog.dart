/// 书源登录对话框 - 对应原 Android 项目的 SourceLoginDialog.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/constants/app_log.dart'; // AppLog
// AppStrings
import 'package:legava/data/entities/rule/row_ui.dart';
import 'package:legava/utils/string_extensions.dart'; // isAbsUrl
import 'package:legava/data/entities/rule/flex_child_style.dart';
import 'package:legava/ui/about/app_log_dialog.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart'; // JsEngineManager
import 'source_login_view_model.dart';

/// 书源登录对话框 - 对应原 Android 项目的 SourceLoginDialog.kt
class SourceLoginDialog extends ConsumerStatefulWidget {
  /// 书源 key（对应原项目 intent.getStringExtra("key")）
  final String? sourceKey;

  /// 书源类型（对应原项目 intent.getStringExtra("type")）
  /// 可选值: "bookSource", "rssSource", "httpTTS"
  final String? sourceType;

  const SourceLoginDialog({super.key, this.sourceKey, this.sourceType});

  @override
  ConsumerState<SourceLoginDialog> createState() => _SourceLoginDialogState();
}

class _SourceLoginDialogState extends ConsumerState<SourceLoginDialog> {
  final Map<String, TextEditingController> _controllers = {};

  /// RowUiType.toggle 的当前值，键为 rowUi.name
  final Map<String, bool> _toggleValues = {};

  /// RowUiType.select 的当前选项，键为 rowUi.name
  final Map<String, String> _selectValues = {};

  @override
  void initState() {
    super.initState();
    // 如果传入了 sourceKey 和 sourceType，初始化 ViewModel
    // 对应原项目 SourceLoginActivity 中 initData(intent)
    if (widget.sourceKey != null && widget.sourceType != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(ref
            .read(sourceLoginViewModelProvider(widget.sourceKey ?? '', widget.sourceType ?? '').notifier)
            .initData());
      });
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sourceLoginViewModelProvider(widget.sourceKey ?? '', widget.sourceType ?? ''));
    final source = state.source;

    if (source == null) {
      return const SizedBox.shrink();
    }

    // 解析 loginUi 配置（对应原项目 Line 58: source.loginUi()）
    // 注意: 因 Dart 不允许 getter 和方法同名，方法名保留为 parseLoginUi
    // 详见 base_source.dart 中的平台限制说明
    final loginUi = source.parseLoginUi();
    final loginInfo = source.getLoginInfoMap();

    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            '${'login_source'.getString(context)} ${source.getTag()}',
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.check),
              onPressed: () => _onLogin(loginUi),
              tooltip: 'confirm'.getString(context),
            ),
            PopupMenuButton<String>(
              onSelected: _onMenuSelected,
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'show_header',
                  child: Text('login_header'.getString(context)),
                ),
                PopupMenuItem(
                  value: 'del_header',
                  child: Text('del_login_header'.getString(context)),
                ),
                PopupMenuItem(
                  value: 'log',
                  child: Text('log'.getString(context)),
                ),
              ],
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _buildLoginFormItems(loginUi, loginInfo),
          ),
        ),
      ),
    );
  }

  /// 构建登录表单项（对应原项目 Line 60-101）
  List<Widget> _buildLoginFormItems(
    List<RowUi>? loginUi,
    Map<String, String>? loginInfo,
  ) {
    if (loginUi == null || loginUi.isEmpty) {
      return [Text('no_login_config'.getString(context))];
    }

    // 清理不再使用的控制器（loginUi 变化时旧字段控制器需 dispose）
    final activeNames = <String>{};
    for (final rowUi in loginUi) {
      if (rowUi.type == RowUiType.text || rowUi.type == RowUiType.password) {
        activeNames.add(rowUi.name);
      }
    }
    final staleKeys = _controllers.keys
        .where((key) => !activeNames.contains(key))
        .toList();
    for (final key in staleKeys) {
      _controllers.remove(key)?.dispose();
    }

    final widgets = <Widget>[];

    try {
      for (var index = 0; index < loginUi.length; index++) {
        final rowUi = loginUi[index];

        switch (rowUi.type) {
          case RowUiType.text:
            // 文本输入框（对应原项目 Line 62-71，ItemSourceEditBinding / TextInputLayout 下划线风格）
            // 复用已存在的控制器，避免 build() 重建时丢失用户输入与内存泄漏
            // 初值优先级：loginInfo > value > default（对应原项目 Line 181）
            final controller = _controllers.putIfAbsent(
              rowUi.name,
              () => TextEditingController(text: rowUi.resolveValue(loginInfo)),
            );

            widgets.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    labelText: rowUi.hint ?? rowUi.name,
                    border: const UnderlineInputBorder(),
                  ),
                ),
              ),
            );
            break;

          case RowUiType.password:
            // 密码输入框（对应原项目 Line 73-84，ItemSourceEditBinding / TextInputLayout 下划线风格）
            // 复用已存在的控制器，避免 build() 重建时丢失用户输入与内存泄漏
            final controller = _controllers.putIfAbsent(
              rowUi.name,
              () => TextEditingController(text: rowUi.resolveValue(loginInfo)),
            );

            widgets.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: TextField(
                  controller: controller,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: rowUi.hint ?? rowUi.name,
                    border: const UnderlineInputBorder(),
                  ),
                ),
              ),
            );
            break;

          case RowUiType.label:
            // 静态文本（对应原项目 Line 141-160）
            widgets.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Text(rowUi.hint ?? rowUi.displayName),
              ),
            );
            break;

          case RowUiType.toggle:
            // 开关（对应原项目 Line 162-190）
            final selected = _toggleValues.putIfAbsent(
              rowUi.name,
              () => rowUi.defaultValue == 'true',
            );
            widgets.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: SwitchListTile(
                  title: Text(rowUi.hint ?? rowUi.displayName),
                  value: selected,
                  onChanged: (v) => setState(() => _toggleValues[rowUi.name] = v),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            );
            break;

          case RowUiType.select:
            // 下拉选择，候选来自 chars（其次 options），对应原项目 Line 192-215
            final opts = rowUi.selectOptions;
            if (opts.isEmpty) break;
            final current = _selectValues.putIfAbsent(
              rowUi.name,
              () => rowUi.resolveValue(loginInfo),
            );
            final value = opts.contains(current) ? current : opts.first;
            widgets.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: DropdownButtonFormField<String>(
                  initialValue: value,
                  decoration: InputDecoration(
                    labelText: rowUi.hint ?? rowUi.name,
                    border: const UnderlineInputBorder(),
                  ),
                  items: opts
                      .map((o) => DropdownMenuItem<String>(value: o, child: Text(o)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _selectValues[rowUi.name] = v);
                    }
                  },
                ),
              ),
            );
            break;

          case RowUiType.button:
            // 按钮（对应原项目 Line 86-99，ItemFilletTextBinding 圆角按钮风格）
            final buttonWidget = ElevatedButton(
              onPressed: () => _handleButtonClick(rowUi, loginUi),
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              child: Text(rowUi.name),
            );

            // 应用 RowUi 的 style 配置（对应原项目 rowUi.style().apply(it.root)）
            widgets.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: _applyFlexChildStyle(buttonWidget, rowUi.style),
              ),
            );
            break;
        }
      }
    } catch (e) {
      AppLog().put('登录UI JSON 数据错误\n$e', error: e, toast: true);
      widgets.add(Text(AppI18n.tFormat('login_ui_json_error_format', [e])));
    }

    return widgets;
  }

  /// 应用 FlexChildStyle 样式到子组件（对应原项目 FlexChildStyle.apply(view)）
  ///
  /// 将 Android FlexboxLayout 的子项布局参数映射到 Flutter 的 Flexible/Expanded 组件：
  /// - layout_flexGrow -> flex 参数
  /// - layout_flexShrink -> FlexFit.loose（可收缩）/ FlexFit.tight（不可收缩）
  /// - layout_alignSelf -> 通过 Align 实现交叉轴对齐
  /// - layout_flexBasisPercent -> 通过 SizedBox 设置基础百分比宽度
  Widget _applyFlexChildStyle(Widget child, FlexChildStyle? style) {
    // 如果没有样式，使用默认样式（对应原项目 rowUi.style() 返回 defaultStyle）
    final flexStyle = style ?? FlexChildStyle.defaultStyle;

    // flexGrow > 0 时使用 Expanded（对应原项目 lp.flexGrow）
    final flexGrow = flexStyle.layoutFlexGrow;
    // flexShrink == 0 时使用 FlexFit.tight（不可收缩），否则 FlexFit.loose（可收缩）
    final fit = flexStyle.layoutFlexShrink == 0
        ? FlexFit.tight
        : FlexFit.loose;

    Widget result = child;

    // 应用 flexBasisPercent（对应原项目 lp.flexBasisPercent）
    // 当 flexBasisPercent >= 0 时，设置基础宽度为父容器宽度的百分比
    if (flexStyle.layoutFlexBasisPercent >= 0) {
      result = FractionallySizedBox(
        widthFactor: flexStyle.layoutFlexBasisPercent,
        child: result,
      );
    }

    // 应用 alignSelf（对应原项目 lp.alignSelf）
    // 通过 Align 实现交叉轴对齐
    final alignSelf = flexStyle.layoutAlignSelf;
    if (alignSelf != 'auto' && alignSelf != 'stretch') {
      Alignment alignment;
      switch (alignSelf) {
        case 'flex_start':
          alignment = Alignment.centerLeft;
          break;
        case 'flex_end':
          alignment = Alignment.centerRight;
          break;
        case 'center':
          alignment = Alignment.center;
          break;
        case 'baseline':
          alignment = Alignment.centerLeft;
          break;
        default:
          alignment = Alignment.center;
      }
      result = Align(
        alignment: alignment,
        child: result,
      );
    }

    // 使用 Flexible 应用 flexGrow 和 flexShrink（对应原项目 FlexboxLayout.LayoutParams）
    // flexGrow 转换为 int（向下取整），最小为 1 以确保 Flexible 生效
    final flex = flexGrow > 0 ? flexGrow.toInt().clamp(1, 999) : 1;
    result = Flexible(
      flex: flex,
      fit: fit,
      child: result,
    );

    // 平台差异：layout_wrapBefore 在 Flutter 中无直接等价物，FlexboxLayout 的换行前属性无法直接映射

    return result;
  }

  /// 判断是否为绝对 URL（对应原项目 SourceLoginDialog.kt Line 133: rowUi.action.isAbsUrl()）
  ///
  /// http/https 部分走 [StringExtensions.isAbsUrl]（**大小写不敏感**，对齐原项目）。
  /// `legado://` / `yuedu://` 是 Flutter 侧额外支持的内部 scheme——原项目里
  /// 这两个会被当成 JavaScript 执行（Line 137），这里保留 URL 语义属移植适配。
  bool _isAbsUrl(String? url) {
    if (url == null || url.isEmpty) return false;
    if (url.isAbsUrl()) return true;
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.hasScheme &&
        (uri.scheme == 'legado' || uri.scheme == 'yuedu');
  }

  /// 处理按钮点击（对应原项目 Line 131-151）
  Future<void> _handleButtonClick(RowUi rowUi, List<RowUi> loginUi) async {
    final state = ref.read(sourceLoginViewModelProvider(widget.sourceKey ?? '', widget.sourceType ?? ''));
    final source = state.source;

    if (source == null) return;

    // 检查 action 是否为 URL（对应原项目 Line 133-134, 使用 isAbsUrl 判断）
    if (_isAbsUrl(rowUi.action)) {
      // 打开 URL
      try {
        final uri = Uri.parse(rowUi.action!);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('open_url_failed_format', [e]))));
        }
      }
    } else if (rowUi.action != null) {
      // JavaScript 代码（对应原项目 Line 136-149）
      await _executeButtonJavaScript(rowUi, loginUi, source);
    }
  }

  /// 执行按钮的 JavaScript 代码（对应原项目 Line 136-149）
  Future<void> _executeButtonJavaScript(
    RowUi rowUi,
    List<RowUi> loginUi,
    dynamic source,
  ) async {
    try {
      final buttonFunctionJS = rowUi.action;
      final loginJS = source.getLoginJs();

      if (loginJS == null || loginJS.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.t('no_login_js'))));
        }
        return;
      }

      // 获取登录数据（对应原项目 Line 142）
      final loginData = _getLoginData(loginUi);

      // 创建 JS 引擎（对应原项目 Line 140）
      final manager = JsEngineManager.createSync();
      final engine = manager.createEngine('SourceLogin', source: source);

      // 注入登录数据到 JS 上下文
      // 对应原项目: put("result", getLoginData(loginUi))
      final jsonData = _mapToJsonString(loginData);
      engine.evaluate('var result = $jsonData;');

      // 执行 JS 代码（对应原项目 Line 141）
      final jsCode = '$loginJS\n$buttonFunctionJS';
      engine.evaluate(jsCode);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('button_execute_success_format', [rowUi.name]))));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('button_execute_failed_format', [rowUi.name, e]))));
      }
      AppLog().put(
        'LoginUI Button ${rowUi.name} JavaScript error\n$e',
        error: e,
      );
    }
  }

  /// 将 Map 转换为 JSON 字符串
  String _mapToJsonString(Map<String, String> map) {
    final entries = map.entries.map((e) => '"${e.key}":"${e.value}"').join(',');
    return '{$entries}';
  }

  /// 收集登录数据（对应原项目 Line 153-166）
  Map<String, String> _getLoginData(List<RowUi>? loginUi) {
    final loginData = <String, String>{};

    if (loginUi == null) return loginData;

    for (final rowUi in loginUi) {
      if (rowUi.type == RowUiType.text || rowUi.type == RowUiType.password) {
        final controller = _controllers[rowUi.name];
        if (controller != null) {
          loginData[rowUi.name] = controller.text;
        }
      }
    }

    return loginData;
  }

  /// 处理登录（对应原项目 Line 168-191）
  Future<void> _onLogin(List<RowUi>? loginUi) async {
    final state = ref.read(sourceLoginViewModelProvider(widget.sourceKey ?? '', widget.sourceType ?? ''));
    final source = state.source;

    if (source == null) return;

    // 1. 收集所有输入框的数据
    final loginData = _getLoginData(loginUi);

    // 2. 如果没有数据，删除登录信息
    if (loginData.isEmpty) {
      source.removeLoginInfo();
      if (mounted) {
        // 对应原项目 onDismiss -> activity?.finish()
        Navigator.pop(context); // 关闭对话框
        Navigator.pop(context); // 关闭 SourceLoginActivity
      }
      return;
    }

    // 3. 保存登录信息
    final loginDataJson = _mapToJsonString(loginData);
    if (!source.putLoginInfo(loginDataJson)) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('save_login_info_failed'))));
      }
      return;
    }

    // 4. 执行登录 JS 脚本（对应原项目 Line 177-179）
    try {
      final loginJS = source.getLoginJs();

      if (loginJS != null && loginJS.isNotEmpty) {
        // 创建 JS 引擎
        final manager = JsEngineManager.createSync();
        final engine = manager.createEngine('SourceLogin', source: source);

        // 执行 login() 函数（对应原项目 BaseSource.login()）
        engine.evaluate(loginJS);
        engine.evaluate('''
if(typeof login=='function'){
    login.apply(this);
} else {
    throw('Function login not implements!!!')
}
''');
      }

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('login_success'))));
        // 对应原项目 onDismiss -> activity?.finish()
        Navigator.pop(context); // 关闭对话框
        Navigator.pop(context); // 关闭 SourceLoginActivity
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('login_error_format', [e]))));
      }
      AppLog().put('登录出错\n$e', error: e);
    }
  }

  /// 处理菜单选择
  void _onMenuSelected(String value) {
    switch (value) {
      case 'show_header':
        _showLoginHeader();
        break;
      case 'del_header':
        _deleteLoginHeader();
        break;
      case 'log':
        // 显示日志对话框（对应原项目 Line 125）
        unawaited(showDialog(
          context: context,
          builder: (context) => const AppLogDialog(),
        ));
        break;
    }
  }

  /// 显示登录 Header（对应原项目 Line 114-122）
  void _showLoginHeader() {
    final state = ref.read(sourceLoginViewModelProvider(widget.sourceKey ?? '', widget.sourceType ?? ''));
    final source = state.source;

    if (source == null) return;

    final loginHeader = source.getLoginHeader();

    unawaited(showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('login_header'.getString(context)),
        content: SelectableText(loginHeader ?? AppI18n.t('none_value')),
        actions: [
          TextButton(
            onPressed: () {
              // 复制到剪贴板（对应原项目 Line 119）
              if (loginHeader != null) {
                unawaited(Clipboard.setData(ClipboardData(text: loginHeader)));
              }
              Navigator.pop(context);
            },
            child: Text('copy_text'.getString(context)),
          ),
        ],
      ),
    ));
  }

  /// 删除登录 Header（对应原项目 Line 124）
  void _deleteLoginHeader() {
    final state = ref.read(sourceLoginViewModelProvider(widget.sourceKey ?? '', widget.sourceType ?? ''));
    final source = state.source;

    if (source == null) return;

    // 删除登录 Header
    source.removeLoginHeader();

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('login_header_deleted'))));
    }
  }
}
