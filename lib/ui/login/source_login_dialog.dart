/// 书源登录对话框 - 对应原 Android 项目的 SourceLoginDialog.kt
library;

import '../widget/dialog/keyboard_safe_dialog.dart';
import '../../constants/app_schemes.dart';

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert'; // jsonEncode

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/helpers/js_bridge.dart'; // JsBridge
import 'package:legava/models/analyze_rule/rss_js_actions.dart'; // java.open 四参导航
// AppStrings
import 'package:legava/data/entities/rule/row_ui.dart';
import 'package:legava/utils/string_extensions.dart'; // isAbsUrl
import 'package:legava/data/entities/rule/flex_child_style.dart';
import 'package:legava/services/http_read_aloud_service.dart';
import 'package:legava/ui/about/app_log_dialog.dart';

import 'source_login_view_model.dart';

import 'package:legava/utils/app_toast.dart';

/// 书源登录对话框 - 对应原 Android 项目的 SourceLoginDialog.kt
class SourceLoginDialog extends ConsumerStatefulWidget {
  /// 书源 key（intent.getStringExtra("key")）
  final String? sourceKey;

  /// 书源类型（intent.getStringExtra("type")）
  /// 可选值: "bookSource", "rssSource", "httpTTS"
  final String? sourceType;

  const SourceLoginDialog({super.key, this.sourceKey, this.sourceType});

  @override
  ConsumerState<SourceLoginDialog> createState() => _SourceLoginDialogState();
}

class _SourceLoginDialogState extends ConsumerState<SourceLoginDialog> {
  /// 动态 `@js:` loginUi 求值得到的行（renderLoginUi 的结果）
  List<RowUi>? _dynamicRows;
  String? _dynamicLoadedKey;
  bool _dynamicLoading = false;

  final Map<String, TextEditingController> _controllers = {};

  /// 带 action 的输入框防抖：内容变化 600ms 后才触发对应按钮
  final Map<String, Timer> _actionDebounceTimers = {};

  void _onActionInputChanged(RowUi rowUi, List<RowUi>? loginUi, String value) {
    _actionDebounceTimers[rowUi.name]?.cancel();
    _actionDebounceTimers[rowUi.name] = Timer(
      const Duration(milliseconds: 600),
      () {
        if (!mounted) return;
        unawaited(_handleButtonClick(rowUi, loginUi ?? const []));
      },
    );
  }

  /// RowUiType.toggle 的当前值，键为 rowUi.name
  final Map<String, bool> _toggleValues = {};

  /// RowUiType.select 的当前选项，键为 rowUi.name
  final Map<String, String> _selectValues = {};

  /// rowUi.viewName 求值结果（可为一段 JS），键为 rowUi.name
  final Map<String, String> _resolvedLabels = {};

  @override
  void initState() {
    super.initState();
    // 如果传入了 sourceKey 和 sourceType，初始化 ViewModel
    // SourceLoginActivity 中 initData(intent)
    if (widget.sourceKey != null && widget.sourceType != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(
          ref
              .read(
                sourceLoginViewModelProvider(
                  widget.sourceKey ?? '',
                  widget.sourceType ?? '',
                ).notifier,
              )
              .initData(),
        );
      });
    }
  }

  @override
  void dispose() {
    for (final timer in _actionDebounceTimers.values) {
      timer.cancel();
    }
    _actionDebounceTimers.clear();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      sourceLoginViewModelProvider(
        widget.sourceKey ?? '',
        widget.sourceType ?? '',
      ),
    );
    final source = state.source;

    if (source == null) {
      return const SizedBox.shrink();
    }

    // 动态 `@js:` loginUi：异步求值脚本拿到行配置（renderLoginUi）
    final sourceKey = source.getTag();
    if (_dynamicLoadedKey != sourceKey && !_dynamicLoading) {
      final js = source.getLoginUiJs();
      if (js != null && js.isNotEmpty) {
        _dynamicLoading = true;
        unawaited(_loadDynamicLoginUi(source, js, sourceKey));
      } else {
        _dynamicLoadedKey = sourceKey;
      }
    }

    // 解析 loginUi 配置（Line 58: source.loginUi()）
    // 注意: 因 Dart 不允许 getter 和方法同名，方法名保留为 parseLoginUi
    // 详见 base_source.dart 中的平台限制说明
    final loginUi = _dynamicRows ?? source.parseLoginUi();
    final loginInfo = source.getLoginInfoMap();

    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: Text(I18nFmt.loginSource(source.getTag())),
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
                  value: 'clear_login_info',
                  child: Text('clear_login_info'.getString(context)),
                ),
                PopupMenuItem(
                  value: 'log',
                  child: Text('log'.getString(context)),
                ),
              ],
            ),
          ],
        ),
        body: KeyboardSafeContent(
          maxHeightFactor: 0.85,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _buildLoginFormItems(loginUi, loginInfo, source),
            ),
          ),
        ),
      ),
    );
  }

  /// 构建登录表单项（Line 60-101）
  List<Widget> _buildLoginFormItems(
    List<RowUi>? loginUi,
    Map<String, String>? loginInfo,
    dynamic source,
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
            // 文本输入框（Line 62-71，ItemSourceEditBinding / TextInputLayout 下划线风格）
            // 复用已存在的控制器，避免 build() 重建时丢失用户输入与内存泄漏
            // 初值优先级：loginInfo > value > default（Line 181）
            final controller = _controllers.putIfAbsent(
              rowUi.name,
              () => TextEditingController(text: rowUi.resolveValue(loginInfo)),
            );

            widgets.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: TextField(
                  controller: controller,
                  onChanged: rowUi.action != null && rowUi.action!.isNotEmpty
                      ? (v) => _onActionInputChanged(rowUi, loginUi, v)
                      : null,
                  decoration: InputDecoration(
                    labelText: _labelFor(rowUi, loginUi, source),
                    border: const UnderlineInputBorder(),
                  ),
                ),
              ),
            );
            break;

          case RowUiType.password:
            // 密码输入框（Line 73-84，ItemSourceEditBinding / TextInputLayout 下划线风格）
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
                  onChanged: rowUi.action != null && rowUi.action!.isNotEmpty
                      ? (v) => _onActionInputChanged(rowUi, loginUi, v)
                      : null,
                  decoration: InputDecoration(
                    labelText: _labelFor(rowUi, loginUi, source),
                    border: const UnderlineInputBorder(),
                  ),
                ),
              ),
            );
            break;

          case RowUiType.label:
            // 静态文本（Line 141-160）
            widgets.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Text(_labelFor(rowUi, loginUi, source)),
              ),
            );
            break;

          case RowUiType.toggle:
            // 开关（Line 162-190）
            final selected = _toggleValues.putIfAbsent(
              rowUi.name,
              () => rowUi.defaultValue == 'true',
            );
            widgets.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: SwitchListTile(
                  title: Text(_labelFor(rowUi, loginUi, source)),
                  value: selected,
                  onChanged: (v) =>
                      setState(() => _toggleValues[rowUi.name] = v),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            );
            break;

          case RowUiType.select:
            // 下拉选择，候选来自 chars（其次 options），Line 192-215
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
                    labelText: _labelFor(rowUi, loginUi, source),
                    border: const UnderlineInputBorder(),
                  ),
                  items: opts
                      .map(
                        (o) =>
                            DropdownMenuItem<String>(value: o, child: Text(o)),
                      )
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
            // 长按超过 666ms 时给脚本注入 isLongClick=true
            bool longPressed = false;
            final buttonWidget = GestureDetector(
              onLongPress: () => longPressed = true,
              child: ElevatedButton(
                onPressed: () {
                  final isLong = longPressed;
                  longPressed = false;
                  unawaited(
                    _handleButtonClick(rowUi, loginUi, isLongClick: isLong),
                  );
                },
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
              ),
            );

            // 应用 RowUi 的 style 配置（rowUi.style().apply(it.root)）
            //
            // ⚠️ Flexible 必须是 Flex（Column/Row）的**直接子节点**。
            // 以前写成 Padding(child: _applyFlexChildStyle(...))，
            // 就变成 Padding → Flexible → ElevatedButton，运行时抛
            // "Incorrect use of ParentDataWidget"（登录页整页报错）。
            // 现在把 Padding 放进 Flexible 内部，Flexible 直接挂在 Column 上。
            widgets.add(
              _applyFlexChildStyle(
                Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: buttonWidget,
                ),
                rowUi.style,
              ),
            );
            break;
        }
      }
    } catch (e) {
      AppLog().put('登录UI JSON 数据错误\n$e', error: e, toast: true);
      widgets.add(Text(I18nFmt.loginUiJsonErrorFormat(e)));
    }

    return widgets;
  }

  /// 应用 FlexChildStyle 样式到子组件（FlexChildStyle.apply(view)）
  ///
  /// 将 Android FlexboxLayout 的子项布局参数映射到 Flutter 的 Flexible/Expanded 组件：
  /// - layout_flexGrow -> flex 参数
  /// - layout_flexShrink -> FlexFit.loose（可收缩）/ FlexFit.tight（不可收缩）
  /// - layout_alignSelf -> 通过 Align 实现交叉轴对齐
  /// - layout_flexBasisPercent -> 通过 SizedBox 设置基础百分比宽度
  Widget _applyFlexChildStyle(Widget child, FlexChildStyle? style) {
    // 如果没有样式，使用默认样式（rowUi.style() 返回 defaultStyle）
    final flexStyle = style ?? FlexChildStyle.defaultStyle;

    Widget result = child;

    // 应用 flexBasisPercent（lp.flexBasisPercent）
    // 当 flexBasisPercent >= 0 时，设置基础宽度为父容器宽度的百分比
    if (flexStyle.layoutFlexBasisPercent >= 0) {
      result = FractionallySizedBox(
        widthFactor: flexStyle.layoutFlexBasisPercent,
        child: result,
      );
    }

    // 应用 alignSelf（lp.alignSelf）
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
      result = Align(alignment: alignment, child: result);
    }

    // 纵向 Column + 无界高度不能包 Flexible，会让登录页整页崩溃；
    // flexGrow/flexShrink 属横向 FlexboxLayout，纵向布局中刻意忽略。
    // 同理 layout_wrapBefore 在 Flutter 无等价物。

    return result;
  }

  /// 判断是否为绝对 URL（SourceLoginDialog.kt Line 133: rowUi.action.isAbsUrl()）
  ///
  /// http/https 部分走 [StringExtensions.isAbsUrl]（**大小写不敏感**，）。
  /// `legado://` / `yuedu://` 是 Flutter 侧额外支持的内部 scheme——里
  /// 这两个会被当成 JavaScript 执行（Line 137），这里保留 URL 语义属移植适配。
  bool _isAbsUrl(String? url) {
    if (url == null || url.isEmpty) return false;
    if (url.isAbsUrl()) return true;
    final uri = Uri.tryParse(url);
    return uri != null && uri.hasScheme && isInternalScheme(uri.scheme);
  }

  /// 处理按钮点击（Line 131-151）
  Future<void> _handleButtonClick(
    RowUi rowUi,
    List<RowUi> loginUi, {
    bool isLongClick = false,
  }) async {
    final state = ref.read(
      sourceLoginViewModelProvider(
        widget.sourceKey ?? '',
        widget.sourceType ?? '',
      ),
    );
    final source = state.source;

    if (source == null) return;

    // 检查 action 是否为 URL（Line 133-134, 使用 isAbsUrl 判断）
    if (_isAbsUrl(rowUi.action)) {
      // 打开 URL
      try {
        final uri = Uri.parse(rowUi.action!);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      } catch (e) {
        if (mounted) {
          AppToast.showMessage(I18nFmt.openUrlFailedFormat(e));
        }
      }
    } else if (rowUi.action != null) {
      // JavaScript 代码（Line 136-149）
      await _executeButtonJavaScript(
        rowUi,
        loginUi,
        source,
        isLongClick: isLongClick,
      );
    }
  }

  /// 执行按钮的 JavaScript 代码（Line 136-149）
  Future<void> _executeButtonJavaScript(
    RowUi rowUi,
    List<RowUi> loginUi,
    dynamic source, {
    bool isLongClick = false,
  }) async {
    try {
      final buttonFunctionJS = rowUi.action;
      final loginJS = source.getLoginJs();

      if (loginJS == null || loginJS.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(AppI18n.t('no_login_js'))));
        }
        return;
      }

      // 获取登录数据（Line 142）
      final loginData = _getLoginData(loginUi);

      // 注入登录数据到 JS 上下文（put("result", getLoginData(loginUi))）
      // 走 source.evalJS：其内部用 JsEngineManager.withEngine，执行完自动释放
      // QuickJS 运行时。此前这里手动 createEngine 却从不释放，每次点击都会
      // 泄漏一个运行时（base_source.dart Line 403-409 明确警告过该模式）。
      final jsonData = _mapToJsonString(loginData);
      await source.evalJS(
        '$loginJS\n$buttonFunctionJS',
        bindingsConfig: (engine) {
          engine.evaluate('var result = $jsonData;');
          engine.evaluate('var book = {}; var chapter = {};');
          engine.evaluate('var isLongClick = $isLongClick;');
          _registerLoginUiBridge(engine);
        },
      );

      if (mounted) {
        AppToast.showMessage(I18nFmt.buttonExecuteSuccessFormat(rowUi.name));
      }
    } catch (e) {
      if (mounted) {
        AppToast.showMessage(I18nFmt.buttonExecuteFailedFormat(rowUi.name, e));
      }
      AppLog().put(
        'LoginUI Button ${rowUi.name} JavaScript error\n$e',
        error: e,
      );
    }
  }

  /// 把 SourceLoginJsExtensions 独有函数暴露给登录 UI 的 JS
  ///
  /// 对应jsHelp.md Line 74-99 / SourceLoginJsExtensions.kt：
  /// copyText、upLoginData、reLoginView、clearTtsCache，以及从
  /// RssJsExtensions 继承来的四参 open(name, url, title, origin)。
  /// 这些都是**登录/发现按钮/图片 click 作用域**独有，不应加到通用 java 对象上。
  ///
  /// JsBridge.register 只注册 Dart 侧的 onMessage 通道，JS 侧仍要显式挂到
  /// java 对象上——与 analyze_rule_tool_parts 里挂 java.searchBook 同一套路。
  void _registerLoginUiBridge(dynamic engine) {
    final bridge = JsBridge(engine);
    bridge.register('javaUpLoginData', (args) {
      _applyUpUiData(_toStringMap(args));
      return null;
    });
    bridge.register('javaReLoginView', (args) {
      // deltaUp：用它做增量重排（只动变化的行）；本端直接整表重建，
      // 行为一致但省掉按 name 的差分逻辑。
      if (mounted) setState(() {});
      return null;
    });
    // TTS 登录脚本可主动清空朗读缓存（对应clearTtsCache）
    bridge.register('javaClearTtsCache', (args) {
      unawaited(HttpReadAloudService().clearAllCache());
      return null;
    });
    // 复制文本到剪贴板（jsHelp.md:84），全平台可用 Clipboard.setData。
    bridge.register('javaCopyText', (args) {
      final text = args is List && args.isNotEmpty
          ? args[0]?.toString() ?? ''
          : args?.toString() ?? '';
      unawaited(Clipboard.setData(ClipboardData(text: text)));
      return null;
    });
    // 四参 open：与 RSS 作用域共用 RssJsActions 的导航分派。
    // 单参 open(url)：通用 JsExtensions.open，用已引入的 url_launcher 打开。
    bridge.register('javaOpen', (args) {
      final url = args is List && args.isNotEmpty
          ? args[0]?.toString() ?? ''
          : args?.toString() ?? '';
      if (url.isEmpty) return null;
      final uri = Uri.tryParse(url);
      if (uri != null) {
        unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
      }
      return null;
    });
    bridge.register('javaOpenSource', (args) {
      if (args is! List || args.isEmpty) return null;
      final name = args[0]?.toString() ?? '';
      if (name.isEmpty) return null;
      RssJsActions.instance?.openJava(
        name,
        url: args.length > 1 ? args[1]?.toString() : null,
        title: args.length > 2 ? args[2]?.toString() : null,
        origin: args.length > 3 ? args[3]?.toString() : null,
        currentSourceKey: widget.sourceKey,
        currentSourceType: widget.sourceType ?? 'bookSource',
      );
      return null;
    });
    engine.evaluate('''
      var java = java || {};
      java.upLoginData = function(d) { return javaUpLoginData(d); };
      java.reLoginView = function(d) { return javaReLoginView(d); };
      java.clearTtsCache = function() { return javaClearTtsCache(); };
      java.copyText = function(t) { return javaCopyText(t); };
      // open 有两个重载：通用 open(url) 与四参 open(name,url,title,origin)，
      // 按实参个数分派（与 analyze_rule_tool_parts 的 RSS 作用域一致）。
      java.open = function(name, url, title, origin) {
        if (arguments.length === 1) return javaOpen(name);
        return javaOpenSource(name, url, title, origin);
      };
    ''');
  }

  /// JS 回传的对象转成 `Map<String, String>`
  Map<String, String> _toStringMap(dynamic args) {
    final map = <String, String>{};
    dynamic raw = args;
    if (raw is List && raw.isNotEmpty) raw = raw[0];
    if (raw is Map) {
      raw.forEach((k, v) => map[k.toString()] = v?.toString() ?? '');
    }
    return map;
  }

  /// 应用 java.upLoginData 回传的字段值（handleUpUiData）
  void _applyUpUiData(Map<String, String> data) {
    if (data.isEmpty || !mounted) return;
    setState(() {
      for (final e in data.entries) {
        final controller = _controllers[e.key];
        if (controller != null && controller.text != e.value) {
          controller.text = e.value;
        }
        _selectValues[e.key] = e.value;
      }
    });
  }

  /// 执行 `@js:` loginUi 脚本，把返回的 JSON 变成登录表单行
  /// 对应SourceLoginDialog.renderLoginUi() L743-770
  Future<void> _loadDynamicLoginUi(
    dynamic source,
    String js,
    String sourceKey,
  ) async {
    try {
      final loginJs = source.getLoginJs() as String? ?? '';
      final jsonData = _mapToJsonString(_getLoginData(null));
      // 会把当前登录数据作为 result 注入；本端 evalJSAsync 无绑定钩子，
      // 直接在脚本前声明同名变量，效果等价。
      final result = await source.evalJSAsync(
        'var result = $jsonData;\n$loginJs\n$js',
      );
      String? rowsText;
      if (result is String) {
        rowsText = result;
      } else if (result != null) {
        rowsText = jsonEncode(result);
      }
      final rows = rowsText == null ? null : source.parseLoginUiText(rowsText);
      if (!mounted) return;
      setState(() {
        _dynamicRows = rows;
        _dynamicLoadedKey = sourceKey;
        _dynamicLoading = false;
      });
    } catch (e) {
      AppLog().put('动态 loginUi 求值失败\n$e', error: e);
      if (!mounted) return;
      setState(() {
        _dynamicLoadedKey = sourceKey;
        _dynamicLoading = false;
      });
    }
  }

  /// 执行 loginUi 相关 JS 并取字符串结果（evalUiJs Line 225-256）
  ///
  /// 注入 result/book/chapter 三个绑定；book/chapter 在本端 ViewModel
  /// 里不存在，故只注入 result（登录表单当前值）。
  /// 失败返回 null，由调用方决定兜底文案。
  Future<String?> _evalUiJs(
    dynamic source,
    List<RowUi>? loginUi,
    String jsStr,
  ) async {
    final loginJs = source.getLoginJs() as String?;
    final jsonData = _mapToJsonString(_getLoginData(loginUi));
    try {
      final res = await source.evalJS(
        '${loginJs ?? ''}\n$jsStr',
        bindingsConfig: (engine) {
          engine.evaluate('var result = $jsonData;');
          // 还注入 book/chapter（当前阅读上下文）；本端登录页不携带
          // 阅读上下文，用空对象占位，避免脚本引用时抛 ReferenceError。
          engine.evaluate('var book = {}; var chapter = {};');
          _registerLoginUiBridge(engine);
        },
      );
      if (res == null) return null;
      final str = res.toString();
      return str.isEmpty ? null : str;
    } catch (e) {
      AppLog().put('loginUi JS 执行失败\n$e', error: e);
      return null;
    }
  }

  /// 计算一行的标题（Line 324-341）
  ///
  /// viewName 若在 3-19 字符且首尾为单引号，视为字面量；否则当作 JS 求值，
  /// 求值失败分别兜底为 'null' / 'err'，与一致。
  String _labelFor(RowUi rowUi, List<RowUi>? loginUi, dynamic source) {
    final viewName = rowUi.viewName;
    if (viewName == null || viewName.isEmpty) return rowUi.hint ?? rowUi.name;

    final literal = RowUi.literalViewName(viewName);
    if (literal != null) return literal;

    final cached = _resolvedLabels[rowUi.name];
    if (cached != null) return cached;
    unawaited(_resolveViewName(rowUi, loginUi, source));
    return rowUi.name;
  }

  /// 异步求值 viewName 并刷新该行标题
  Future<void> _resolveViewName(
    RowUi rowUi,
    List<RowUi>? loginUi,
    dynamic source,
  ) async {
    final res = await _evalUiJs(source, loginUi, rowUi.viewName!);
    if (!mounted) return;
    setState(() => _resolvedLabels[rowUi.name] = res ?? 'null');
  }

  /// 将 Map 转换为 JSON 字符串
  ///
  /// 必须走 jsonEncode：此前手工拼 `"k":"v"`，值里含 `"`、`\` 或换行时，
  /// 注入到 JS 的 `var result = {...}` 会成为非法字面量，表现为登录直接报错。
  /// 密码里带引号就会触发。
  String _mapToJsonString(Map<String, String> map) => jsonEncode(map);

  /// 收集登录数据（Line 153-166）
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

  /// 处理登录（Line 168-191）
  Future<void> _onLogin(List<RowUi>? loginUi) async {
    final state = ref.read(
      sourceLoginViewModelProvider(
        widget.sourceKey ?? '',
        widget.sourceType ?? '',
      ),
    );
    final source = state.source;

    if (source == null) return;

    // 1. 收集所有输入框的数据
    final loginData = _getLoginData(loginUi);

    // 2. 如果没有数据，删除登录信息
    if (loginData.isEmpty) {
      source.removeLoginInfo();
      if (mounted) {
        // 只关对话框：登录页本体由 SourceLoginActivity 在 showDialog
        // 返回后统一 maybePop —— 不要连续 pop 两次
        //（第二次 pop 用的是已经失效的 context，且会把下面的书源/发现页
        //  一起弹掉，表现为「登录后跳到了错误的页面」）。
        Navigator.of(context).pop();
      }
      return;
    }

    // 3. 保存登录信息
    final loginDataJson = _mapToJsonString(loginData);
    if (!source.putLoginInfo(loginDataJson)) {
      if (mounted) {
        AppToast.showMessage(AppI18n.t('save_login_info_failed'));
      }
      return;
    }

    // 4. 执行登录 JS 脚本（Line 177-179）
    try {
      final loginJS = source.getLoginJs();

      if (loginJS != null && loginJS.isNotEmpty) {
        // 执行 login() 函数（BaseSource.login()）
        // 同上：走 source.evalJS 以便执行完释放 QuickJS 运行时
        await source.evalJS('''$loginJS
if(typeof login=='function'){
    login.apply(this);
} else {
    throw('Function login not implements!!!')
}
''');
      }

      if (mounted) {
        // 提示交给登录页关闭后的上层（这里 pop 完 context 就失效了，
        // SnackBar 也看不到）；只关对话框，由 SourceLoginActivity 退出本页。
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        AppToast.showMessage(I18nFmt.loginErrorFormat(e));
      }
      AppLog().put('登录出错\n$e', error: e);
    }
  }

  /// 处理菜单选择
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'show_header':
        _showLoginHeader();
        break;
      case 'del_header':
        _deleteLoginHeader();
        break;
      // 清除登录信息（对应SourceLoginDialog.kt:687-698）
      case 'clear_login_info':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('clear_login_info'.getString(ctx)),
            content: Text('sure_del'.getString(ctx)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('cancel'.getString(ctx)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('ok'.getString(ctx)),
              ),
            ],
          ),
        );
        if (confirmed != true) break;
        final source = ref
            .read(
              sourceLoginViewModelProvider(
                widget.sourceKey ?? '',
                widget.sourceType ?? '',
              ),
            )
            .source;
        // 同时清登录信息与 header，避免残留鉴权头
        source?.removeLoginInfo();
        source?.removeLoginHeader();
        if (mounted) Navigator.of(context).pop();
        break;
      case 'log':
        // 显示日志对话框（Line 125）
        unawaited(
          showDialog(
            context: context,
            builder: (context) => const AppLogDialog(),
          ),
        );
        break;
    }
  }

  /// 显示登录 Header（Line 114-122）
  void _showLoginHeader() {
    final state = ref.read(
      sourceLoginViewModelProvider(
        widget.sourceKey ?? '',
        widget.sourceType ?? '',
      ),
    );
    final source = state.source;

    if (source == null) return;

    final loginHeader = source.getLoginHeader();

    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('login_header'.getString(context)),
          content: SelectableText(loginHeader ?? AppI18n.t('none_value')),
          actions: [
            TextButton(
              onPressed: () {
                // 复制到剪贴板（Line 119）
                if (loginHeader != null) {
                  unawaited(
                    Clipboard.setData(ClipboardData(text: loginHeader)),
                  );
                }
                Navigator.pop(context);
              },
              child: Text('copy_text'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 删除登录 Header（Line 124）
  void _deleteLoginHeader() {
    final state = ref.read(
      sourceLoginViewModelProvider(
        widget.sourceKey ?? '',
        widget.sourceType ?? '',
      ),
    );
    final source = state.source;

    if (source == null) return;

    // 删除登录 Header
    source.removeLoginHeader();

    if (mounted) {
      AppToast.showMessage(AppI18n.t('login_header_deleted'));
    }
  }
}
