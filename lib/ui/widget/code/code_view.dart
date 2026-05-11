/// 代码视图 - 对应原项目的 CodeView.kt (412行)
///
/// 功能：
/// - 代码编辑器（支持语法高亮）
/// - 自动缩进
/// - 错误标记
/// - Tab 处理
/// - 自动完成
/// - 延迟更新
///
/// 注意：由于 Flutter TextField 不支持 SpannableString，
/// 真正的语法高亮需要使用 CustomPainter 或 RichText 实现。
/// 当前版本提供完整的 API 接口，渲染逻辑标记为 TODO。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'keyword_tokenizer.dart';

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

  /// 文本变化回调
  final ValueChanged<String>? onChanged;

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
    this.onChanged,
  });

  @override
  State<CodeView> createState() => _CodeViewState();
}

class _CodeViewState extends State<CodeView> {
  late TextEditingController _controller;
  final KeywordTokenizer _tokenizer = KeywordTokenizer();

  // 对应原项目的字段
  final int _tabWidth = 0;
  int _tabWidthInCharacters = 0;
  int _updateDelayTime = 500;
  bool _modified = true;
  bool _highlightWhileTextChanging = true;
  bool _hasErrors = false;
  bool _removeErrorsWhenTextChanged = true;
  Timer? _updateTimer;

  // 语法高亮相关 - 对应 mSyntaxPatternMap
  final Map<RegExp, Color> _syntaxPatternMap = {};

  // 错误标记相关 - 对应 mErrorHashSet (SortedMap<Int, Int>)
  final Map<int, Color> _errorHashSet = {};

  // 自动缩进字符列表 - 对应 mIndentCharacterList
  List<String> _indentCharacterList = ['{', '+', '-', '*', '/', '='];

  // 正则表达式 - 对应 PATTERN_LINE 和 PATTERN_TRAILING_WHITE_SPACE
  static final RegExp _patternLine = RegExp(r'(^.+$)+', multiLine: true);
  static final RegExp _patternTrailingWhiteSpace = RegExp(
    r'[\t ]+$',
    multiLine: true,
  );

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.text);
    _tabWidthInCharacters = widget.tabWidthInCharacters;
    _updateDelayTime = widget.updateDelayTime;
    _highlightWhileTextChanging = widget.highlightWhileTextChanging;
    _removeErrorsWhenTextChanged = widget.removeErrorsWhenTextChanged;

    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  /// 文本变化监听 - 对应 mEditorTextWatcher
  void _onTextChanged() {
    if (!_modified) return;

    widget.onChanged?.call(_controller.text);

    if (_removeErrorsWhenTextChanged) {
      removeAllErrorLines();
    }

    if (_highlightWhileTextChanging && _syntaxPatternMap.isNotEmpty) {
      _convertTabs(_controller.text);
      _scheduleUpdate();
    }
  }

  /// 延迟更新 - 对应 mUpdateRunnable + Handler.postDelayed
  void _scheduleUpdate() {
    _updateTimer?.cancel();
    _updateTimer = Timer(Duration(milliseconds: _updateDelayTime), () {
      if (mounted) {
        _highlightWithoutChange(_controller.text);
      }
    });
  }

  /// 添加语法高亮模式 - 对应 addSyntaxPattern
  void addSyntaxPattern(RegExp pattern, Color color) {
    setState(() {
      _syntaxPatternMap[pattern] = color;
    });
    if (mounted) {
      _highlightSyntax(_controller.text);
    }
  }

  /// 移除语法高亮模式 - 对应 removeSyntaxPattern
  void removeSyntaxPattern(RegExp pattern) {
    setState(() {
      _syntaxPatternMap.remove(pattern);
    });
  }

  /// 获取语法模式数量 - 对应 getSyntaxPatternsSize
  int getSyntaxPatternsSize() {
    return _syntaxPatternMap.length;
  }

  /// 重置语法模式列表 - 对应 resetSyntaxPatternList
  void resetSyntaxPatternList() {
    setState(() {
      _syntaxPatternMap.clear();
    });
  }

  /// 设置语法模式 Map - 对应 setSyntaxPatternsMap
  void setSyntaxPatternsMap(Map<RegExp, Color> syntaxPatterns) {
    setState(() {
      _syntaxPatternMap.clear();
      _syntaxPatternMap.addAll(syntaxPatterns);
    });
  }

  /// 添加 Legado 语法高亮模式
  void addLegadoPattern() {
    addSyntaxPattern(
      RegExp(r'\|\||&&|%%|@js:|@Json:|@css:|@@|@XPath:'),
      const Color(0xFFE65100),
    );
  }

  /// 添加 JSON 语法高亮模式
  void addJsonPattern() {
    addSyntaxPattern(
      RegExp(r'"[A-Za-z0-9]*?"\:|"|\{|\}|\[|\]'),
      const Color(0xFF0D47A1),
    );
  }

  /// 添加 JavaScript 语法高亮模式
  void addJsPattern() {
    addSyntaxPattern(RegExp(r'\\n'), const Color(0xFF78909C));
    addSyntaxPattern(
      RegExp(
        r':|==|>|<|!=|>=|<=|->|=|%|-|-=|%=|\+|\-|\-=|\+=|\^|\&|\|::|\?|\*',
      ),
      const Color(0xFFE65100),
    );
    addSyntaxPattern(RegExp(r'var'), const Color(0xFF0288D1));
  }

  /// 重新高亮语法 - 对应 reHighlightSyntax
  void reHighlightSyntax() {
    _highlightSyntax(_controller.text);
  }

  /// 添加错误行 - 对应 addErrorLine
  void addErrorLine(int lineNum, Color color) {
    setState(() {
      _errorHashSet[lineNum] = color;
      _hasErrors = true;
    });
  }

  /// 移除错误行 - 对应 removeErrorLine
  void removeErrorLine(int lineNum) {
    setState(() {
      _errorHashSet.remove(lineNum);
      _hasErrors = _errorHashSet.isNotEmpty;
    });
  }

  /// 移除所有错误行 - 对应 removeAllErrorLines
  void removeAllErrorLines() {
    setState(() {
      _errorHashSet.clear();
      _hasErrors = false;
    });
  }

  /// 获取错误数量 - 对应 getErrorsSize
  int getErrorsSize() {
    return _errorHashSet.length;
  }

  /// 重新高亮错误 - 对应 reHighlightErrors
  void reHighlightErrors() {
    _highlightErrorLines(_controller.text);
  }

  /// 是否有错误 - 对应 isHasError
  bool isHasError() {
    return _hasErrors;
  }

  /// 设置自动缩进字符列表 - 对应 setAutoIndentCharacterList
  void setAutoIndentCharacterList(List<String> characterList) {
    setState(() {
      _indentCharacterList = characterList;
    });
  }

  /// 清空自动缩进字符列表 - 对应 clearAutoIndentCharacterList
  void clearAutoIndentCharacterList() {
    setState(() {
      _indentCharacterList.clear();
    });
  }

  /// 获取自动缩进字符列表 - 对应 getAutoIndentCharacterList
  List<String> getAutoIndentCharacterList() {
    return _indentCharacterList;
  }

  /// 设置 Tab 宽度 - 对应 setTabWidth
  void setTabWidth(int characters) {
    if (_tabWidthInCharacters == characters) return;
    setState(() {
      _tabWidthInCharacters = characters;
      // TODO: 计算实际的 Tab 像素宽度
      // _tabWidth = (paint.measureText("m") * characters).roundToInt()
    });
  }

  /// 设置自动完成分词器 - 对应 setAutoCompleteTokenizer
  void setAutoCompleteTokenizer(KeywordTokenizer? tokenizer) {
    // TODO: Flutter TextField 不直接支持 Tokenizer
    // 需要自定义自动完成逻辑
  }

  /// 设置文本变化时是否移除错误 - 对应 setRemoveErrorsWhenTextChanged
  void setRemoveErrorsWhenTextChanged(bool removeErrors) {
    setState(() {
      _removeErrorsWhenTextChanged = removeErrors;
    });
  }

  /// 取消高亮渲染 - 对应 cancelHighlighterRender
  void cancelHighlighterRender() {
    _updateTimer?.cancel();
  }

  /// 设置更新延迟时间 - 对应 setUpdateDelayTime
  void setUpdateDelayTime(int time) {
    setState(() {
      _updateDelayTime = time;
    });
  }

  /// 获取更新延迟时间 - 对应 getUpdateDelayTime
  int getUpdateDelayTime() {
    return _updateDelayTime;
  }

  /// 设置文本变化时是否高亮 - 对应 setHighlightWhileTextChanging
  void setHighlightWhileTextChanging(bool updateWhileTextChanging) {
    setState(() {
      _highlightWhileTextChanging = updateWhileTextChanging;
    });
  }

  /// 获取不带尾部空格的文本 - 对应 getTextWithoutTrailingSpace
  String getTextWithoutTrailingSpace() {
    return _controller.text.replaceAll(_patternTrailingWhiteSpace, '');
  }

  /// 获取当前文本内容
  String getText() {
    return _controller.text;
  }

  /// 设置高亮文本 - 对应 setTextHighlighted
  void setTextHighlighted(String? text) {
    if (text == null || text.isEmpty) return;

    cancelHighlighterRender();
    removeAllErrorLines();

    _modified = false;
    _controller.text = text;
    _highlight(_controller.text);
    _modified = true;
  }

  /// 语法高亮 - 对应 highlightSyntax
  void _highlightSyntax(String text) {
    if (_syntaxPatternMap.isEmpty) return;

    // TODO: 实现真正的语法高亮
    // 原项目使用 ForegroundColorSpan，Flutter 需要使用 RichText 或 CustomPainter
    debugPrint('语法高亮: ${_syntaxPatternMap.length} 个模式');
  }

  /// 错误行高亮 - 对应 highlightErrorLines
  void _highlightErrorLines(String text) {
    if (_errorHashSet.isEmpty) return;

    final maxErrorLineValue = _errorHashSet.keys.reduce(
      (a, b) => a > b ? a : b,
    );
    var lineNumber = 0;

    final matches = _patternLine.allMatches(text);
    for (final match in matches) {
      if (_errorHashSet.containsKey(lineNumber)) {
        final color = _errorHashSet[lineNumber]!;
        // TODO: 应用背景色高亮
        debugPrint('错误行 $lineNumber: ${match.group(0)}');
      }
      lineNumber++;
      if (lineNumber > maxErrorLineValue) break;
    }
  }

  /// 清除所有 Span - 对应 clearSpans
  void _clearSpans(String text) {
    // TODO: Flutter 不使用 Span，这里标记为无操作
  }

  /// 高亮 - 对应 highlight
  String _highlight(String text) {
    if (text.isEmpty || text.length > 1024) {
      return text;
    }

    try {
      _clearSpans(text);
      _highlightErrorLines(text);
      _highlightSyntax(text);
    } catch (e) {
      debugPrint('高亮失败: $e');
    }

    return text;
  }

  /// 高亮但不改变状态 - 对应 highlightWithoutChange
  void _highlightWithoutChange(String text) {
    _modified = false;
    _highlight(text);
    _modified = true;
  }

  /// 转换 Tab - 对应 convertTabs
  void _convertTabs(String text) {
    if (_tabWidth < 1) return;

    // TODO: 实现 Tab 转换逻辑
    // 原项目使用 TabWidthSpan，Flutter 需要自定义渲染
  }

  /// 自动缩进 - 对应 autoIndent
  String _autoIndent(String source, String dest, int dStart, int dEnd) {
    var indent = '';
    var iStart = dStart - 1;
    var dataBefore = false;
    var pt = 0;

    while (iStart > -1) {
      final c = dest[iStart];
      if (c == '\n') break;

      if (c != ' ' && c != '\t') {
        if (!dataBefore) {
          if (_indentCharacterList.contains(c)) pt--;
          dataBefore = true;
        }
        if (c == '(') {
          pt--;
        } else if (c == ')') {
          pt++;
        }
      }
      iStart--;
    }

    if (iStart > -1) {
      final charAtCursor = dest[dStart];
      var iEnd = iStart + 1;

      while (iEnd < dEnd) {
        final c = dest[iEnd];
        if (charAtCursor != '\n' &&
            c == '/' &&
            iEnd + 1 < dEnd &&
            dest[iEnd] == c) {
          iEnd += 2;
          break;
        }
        if (c != ' ' && c != '\t') {
          break;
        }
        iEnd++;
      }
      indent += dest.substring(iStart, iEnd);
    }

    if (pt < 0) {
      indent += '\t';
    }

    return source + indent;
  }

  @override
  Widget build(BuildContext context) {
    // TODO: 实现完整的代码编辑器
    // 需要使用 CustomPainter 或 RichText 来实现：
    // 1. 语法高亮（ForegroundColorSpan）
    // 2. 错误标记（BackgroundColorSpan）
    // 3. Tab 宽度控制（TabWidthSpan）
    // 4. 自动完成下拉框
    // 5. 自定义滚动

    return TextField(
      controller: _controller,
      maxLines: null, // 无限行
      expands: false,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      decoration: InputDecoration(
        hintText: widget.hintText,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.all(8),
      ),
      style: const TextStyle(
        fontFamily: 'monospace', // 等宽字体
        fontSize: 14,
      ),
    );
  }
}
