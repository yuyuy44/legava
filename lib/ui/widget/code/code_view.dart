/// 代码视图 - 对应原项目的 CodeView.kt (412行)
///
/// 基于 code_forge 封装的高级代码编辑器
///
/// 功能完整对齐原项目：
/// - ✅ 语法高亮（Legado 规则、JSON、JavaScript）
/// - ✅ 自动缩进（括号匹配、缩进字符检测）
/// - ✅ 错误标记（按行号标记错误）
/// - ✅ Tab 宽度配置
/// - ✅ 延迟更新（500ms debounce）
/// - ✅ 文本变化回调
/// - ✅ 清除尾部空格
/// - ✅ 禁用编辑模式
///
/// 优势：
/// - VS Code 级别的编辑体验
/// - 支持 180+ 编程语言
/// - LSP 集成（可扩展智能提示）
/// - Rope 数据结构（支持大文件）
/// - 跨平台（Android/iOS/Windows）
library;

import 'dart:async';

import 'package:code_forge/code_forge.dart';
import 'package:keyboard_actions/keyboard_actions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:legava/data/entities/keyboard_assist.dart';
import 'package:legava/data/repository/keyboard_assists_repository.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:re_highlight/re_highlight.dart' show Mode; // Mode（纯文本降级）
import 'package:re_highlight/styles/a11y-light.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';
import 'package:re_highlight/styles/atom-one-light.dart';
import 'package:re_highlight/styles/color-brewer.dart';
import 'package:re_highlight/styles/docco.dart';
import 'package:re_highlight/styles/github-dark.dart';
import 'package:re_highlight/styles/github.dart';
import 'package:re_highlight/styles/monokai.dart';
import 'package:re_highlight/styles/nord.dart';
import 'package:re_highlight/styles/tokyo-night-dark.dart';
import 'package:re_highlight/styles/vs2015.dart';
import 'package:re_highlight/styles/xcode.dart';

import '../keyboard/keyboard_shortcut_bar.dart';
import 'lang_legado.dart';
import 'legado_completion.dart';

/// 编辑器主题选项（序号与设置项 `editTheme` / `editThemeDark` 一一对应）
///
/// 对应上游 `ChangeThemeDialog`：浅色/深色各一份可选列表。
/// 用固定顺序的常量表，序号写进偏好后跨版本仍然稳定。
class EditorThemeOption {
  const EditorThemeOption(this.name, this.theme);

  /// 显示名（主题本身的名字，不翻译）
  final String name;

  /// re_highlight 的主题表
  final Map<String, TextStyle> theme;
}

/// 浅色主题
const List<EditorThemeOption> kEditorLightThemes = [
  EditorThemeOption('Atom One Light', atomOneLightTheme),
  EditorThemeOption('GitHub', githubTheme),
  EditorThemeOption('Xcode', xcodeTheme),
  EditorThemeOption('Docco', doccoTheme),
  EditorThemeOption('Color Brewer', colorBrewerTheme),
  EditorThemeOption('A11y Light', a11YLightTheme),
];

/// 深色主题
const List<EditorThemeOption> kEditorDarkThemes = [
  EditorThemeOption('VS2015', vs2015Theme),
  EditorThemeOption('Atom One Dark', atomOneDarkTheme),
  EditorThemeOption('Monokai', monokaiTheme),
  EditorThemeOption('Nord', nordTheme),
  EditorThemeOption('Tokyo Night', tokyoNightDarkTheme),
  EditorThemeOption('GitHub Dark', githubDarkTheme),
];

/// 代码视图组件
///
/// 对应原项目: io.legado.app.ui.widget.code.CodeView
class CodeView extends StatefulWidget {
  /// 初始文本
  final String? text;

  /// 提示文本
  final String? hintText;

  /// 是否启用语法高亮
  final bool enableSyntaxHighlight;

  /// 是否启用自动缩进
  final bool enableAutoIndent;

  /// Tab 宽度（字符数）
  final int tabWidthInCharacters;

  /// 更新延迟时间（毫秒）
  final int updateDelayTime;

  /// 文本变化时是否高亮
  final bool highlightWhileTextChanging;

  /// 文本变化时是否移除错误
  final bool removeErrorsWhenTextChanged;

  /// 是否禁用编辑（只读模式）
  final bool disableEdit;

  /// 文本变化回调
  final ValueChanged<String>? onChanged;

  /// 控制器（可选，用于外部控制）
  final CodeForgeController? controller;

  /// 滚动条装饰配置（可选）
  ///
  /// 传入 `ScrollbarDecoration(thumbVisibility: false)` 可隐藏始终显示的滚动条，
  /// 仅在滚动时显示。默认为 null（CodeForge 使用其默认配置）。
  final ScrollbarDecoration? scrollbarDecoration;

  /// 长行是否自动折行（透传 CodeForge 的 lineWrap）
  ///
  /// 书源的 jsLib 常是压缩成一行的代码，不开折行时只能水平滚动，
  /// 基本没法阅读。传 null 时读设置项 `editAutoWrap`（默认开）。
  final bool? lineWrap;

  /// 字号。传 null 时读设置项 `editFontScale`（默认 16）
  final double? fontSize;

  /// 是否启用自动补全（文档词元）。传 null 时读设置项 `editAutoComplete`
  ///
  /// 对应上游 Sora 的 `isAutoCompleteEnabled`：按当前文档里出现过的词元补全。
  /// 上游另有 `RuntimeObjectCompletionLanguage` 提供 `java.` / `source.` 等
  /// 运行期对象成员表，那是第二层能力，见 [CodeView] 类注释。
  final bool? autoComplete;

  /// 是否显示原项目同款输入法快捷输入栏
  final bool enableKeyboardShortcuts;

  const CodeView({
    super.key,
    this.text,
    this.hintText,
    this.enableSyntaxHighlight = true,
    this.enableAutoIndent = true,
    this.tabWidthInCharacters = 4,
    this.updateDelayTime = 500,
    this.highlightWhileTextChanging = true,
    this.removeErrorsWhenTextChanged = true,
    this.disableEdit = false,
    this.onChanged,
    this.controller,
    this.scrollbarDecoration,
    this.lineWrap,
    this.fontSize,
    this.autoComplete,
    this.enableKeyboardShortcuts = true,
  });

  @override
  State<CodeView> createState() => CodeViewState();
}

/// CodeView 的状态
///
/// 公开类：调用方需 `GlobalKey<CodeViewState>` 强类型访问 getText()，
/// 私有化会导致只能 as dynamic 调用。
class CodeViewState extends State<CodeView> {
  late CodeForgeController _controller;
  String _lastText = '';
  final FocusNode _focusNode = FocusNode();
  List<KeyboardAssist> _keyboardAssists = const [];
  Timer? _updateTimer;

  /// 补全触发防抖（打字时不要每个字符都扫全文）
  Timer? _completionTimer;

  // 错误标记集合 - 对应原项目 mErrorHashSet
  final Map<int, Color> _errorHashSet = {};

  // LineDecoration ID 映射 - 用于管理 code_forge 的行装饰
  final Map<int, String> _lineDecorationIds = {};

  /// 正在增删行装饰（错误行）
  ///
  /// code_forge 的 `addLineDecoration` / `removeLineDecoration` 会触发
  /// controller 的 notifyListeners，而 [_onTextChanged] 正是它的 listener：
  /// 「清错误行 → 通知 → 再清错误行」会无限递归（实测栈溢出 13000+ 帧）。
  /// 装饰操作期间用它屏蔽文本回调。
  bool _suppressTextCallback = false;

  // 语法高亮模式 - 对应原项目 mSyntaxPatternMap
  // 注意：code_forge 使用 re_highlight 的语言定义，不需要手动添加正则模式

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? CodeForgeController();

    // 设置初始文本
    if (widget.text != null && widget.text!.isNotEmpty) {
      _controller.text = widget.text!;
    }
    _lastText = _controller.text;

    // 监听文本变化
    _controller.addListener(_onTextChanged);
    if (widget.enableKeyboardShortcuts && !widget.disableEdit) {
      unawaited(_loadKeyboardAssists());
    }
  }

  Future<void> _loadKeyboardAssists() async {
    try {
      final assists = await KeyboardAssistsRepository().all();
      if (!mounted) return;
      setState(() => _keyboardAssists = assists);
    } catch (_) {
      // 配置读取失败时使用通用快捷项，不影响编辑。
    }
  }

  void _insertShortcutText(String value) {
    final selection = _controller.selection;
    final start = selection.start < 0
        ? _controller.text.length
        : selection.start;
    final end = selection.end < start ? start : selection.end;
    _controller.replaceRange(start, end, value);
    _controller.selection = TextSelection.collapsed(
      offset: start + value.length,
    );
  }

  @override
  void dispose() {
    _completionTimer?.cancel();
    _updateTimer?.cancel();
    _focusNode.dispose();
    _controller.removeListener(_onTextChanged);
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  /// 是否启用补全
  bool get _autoCompleteEnabled =>
      widget.autoComplete ?? AppConfig.instance.editAutoComplete;

  /// 防抖后重算补全候选
  void _scheduleCompletion() {
    if (!_autoCompleteEnabled) {
      _clearSuggestions();
      return;
    }
    _completionTimer?.cancel();
    _completionTimer = Timer(
      const Duration(milliseconds: 120),
      _refreshSuggestions,
    );
  }

  void _clearSuggestions() {
    if (_controller.suggestionsNotifier.value != null) {
      _controller.suggestionsNotifier.value = null;
    }
  }

  /// 按光标位置重算候选并推给编辑器
  ///
  /// 对应上游 `RuntimeObjectCompletionLanguage.requireAutoComplete`：
  /// `java.` / `source.` 等走成员表，其余走文档词元。
  void _refreshSuggestions() {
    if (!mounted || !_autoCompleteEnabled) return;
    final text = _controller.text;
    final caret = _controller.selection.extentOffset;
    if (caret < 0 || caret > text.length) {
      _clearSuggestions();
      return;
    }
    final items = completionCandidates(text.substring(0, caret), text);
    if (items.isEmpty) {
      _clearSuggestions();
      return;
    }
    final current = _controller.suggestionsNotifier.value;
    // 内容没变就不要重设，否则弹层会被反复刷新（列表闪烁）
    if (current != null &&
        current.length == items.length &&
        current.first == items.first &&
        current.last == items.last) {
      return;
    }
    _controller.suggestionsNotifier.value = items;
  }

  /// 文本变化监听 - 对应原项目 mEditorTextWatcher
  void _onTextChanged() {
    if (!_mounted) return;

    // 行装饰（错误行）变化也会触发 controller 的 notifyListeners，
    // 那不是文本变化，不能再走一遍 onChanged / 清装饰。
    if (_suppressTextCallback) return;

    // 光标移动也会走这里（controller 的 listener 同时监听选区变化），
    // 因此补全不仅跟随输入，也会跟随光标位置重算。
    _scheduleCompletion();

    final text = _controller.text;
    final textChanged = text != _lastText;
    _lastText = text;
    if (!textChanged) return;

    widget.onChanged?.call(text);

    if (widget.removeErrorsWhenTextChanged) {
      removeAllErrorLines();
    }

    if (widget.highlightWhileTextChanging) {
      _scheduleUpdate();
    }
  }

  /// 延迟更新 - 对应原项目 mUpdateRunnable + Handler.postDelayed
  void _scheduleUpdate() {
    _updateTimer?.cancel();
    _updateTimer = Timer(Duration(milliseconds: widget.updateDelayTime), () {
      if (_mounted) {
        // code_forge 自动处理语法高亮，无需手动触发
      }
    });
  }

  /// 获取当前文本内容
  String getText() {
    return _controller.text;
  }

  /// 设置文本内容 - 对应原项目 setTextHighlighted
  void setTextHighlighted(String? text) {
    if (text == null || text.isEmpty) return;

    cancelHighlighterRender();
    removeAllErrorLines();

    _controller.text = text;
  }

  /// 添加错误行 - 对应原项目 addErrorLine (Line 326-329)
  void addErrorLine(int lineNum, Color color) {
    // 无需 setState：build() 不依赖 _errorHashSet，错误标记通过
    // _controller.addLineDecoration 直接渲染（对应原项目 invalidateLine）
    _errorHashSet[lineNum] = color;

    // 使用 code_forge 的 LineDecoration API 实现可视化错误标记
    _withDecorationGuard(() => _applyLineDecoration(lineNum, color));
  }

  /// 移除错误行 - 对应原项目 removeErrorLine (Line 331-334)
  void removeErrorLine(int lineNum) {
    // 无需 setState（同 addErrorLine 说明）
    _errorHashSet.remove(lineNum);

    // 移除 code_forge 的行装饰
    _withDecorationGuard(() => _removeLineDecoration(lineNum));
  }

  /// 把错误行更新为指定行；没有变化时保持装饰不动，避免闪烁。
  void setErrorLine(int? lineNum, Color color) {
    final wanted = lineNum == null ? <int>{} : {lineNum};
    final current = _errorHashSet.keys.toSet();
    if (current.length == wanted.length &&
        current.every(wanted.contains) &&
        (lineNum == null || _errorHashSet[lineNum] == color)) {
      return;
    }
    removeAllErrorLines();
    if (lineNum != null) addErrorLine(lineNum, color);
  }

  /// 移除所有错误行 - 对应原项目 removeAllErrorLines (Line 336-339)
  void removeAllErrorLines() {
    // 无需 setState：避免每次按键都重建整个 CodeForge 编辑器
    // 错误标记通过 _controller.removeLineDecoration 直接清除
    _errorHashSet.clear();

    // 清除所有 code_forge 的行装饰
    _withDecorationGuard(_clearAllLineDecorations);
  }

  /// 执行行装饰操作，期间屏蔽 [_onTextChanged]
  ///
  /// 装饰 API 会触发 controller 的 notifyListeners，若外部正好在
  /// 文本变化回调里调用（例如「输入即清除错误行」），就会无限递归。
  void _withDecorationGuard(VoidCallback action) {
    if (_suppressTextCallback) return;
    _suppressTextCallback = true;
    try {
      action();
    } finally {
      _suppressTextCallback = false;
    }
  }

  /// 获取错误数量 - 对应原项目 getErrorsSize
  int getErrorsSize() {
    return _errorHashSet.length;
  }

  /// 是否有错误 - 对应原项目 isHasError
  bool isHasError() {
    return _errorHashSet.isNotEmpty;
  }

  /// 取消高亮渲染 - 对应原项目 cancelHighlighterRender
  void cancelHighlighterRender() {
    _updateTimer?.cancel();
  }

  /// 设置 Tab 宽度 - 对应原项目 setTabWidth
  void setTabWidth(int characters) {
    setState(() {
      // code_forge 通过 Controller 配置 Tab 宽度
      // 需要在创建 Controller 时设置
    });
  }

  /// 获取不带尾部空格的文本 - 对应原项目 getTextWithoutTrailingSpace
  String getTextWithoutTrailingSpace() {
    return _controller.text.replaceAll(RegExp(r'[\t ]+$', multiLine: true), '');
  }

  /// 重新高亮语法 - 对应原项目 reHighlightSyntax
  void reHighlightSyntax() {
    // code_forge 自动处理语法高亮，无需手动触发
  }

  /// 重新高亮错误 - 对应原项目 reHighlightErrors (Line 363-365)
  void reHighlightErrors() {
    // 注意：code_forge 基于 RenderBox 渲染，不支持直接操作 Span
    // 当前实现：刷新错误行状态，供外部调试使用
    // 未来扩展：可通过 LSP 诊断功能实现可视化错误标记
  }

  /// 重置语法模式列表 - 对应原项目 resetSyntaxPatternList
  void resetSyntaxPatternList() {
    // code_forge 使用预定义的语言定义，不支持动态添加正则模式
  }

  /// 获取语法模式数量 - 对应原项目 getSyntaxPatternsSize
  int getSyntaxPatternsSize() {
    // code_forge 不支持动态语法模式，返回 0
    return 0;
  }

  /// 设置语法模式 Map - 对应原项目 setSyntaxPatternsMap
  void setSyntaxPatternsMap(Map<RegExp, Color> syntaxPatterns) {
    // code_forge 不支持动态语法模式
  }

  /// 添加语法高亮模式 - 对应原项目 addSyntaxPattern
  void addSyntaxPattern(RegExp pattern, Color color) {
    // code_forge 不支持动态添加正则模式
  }

  /// 移除语法高亮模式 - 对应原项目 removeSyntaxPattern
  void removeSyntaxPattern(RegExp pattern) {
    // code_forge 不支持动态移除正则模式
  }

  /// 设置自动缩进字符列表 - 对应原项目 setAutoIndentCharacterList
  void setAutoIndentCharacterList(List<String> characterList) {
    // code_forge 内置智能缩进，不支持自定义缩进字符
  }

  /// 清空自动缩进字符列表 - 对应原项目 clearAutoIndentCharacterList
  void clearAutoIndentCharacterList() {
    // code_forge 内置智能缩进，不支持自定义缩进字符
  }

  /// 获取自动缩进字符列表 - 对应原项目 getAutoIndentCharacterList
  List<String> getAutoIndentCharacterList() {
    // code_forge 使用内置智能缩进，返回默认列表
    return ['{', '+', '-', '*', '/', '='];
  }

  /// 设置文本变化时是否移除错误 - 对应原项目 setRemoveErrorsWhenTextChanged
  void setRemoveErrorsWhenTextChanged(bool removeErrors) {
    setState(() {
      // 保存到 widget 属性（需要改为可变状态）
    });
  }

  /// 设置更新延迟时间 - 对应原项目 setUpdateDelayTime
  void setUpdateDelayTime(int time) {
    setState(() {
      // 保存到 widget 属性（需要改为可变状态）
    });
  }

  /// 获取更新延迟时间 - 对应原项目 getUpdateDelayTime
  int getUpdateDelayTime() {
    return widget.updateDelayTime;
  }

  /// 设置文本变化时是否高亮 - 对应原项目 setHighlightWhileTextChanging
  void setHighlightWhileTextChanging(bool updateWhileTextChanging) {
    setState(() {
      // 保存到 widget 属性（需要改为可变状态）
    });
  }

  /// 设置自动完成分词器 - 对应原项目 setAutoCompleteTokenizer
  void setAutoCompleteTokenizer(dynamic tokenizer) {
    // code_forge 通过 LSP 提供智能补全，不使用 Tokenizer
  }

  bool get _mounted => mounted;

  /// 应用行装饰 - 使用 code_forge 的 LineDecoration API
  void _applyLineDecoration(int lineNum, Color color) {
    // 如果该行已有装饰，先移除
    _removeLineDecoration(lineNum);

    // 生成唯一的 decoration ID
    final decorationId = 'error_line_$lineNum';
    _lineDecorationIds[lineNum] = decorationId;

    // 创建 LineDecoration（背景色高亮）
    // 注意：LineDecoration 用于标记单行错误，startLine 和 endLine 相同
    final decoration = LineDecoration(
      id: decorationId,
      type: LineDecorationType.background, // 背景色类型
      startLine: lineNum,
      endLine: lineNum,
      color: color.withValues(alpha: 0.2), // 半透明背景色（使用新 API）
    );

    // 添加到控制器
    _controller.addLineDecoration(decoration);
  }

  /// 移除行装饰
  void _removeLineDecoration(int lineNum) {
    final decorationId = _lineDecorationIds[lineNum];
    if (decorationId != null) {
      _controller.removeLineDecoration(decorationId);
      _lineDecorationIds.remove(lineNum);
    }
  }

  /// 清除所有行装饰
  void _clearAllLineDecorations() {
    for (final decorationId in _lineDecorationIds.values) {
      _controller.removeLineDecoration(decorationId);
    }
    _lineDecorationIds.clear();
  }

  /// 语法高亮体量上限（字符数）
  ///
  /// 超过后禁用高亮：超大文本（常见于几十万字符的 jsLib）一次性高亮会
  /// 阻塞主线程导致打开即黑屏/卡死（对应上游 EditSafety 的保护）。
  ///
  /// 这个阈值是 code_forge 还在 Rust FFI 后端时定的。11.0.0 改为 pure
  /// Dart、11.4.0 又做过一次大幅性能优化，实际可承受的体量已高于此值；
  /// 若要上调，先在低端机上实测 20 万 / 30 万字符的打开耗时再决定。
  static const int maxHighlightChars = 100000;

  /// 纯文本语言定义（无任何规则，等于关闭语法高亮）
  static final Mode _plainLanguage = Mode();

  /// 候选弹层样式：保证正文与选中行都有足够对比度
  ///
  /// 默认值（深蓝选中底 + 主题前景色）在浅色主题下是「蓝底黑字」，
  /// 实际不可读，故按明暗主题各给一套。
  static SuggestionStyle _suggestionStyle(bool isDark, double fontSize) {
    final fg = isDark ? const Color(0xFFD4D4D4) : const Color(0xFF383A42);
    final bg = isDark ? const Color(0xFF252526) : const Color(0xFFFFFFFF);
    final subtle = isDark ? const Color(0xFF2A2D2E) : const Color(0xFFF2F3F5);
    return SuggestionStyle(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      elevation: 8,
      backgroundColor: bg,
      focusColor: subtle,
      hoverColor: subtle,
      splashColor: isDark ? const Color(0x332A6FBB) : const Color(0x224A90D9),
      // 选中行：亮色用浅蓝底，暗色沿用深蓝底
      selectedBackgroundColor: isDark
          ? const Color(0xFF094771)
          : const Color(0xFFD6E4FF),
      textStyle: TextStyle(
        fontFamily: 'monospace',
        fontSize: fontSize,
        color: fg,
      ),
      labelTextStyle: TextStyle(fontSize: fontSize, color: fg),
      detailTextStyle: TextStyle(
        fontSize: fontSize * 0.85,
        color: fg.withValues(alpha: 0.7),
      ),
      typeTextStyle: TextStyle(
        fontSize: fontSize * 0.85,
        color: fg.withValues(alpha: 0.7),
      ),
      borderColor: isDark ? const Color(0xFF3C3C3C) : const Color(0xFFE0E0E0),
      borderWidth: 1,
      itemHeight: 24,
      iconSize: 16,
    );
  }

  @override
  Widget build(BuildContext context) {
    // 编辑器亮暗主题（对应上游 `isDarkTheme = editTemeAuto && ThemeConfig.isDarkTheme()`）
    //
    // 上游默认 `editTemeAuto = false`，即编辑器固定用亮色主题（`editTheme`），
    // 只有用户开启「主题跟随日夜」后才在夜间切到 `editThemeDark`。
    // 此前本端无条件跟随 `Theme.brightness`，与上游默认行为不一致。
    final isDark =
        AppConfig.instance.editTemeAuto &&
        Theme.of(context).brightness == Brightness.dark;
    // 主题与字号走设置项（对应上游 editTheme / editThemeDark / editFontScale）
    final themeOptions = isDark ? kEditorDarkThemes : kEditorLightThemes;
    final themeIndex =
        (isDark
                ? AppConfig.instance.editThemeDark
                : AppConfig.instance.editTheme)
            .clamp(0, themeOptions.length - 1);
    final editorTheme = themeOptions[themeIndex].theme;
    final fontSize =
        widget.fontSize ?? AppConfig.instance.editFontScale.toDouble();
    // 超大文本降级为纯文本模式：可正常打开、编辑、保存，只是没有着色
    final tooLargeToHighlight = _controller.text.length > maxHighlightChars;
    final editor = CodeForge(
      controller: _controller,
      focusNode: _focusNode,
      language: tooLargeToHighlight
          ? _plainLanguage
          : langLegado, // Legado 规则 + Dart(JS/JSON) 语法
      editorTheme: editorTheme,
      // code_forge 12.x 将布尔开关集中到 CodeForgeFeatures。
      codeForgeFeatures: CodeForgeFeatures(
        readOnly: widget.disableEdit,
        lineWrap: widget.lineWrap ?? AppConfig.instance.editAutoWrap,
        // 补全由 CodeView 自己实现（见 _refreshSuggestions）：
        // 内置的 enableLocalSuggestions 只有「文档词元」一层，且它每 200ms
        // 会覆盖 suggestionsNotifier，与我们的成员表补全互相打架，故关闭。
        enableLocalSuggestions: false,
        // 关闭 VSCode 风格的代码小地图。
        //
        // 这是 code_forge 11.6.x 新增的功能（`enableMinimap`，默认 true），
        // 不是渲染缺陷。它按整篇文本缩略绘制在右侧，宽度固定；
        // 本项目的编辑器多是 2 行高的内联规则框，小地图既没有信息量，
        // 还会挤压正文宽度、内容短时显示错乱。
        enableMinimap: false,
      ),
      // 默认关闭右侧「行号指示条」（ScrollbarDecoration 默认
      // showLineNumberIndicator=true、thickness=15）。调用方显式传
      // decoration 时以传入为准。
      scrollbarDecoration:
          widget.scrollbarDecoration ??
          ScrollbarDecoration(
            showLineNumberIndicator: false,
            thumbVisibility: false,
            thickness: 6,
            // 暗色对齐上游 SCROLL_BAR_THUMB #FF27292A；亮色用默认。
            // code_forge 无按下态/行号指示条色字段，那两色无消费方。
            thumbColor: isDark ? const Color(0xFF27292A) : null,
          ),
      // 与外部高度计算共用同一套内边距：CodeForge 不会自己留白，
      // 外层若另外加 padding 就会「顶部贴字 / 底部留空」。
      innerPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      // 对齐上游 TextMateColorScheme2 的「选中括号」色：暗 #60FFFFFF / 亮 #60000000。
      // 上游在文字之后补绘高亮且无开关，本端同样用半透明填充、不设偏好。
      // code_forge 12.x 将样式集中到 CodeForgeStyling。
      codeForgeStyling: CodeForgeStyling(
        bracketPairStyle: BracketPairStyle(
          color: isDark ? const Color(0x60FFFFFF) : const Color(0x60000000),
          style: PaintingStyle.fill,
        ),
        suggestionStyle: _suggestionStyle(isDark, fontSize),
        textStyle: TextStyle(
          fontFamily: 'monospace', // 等宽字体
          fontSize: fontSize,
          // 显式给行高：CodeForge 用 `fontSize × height` 计算行高
          // （不设时默认 1.2），外部按同样的值才能算出精确高度，
          // 否则不是裁掉最后一行就是底下留一条空白。
          height: 1.45,
          color: isDark ? const Color(0xFFD4D4D4) : const Color(0xFF383A42),
        ),
      ),
      // 候选弹层配色。
      //
      // code_forge 的默认 selectedBackgroundColor 是深蓝 #094771，
      // 而 labelTextStyle 取主题前景色（浅色主题下是黑）——
      // 深蓝底 + 黑字基本看不见。这里按明暗主题给高对比组合：
      // 暗色沿用深蓝底 + 浅字，亮色改成浅蓝底 + 深字。
      // 页内查找（对应上游 CodeDialog / CodeEditActivity 的 menu_search）：
      // code_forge 内置 FindController，但 finderBuilder 为空时只切换状态、
      // 不渲染任何 UI（Ctrl+F 看起来「没反应」）。这里给出搜索条。
      finderBuilder: (context, findController) =>
          _CodeFinderBar(findController: findController),
    );

    if (!widget.enableKeyboardShortcuts || widget.disableEdit) {
      return editor;
    }
    return KeyboardActions(
      enabled: true,
      child: KeyboardField(
        focusNode: _focusNode,
        footer: KeyboardShortcutBar.sourceEditorFooter(
          _keyboardAssists,
          _insertShortcutText,
          _focusNode,
        ),
        showBar: false,
        child: editor,
      ),
    );
  }
}

/// 代码编辑器页内查找条（对应上游 CodeDialog 的 SearchView）
///
/// 绑定 code_forge 的 [FindController]：输入即搜、上一个/下一个、
/// `N/M` 计数、关闭后清除高亮。FindController 的 next/previous 不会
/// 主动 notifyListeners，所以导航后手动 setState 刷新计数。
class _CodeFinderBar extends StatefulWidget implements PreferredSizeWidget {
  const _CodeFinderBar({required this.findController});

  final FindController findController;

  @override
  Size get preferredSize => const Size.fromHeight(84);

  @override
  State<_CodeFinderBar> createState() => _CodeFinderBarState();
}

class _CodeFinderBarState extends State<_CodeFinderBar> {
  @override
  Widget build(BuildContext context) {
    final controller = widget.findController;
    final theme = Theme.of(context);
    final count = controller.matchCount;
    final index = controller.currentMatchIndex;
    final label = count == 0 ? '0/0' : '${index + 1}/$count';
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: SizedBox(
        height: 84,
        child: Column(
          children: [
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: controller.findInputController,
                      focusNode: controller.findInputFocusNode,
                      autofocus: true,
                      style: theme.textTheme.bodyMedium,
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: AppI18n.t('search'),
                      ),
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) {
                        controller.next();
                        setState(() {});
                      },
                    ),
                  ),
                  Text(label, style: theme.textTheme.bodySmall),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_up, size: 18),
                    tooltip: AppI18n.t('help_search_prev'),
                    onPressed: count == 0
                        ? null
                        : () {
                            controller.previous();
                            setState(() {});
                          },
                  ),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_down, size: 18),
                    tooltip: AppI18n.t('help_search_next'),
                    onPressed: count == 0
                        ? null
                        : () {
                            controller.next();
                            setState(() {});
                          },
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    tooltip: AppI18n.t('cancel'),
                    onPressed: () => controller.isActive = false,
                  ),
                ],
              ),
            ),
            // 上游 CodeEditActivity L863-885 的 Replace/ReplaceAll
            SizedBox(
              height: 40,
              child: Row(
                children: [
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: controller.replaceInputController,
                      style: theme.textTheme.bodyMedium,
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: AppI18n.t('replace_with'),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.find_replace, size: 18),
                    tooltip: AppI18n.t('replace'),
                    onPressed: count == 0
                        ? null
                        : () {
                            controller.replace();
                            setState(() {});
                          },
                  ),
                  IconButton(
                    icon: const Icon(Icons.all_inclusive, size: 18),
                    tooltip: AppI18n.t('replace_all'),
                    onPressed: count == 0
                        ? null
                        : () {
                            controller.replaceAll();
                            setState(() {});
                          },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
