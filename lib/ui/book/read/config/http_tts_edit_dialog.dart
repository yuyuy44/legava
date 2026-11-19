import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/http_tts.dart'; // HttpTTS
import 'package:legava/ui/about/app_log_dialog.dart'; // AppLogDialog
import 'package:legava/ui/login/source_login_v2_dialog.dart'; // SourceLoginV2Dialog
import 'package:legava/ui/book/read/config/http_tts_edit_view_model.dart'; // HttpTtsEditViewModel
import 'package:legava/utils/app_i18n.dart'; // AppI18n

/// HTTP TTS 编辑对话框 - 对应原 Android 项目的 HttpTtsEditDialog.kt
class HttpTtsEditDialog extends ConsumerStatefulWidget {
  final HttpTTS? httpTTS;

  const HttpTtsEditDialog({super.key, this.httpTTS});

  @override
  ConsumerState<HttpTtsEditDialog> createState() => _HttpTtsEditDialogState();
}

class _HttpTtsEditDialogState extends ConsumerState<HttpTtsEditDialog> {
  final TextEditingController _nameController = TextEditingController();
  // URL 字段使用语法高亮（对应原项目 tvUrl.addLegadoPattern/addJsonPattern/addJsPattern）
  final CodeHighlightController _urlController = CodeHighlightController(
    applyLegadoPattern: true,
    applyJsonPattern: true,
    applyJsPattern: true,
  );
  final TextEditingController _contentTypeController = TextEditingController();
  final TextEditingController _concurrentRateController =
      TextEditingController();
  /// 引擎级段落间隔（对应上游 HttpTTS.pauseDuration）
  final TextEditingController _pauseDurationController =
      TextEditingController();
  // 登录URL 字段使用语法高亮（对应原项目 tvLoginUrl.addLegadoPattern/addJsonPattern/addJsPattern）
  final CodeHighlightController _loginUrlController = CodeHighlightController(
    applyLegadoPattern: true,
    applyJsonPattern: true,
    applyJsPattern: true,
  );
  // 登录UI 字段使用 JSON 高亮（对应原项目 tvLoginUi.addJsonPattern）
  final CodeHighlightController _loginUiController = CodeHighlightController(
    applyJsonPattern: true,
  );
  // 登录检查JS 字段使用 JS 高亮（对应原项目 tvLoginCheckJs.addJsPattern）
  final CodeHighlightController _loginCheckJsController =
      CodeHighlightController(applyJsPattern: true);
  // 请求头字段使用语法高亮（对应原项目 tvHeaders.addLegadoPattern/addJsonPattern/addJsPattern）
  final CodeHighlightController _headerController = CodeHighlightController(
    applyLegadoPattern: true,
    applyJsonPattern: true,
    applyJsPattern: true,
  );

  @override
  void initState() {
    super.initState();
    if (widget.httpTTS != null) {
      _nameController.text = widget.httpTTS!.name;
      _urlController.text = widget.httpTTS!.url;
      _contentTypeController.text = widget.httpTTS!.contentType ?? '';
      _concurrentRateController.text = widget.httpTTS!.concurrentRate ?? '';
    _pauseDurationController.text =
        widget.httpTTS!.pauseDuration > 0
            ? widget.httpTTS!.pauseDuration.toString()
            : '';
      _loginUrlController.text = widget.httpTTS!.loginUrl ?? '';
      _loginUiController.text = widget.httpTTS!.loginUi ?? '';
      _loginCheckJsController.text = widget.httpTTS!.loginCheckJs ?? '';
      _headerController.text = widget.httpTTS!.header ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _contentTypeController.dispose();
    _concurrentRateController.dispose();
    _pauseDurationController.dispose();
    _loginUrlController.dispose();
    _loginUiController.dispose();
    _loginCheckJsController.dispose();
    _headerController.dispose();
    super.dispose();
  }

  /// 从视图构建 HttpTTS 对象（对应原项目 dataFromView）
  HttpTTS _dataFromView() {
    return HttpTTS(
      id: widget.httpTTS?.id ?? DateTime.now().millisecondsSinceEpoch,
      name: _nameController.text.trim(),
      url: _urlController.text.trim(),
      contentType: _contentTypeController.text.trim().isEmpty
          ? null
          : _contentTypeController.text.trim(),
      concurrentRate: _concurrentRateController.text.trim().isEmpty
          ? null
          : _concurrentRateController.text.trim(),
      // 段落间隔 clamp 到上游的 0-10000 毫秒
      pauseDuration:
          (int.tryParse(_pauseDurationController.text.trim()) ?? 0).clamp(
            0,
            10000,
          ),
      loginUrl: _loginUrlController.text.trim().isEmpty
          ? null
          : _loginUrlController.text.trim(),
      loginUi: _loginUiController.text.trim().isEmpty
          ? null
          : _loginUiController.text.trim(),
      loginCheckJs: _loginCheckJsController.text.trim().isEmpty
          ? null
          : _loginCheckJsController.text.trim(),
      header: _headerController.text.trim().isEmpty
          ? null
          : _headerController.text.trim(),
    );
  }

  /// 保存 HTTP TTS（对应原项目 R.id.menu_save）
  Future<void> _save() async {
    final name = _nameController.text.trim();
    final url = _urlController.text.trim();

    if (name.isEmpty || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('name_and_url_required'.getString(context)),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    final httpTTS = _dataFromView();
    // 走 ViewModel 保存而非直接写库：HttpTtsEditViewModel.save 在入库后还会
    // postEvent(EventBus.aloudState) 刷新朗读引擎。此前直接调 dao 插入，
    // 正在使用的朗读引擎不会被更新，改动要重启后才生效。
    await ref.read(httpTtsEditViewModelProvider.notifier).save(httpTTS);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.t('save_success')),
          duration: const Duration(seconds: 1),
        ),
      );
      Navigator.pop(context, httpTTS);
    }
  }

  /// 登录（对应原项目 R.id.menu_login）
  /// 对应原项目: viewModel.save(httpTts) then startActivity SourceLoginActivity with type="httpTts" key=httpTts.id
  Future<void> _login() async {
    final httpTts = _dataFromView();
    if (httpTts.loginUrl?.isEmpty ?? true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('login_url_required'.getString(context)),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    // 先保存，再打开登录对话框（对应原项目 viewModel.save(httpTts) { startActivity<SourceLoginActivity> }）
    await ref.read(httpTtsEditViewModelProvider.notifier).save(httpTts);

    if (mounted) {
      // 对应原项目: startActivity<SourceLoginActivity> { putExtra("type", "httpTts"); putExtra("key", httpTts.id.toString()) }
      unawaited(
        showDialog(
          context: context,
          builder: (context) => SourceLoginV2Dialog(
            sourceKey: httpTts.id.toString(),
            sourceType: 'httpTTS',
          ),
        ),
      );
    }
  }

  /// 显示登录Header（对应原项目 R.id.menu_show_login_header）
  void _showLoginHeader() {
    final httpTts = _dataFromView();
    final loginHeader = httpTts.getLoginHeader();
    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('login_header_label'.getString(context)),
          content: Text(loginHeader ?? 'none_value'.getString(context)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 删除登录Header（对应原项目 R.id.menu_del_login_header）
  /// 对应原项目: dataFromView().removeLoginHeader()
  /// 注意: removeLoginHeader 操作的是缓存，不需要额外保存到数据库
  void _deleteLoginHeader() {
    final httpTts = _dataFromView();
    httpTts.removeLoginHeader();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('deleted_login_header'.getString(context)),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  /// 复制规则（对应原项目 R.id.menu_copy_source）
  Future<void> _copySource() async {
    final httpTts = _dataFromView();
    final jsonStr = const JsonEncoder.withIndent('  ')
        .convert(httpTts.toJson());
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.t('copied_to_clipboard')),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  /// 粘贴规则（对应原项目 R.id.menu_paste_source）
  Future<void> _pasteSource() async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      final text = clipboardData?.text;

      if (text == null || text.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppI18n.t('clipboard_empty')),
              duration: const Duration(seconds: 1),
            ),
          );
        }
        return;
      }

      final trimmed = text.trim();
      HttpTTS httpTTS;

      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          final jsonMap = jsonDecode(trimmed) as Map<String, dynamic>;
          httpTTS = HttpTTS.fromJson(jsonMap);
        } catch (e) {
          throw Exception('JSON 对象解析失败: $e');
        }
      } else if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
        try {
          final jsonList = jsonDecode(trimmed) as List<dynamic>;
          if (jsonList.isEmpty) {
            throw Exception('JSON 数组为空');
          }
          final firstItem = jsonList.first as Map<String, dynamic>;
          httpTTS = HttpTTS.fromJson(firstItem);
        } catch (e) {
          throw Exception('JSON 数组解析失败: $e');
        }
      } else {
        throw Exception('格式不对，必须是 JSON 对象或数组');
      }

      // 填充表单（对应原项目 initView(it)）
      if (mounted) {
        setState(() {
          _nameController.text = httpTTS.name;
          _urlController.text = httpTTS.url;
          _contentTypeController.text = httpTTS.contentType ?? '';
          _concurrentRateController.text = httpTTS.concurrentRate ?? '';
          _pauseDurationController.text =
              httpTTS.pauseDuration > 0
                  ? httpTTS.pauseDuration.toString()
                  : '';
          _loginUrlController.text = httpTTS.loginUrl ?? '';
          _loginUiController.text = httpTTS.loginUi ?? '';
          _loginCheckJsController.text = httpTTS.loginCheckJs ?? '';
          _headerController.text = httpTTS.header ?? '';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppI18n.t('pasted_rule')),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(I18nFmt.pasteFailed(e)),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  /// 显示日志（对应原项目 R.id.menu_log -> `showDialogFragment<AppLogDialog>()`）
  void _showLog() {
    unawaited(
      showDialog(context: context, builder: (context) => const AppLogDialog()),
    );
  }

  /// 显示帮助（对应原项目 R.id.menu_help -> showHelp("httpTTSHelp")）
  void _showHelp() {
    try {
      unawaited(
        rootBundle.loadString('assets/web/help/md/httpTTSHelp.md').then((
          mdText,
        ) {
          if (!mounted) return;
          unawaited(
            showDialog(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(AppI18n.t('help')),
                content: SingleChildScrollView(
                  child: Text(mdText, style: const TextStyle(fontSize: 14)),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(AppI18n.t('confirm')),
                  ),
                ],
              ),
            ),
          );
        }),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(I18nFmt.loadHelpFileFailed(e)),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  /// 显示菜单（对应原项目 initMenu + onMenuItemClick）
  void _showMenu() {
    final RenderBox button = context.findRenderObject() as RenderBox;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final offset = button.localToGlobal(Offset.zero, ancestor: overlay);
    final size = button.size;
    final position = RelativeRect.fromLTRB(
      offset.dx,
      offset.dy + size.height,
      offset.dx + 1,
      offset.dy + size.height + 1,
    );

    final hasLoginUrl = _loginUrlController.text.trim().isNotEmpty;

    unawaited(
      showMenu<String>(
        context: context,
        position: position,
        items: [
          // 保存（对应原项目 R.id.menu_save）
          PopupMenuItem(
            value: 'save',
            child: Text('action_save'.getString(context)),
          ),
          // 登录（仅 loginUrl 非空时显示，对应原项目 R.id.menu_login）
          if (hasLoginUrl)
            PopupMenuItem(
              value: 'login',
              child: Text('login'.getString(context)),
            ),
          // 显示登录Header（对应原项目 R.id.menu_show_login_header）
          PopupMenuItem(
            value: 'show_login_header',
            child: Text('login_header_label'.getString(context)),
          ),
          // 删除登录Header（对应原项目 R.id.menu_del_login_header）
          PopupMenuItem(
            value: 'del_login_header',
            child: Text('del_login_header_label'.getString(context)),
          ),
          // 复制规则（对应原项目 R.id.menu_copy_source）
          PopupMenuItem(
            value: 'copy_source',
            child: Text('copy_rule'.getString(context)),
          ),
          // 粘贴规则（对应原项目 R.id.menu_paste_source）
          PopupMenuItem(
            value: 'paste_source',
            child: Text('paste_rule'.getString(context)),
          ),
          // 日志（对应原项目 R.id.menu_log -> AppLogDialog）
          PopupMenuItem(
            value: 'log',
            child: Text('log_label'.getString(context)),
          ),
          // 帮助（对应原项目 R.id.menu_help -> showHelp("httpTTSHelp")）
          PopupMenuItem(value: 'help', child: Text('help'.getString(context))),
        ],
      ).then((value) {
        if (value == null || !mounted) return;
        switch (value) {
          case 'save':
            unawaited(_save());
            break;
          case 'login':
            unawaited(_login());
            break;
          case 'show_login_header':
            _showLoginHeader();
            break;
          case 'del_login_header':
            _deleteLoginHeader();
            break;
          case 'copy_source':
            unawaited(_copySource());
            break;
          case 'paste_source':
            unawaited(_pasteSource());
            break;
          case 'log':
            _showLog();
            break;
          case 'help':
            _showHelp();
            break;
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasLoginUrl = _loginUrlController.text.trim().isNotEmpty;

    return AlertDialog(
      title: Row(
        children: [
          Text(
            widget.httpTTS == null
                ? 'add_http_tts'.getString(context)
                : 'edit_http_tts'.getString(context),
          ),
          const Spacer(),
          // 菜单按钮（对应原项目 toolBar.inflateMenu(R.menu.speak_engine_edit)）
          IconButton(
            icon: const Icon(Icons.more_vert, size: 20),
            onPressed: _showMenu,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'name_required_label'.getString(context),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _urlController,
                decoration: const InputDecoration(labelText: 'URL *'),
                maxLines: 2,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _contentTypeController,
                decoration: const InputDecoration(labelText: 'Content-Type'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _concurrentRateController,
                decoration: InputDecoration(
                  labelText: 'concurrent_rate'.getString(context),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _pauseDurationController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'http_tts_pause_duration'.getString(context),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _loginUrlController,
                decoration: InputDecoration(
                  labelText: 'login_url_label'.getString(context),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _loginUiController,
                decoration: InputDecoration(
                  labelText: 'login_ui_json'.getString(context),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _loginCheckJsController,
                decoration: InputDecoration(
                  labelText: 'login_check_js'.getString(context),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _headerController,
                decoration: InputDecoration(
                  labelText: 'request_headers_json'.getString(context),
                ),
                maxLines: 3,
              ),
            ],
          ),
        ),
      ),
      actions: [
        // 登录按钮（仅 loginUrl 非空时显示，对应原项目 R.id.menu_login）
        if (hasLoginUrl)
          TextButton(
            onPressed: _login,
            child: Text('login'.getString(context)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        ElevatedButton(
          onPressed: _save,
          child: Text('action_save'.getString(context)),
        ),
      ],
    );
  }
}

/// 代码语法高亮 TextEditingController
///
/// 对应原项目 CodeView + CodeViewExtensions.kt 的语法高亮功能。
/// 通过重写 buildTextSpan 方法，在 TextField 中显示高亮的代码。
///
/// 支持三种高亮模式（对应原项目的 addLegadoPattern/addJsonPattern/addJsPattern）：
/// - [applyLegadoPattern]: Legado 规则模式（||, &&, %%, @js:, @Json:, @css:, @@, @XPath:）
/// - [applyJsonPattern]: JSON 模式（"key":, ", {, }, [, ]）
/// - [applyJsPattern]: JS 模式（var, 操作符, \n）
class CodeHighlightController extends TextEditingController {
  CodeHighlightController({
    super.text,
    this.applyLegadoPattern = false,
    this.applyJsonPattern = false,
    this.applyJsPattern = false,
  });

  /// 是否应用 Legado 规则模式
  final bool applyLegadoPattern;

  /// 是否应用 JSON 模式
  final bool applyJsonPattern;

  /// 是否应用 JS 模式
  final bool applyJsPattern;

  // 颜色定义（对应原项目 res/values/colors.xml 中的 Material Design 颜色）
  static const Color _legadoColor = Color(0xFFE65100); // md_orange_900
  static const Color _jsonColor = Color(0xFF1565C0); // md_blue_800
  static const Color _wrapColor = Color(0xFF607D8B); // md_blue_grey_500
  static const Color _operationColor = Color(0xFFE65100); // md_orange_900
  static const Color _jsColor = Color(0xFF039BE5); // md_light_blue_600

  // 正则模式（对应原项目 CodeViewExtensions.kt 中的 Pattern 定义）
  static final RegExp _legadoRegExp = RegExp(
    r'\|\||&&|%%|@js:|@Json:|@css:|@@|@XPath:',
  );
  static final RegExp _jsonRegExp = RegExp(r'"[A-Za-z0-9]*?"\:|"|\{|\}|\[|\]');
  static final RegExp _wrapRegExp = RegExp(r'\\n');
  static final RegExp _operationRegExp = RegExp(
    r':|==|>|<|!=|>=|<=|->|=|%|-|-=|%=|\+|\-|\-=|\+=|\^|\&|\|::|\?|\*',
  );
  static final RegExp _jsRegExp = RegExp(r'\bvar\b');

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final text = this.text;
    if (text.isEmpty) {
      return TextSpan(text: '', style: style);
    }

    // 对应原项目 CodeView.highlight: 文本过长（>1024）时不高亮
    if (text.length > 1024) {
      return TextSpan(text: text, style: style);
    }

    // 收集所有匹配项（对应原项目 CodeView.highlightSyntax）
    final matches = <_HighlightMatch>[];

    if (applyLegadoPattern) {
      for (final m in _legadoRegExp.allMatches(text)) {
        matches.add(_HighlightMatch(m.start, m.end, _legadoColor));
      }
    }
    if (applyJsonPattern) {
      for (final m in _jsonRegExp.allMatches(text)) {
        matches.add(_HighlightMatch(m.start, m.end, _jsonColor));
      }
    }
    if (applyJsPattern) {
      for (final m in _wrapRegExp.allMatches(text)) {
        matches.add(_HighlightMatch(m.start, m.end, _wrapColor));
      }
      for (final m in _operationRegExp.allMatches(text)) {
        matches.add(_HighlightMatch(m.start, m.end, _operationColor));
      }
      for (final m in _jsRegExp.allMatches(text)) {
        matches.add(_HighlightMatch(m.start, m.end, _jsColor));
      }
    }

    // 无匹配项时直接返回
    if (matches.isEmpty) {
      return TextSpan(text: text, style: style);
    }

    // 按起始位置排序
    matches.sort((a, b) => a.start.compareTo(b.start));

    // 移除重叠匹配（保留先出现的，对应原项目按顺序应用 span 的效果）
    final nonOverlapping = <_HighlightMatch>[];
    int lastEnd = 0;
    for (final match in matches) {
      if (match.start >= lastEnd) {
        nonOverlapping.add(match);
        lastEnd = match.end;
      }
    }

    // 构建 TextSpan 列表
    final children = <TextSpan>[];
    int currentPos = 0;
    for (final match in nonOverlapping) {
      if (match.start > currentPos) {
        children.add(
          TextSpan(text: text.substring(currentPos, match.start), style: style),
        );
      }
      children.add(
        TextSpan(
          text: text.substring(match.start, match.end),
          style: style?.copyWith(color: match.color),
        ),
      );
      currentPos = match.end;
    }
    if (currentPos < text.length) {
      children.add(TextSpan(text: text.substring(currentPos), style: style));
    }

    return TextSpan(children: children, style: style);
  }
}

/// 语法高亮匹配项
class _HighlightMatch {
  final int start;
  final int end;
  final Color color;

  _HighlightMatch(this.start, this.end, this.color);
}
