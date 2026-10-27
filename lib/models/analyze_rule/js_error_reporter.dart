/// JS 错误诊断（**可选增强层**，由 `AppConfig.jsErrorDetail` 控制，默认关闭）
///
/// 约定：
/// - 原项目 `AnalyzeRule.evalJS` 不写日志，异常直接抛给调用方；
///   本端 quickjs 把错误塞进结果对象、调用方返回 null，故保留了
///   一行「≡JS执行失败: <引擎原文>」来对齐可见性（见 `_logJsError`）。
/// - 本类只**额外**提供诊断信息（栈帧定位 / 缺函数判定 / 脚本片段），
///   由调用方在开关打开时单独输出一行，原逻辑与原文保持不动。
///
/// 需要它的原因：quickjs 的 `TypeError: not a function` 往往**不带函数名**，
/// 只凭这一行无法判断是「书源写错」还是「兼容层缺 Java 类」。
library;

/// JS 错误诊断
class JsErrorReporter {
  const JsErrorReporter._();

  /// 生成诊断文本；没有可补充的信息时返回 null
  ///
  /// [rawMessage] 引擎给出的原始错误（含调用栈）
  /// [script] 本次执行的规则脚本
  /// [jsLib] 源里的 jsLib（用于解析 `<eval>` 帧的行号 + 判定函数是否定义）
  static String? enhance(
    String rawMessage, {
    String? script,
    String? jsLib,
  }) {
    final buffer = StringBuffer();
    final frame = _parseFirstFrame(rawMessage);

    if (frame != null) {
      final text = frame.kind == 'eval' ? jsLib : script;
      final described = _describeFrame(frame, text);
      if (described != null) buffer.writeln(described);

      // 只在「调用了不存在的函数」时判定：这个函数到底有没有定义
      if (rawMessage.contains('not a function')) {
        final verdict = _verdict(frame, text, jsLib: jsLib, script: script);
        if (verdict != null) buffer.writeln(verdict);
      }
    }

    if (rawMessage.contains('not a function')) {
      buffer
        ..writeln('提示：JS 调用了不存在的函数。常见原因：')
        ..writeln('  1) 书源使用了本端尚未实现的 java.* / source.* / book.* 方法；')
        ..writeln('  2) 书源依赖 jsLib 里的函数，但 jsLib 为空或加载失败；')
        ..writeln('  3) 函数名拼写错误（如 getKey 写成 getkey）。');
    }

    final snippet = _snippet(script);
    if (snippet != null) {
      buffer.writeln('脚本: $snippet');
    }

    final text = buffer.toString().trimRight();
    return text.isEmpty ? null : text;
  }

  /// 判定出错行里「被调用的那个函数」是否在 jsLib / 规则里有定义
  static String? _verdict(
    _JsFrame frame,
    String? frameText, {
    String? jsLib,
    String? script,
  }) {
    if (frameText == null || frameText.isEmpty) return null;
    final lines = frameText.split(RegExp(r'\r?\n'));
    if (frame.line < 1 || frame.line > lines.length) return null;
    final code = lines[frame.line - 1];
    final callee = _calleeBefore(code, frame.column);
    if (callee == null) return null;

    for (final entry in {'jsLib': jsLib, '规则': script}.entries) {
      final source = entry.value;
      if (source == null || source.isEmpty) continue;
      final definitionLine = _findDefinitionLine(source, callee);
      if (definitionLine != null) {
        return '判定: $callee 在${entry.key}第 $definitionLine 行有定义'
            '（错误发生在它内部，或它依赖的东西缺失）';
      }
    }
    return '判定: jsLib / 规则里都找不到 $callee 的定义'
        '（可能依赖远程片段，或被条件分支跳过）';
  }

  /// 取 [column] 之前最后一个 `标识符(` 的标识符
  ///
  /// quickjs 的列号指向调用点内部的实参，所以往前找最近的函数名。
  static String? _calleeBefore(String code, int column) {
    final end = column.clamp(0, code.length);
    if (end <= 0) return null;
    final prefix = code.substring(0, end);
    final match = RegExp(r'([A-Za-z_$][\w$]*)\s*\([^()]*$').firstMatch(prefix);
    return match?.group(1);
  }

  /// 找函数/变量定义所在行号
  static int? _findDefinitionLine(String source, String name) {
    final pattern = RegExp(
      '(?:function\\s+$name\\b)|(?:(?:var|let|const)\\s+$name\\s*=)'
      '|(?:$name\\s*:\\s*function)',
    );
    final lines = source.split(RegExp(r'\r?\n'));
    for (var i = 0; i < lines.length; i++) {
      if (pattern.hasMatch(lines[i])) return i + 1;
    }
    return null;
  }

  /// 解析错误栈里第一帧
  ///
  /// 兼容两种写法：
  /// - `at HG_md5 (<eval>:41:98)`
  /// - `at <eval>:519:1`
  static _JsFrame? _parseFirstFrame(String message) {
    final regExp = RegExp(
      r'(?:at\s+([\w$./]+)\s+)?\(?<(eval|input)>:(\d+):(\d+)\)?',
    );
    final match = regExp.firstMatch(message);
    if (match == null) return null;
    final line = int.tryParse(match.group(3) ?? '');
    if (line == null) return null;
    return _JsFrame(
      functionName: match.group(1),
      kind: match.group(2) ?? 'input',
      line: line,
      column: int.tryParse(match.group(4) ?? '') ?? 0,
    );
  }

  /// 把栈帧描述成一行（带该行源码）
  static String? _describeFrame(_JsFrame frame, String? source) {
    final header =
        '位置: ${frame.functionName ?? '<anonymous>'} '
        '<${frame.kind}>:${frame.line}:${frame.column}';
    if (source == null || source.isEmpty) return header;

    final lines = source.split(RegExp(r'\r?\n'));
    if (frame.line < 1 || frame.line > lines.length) return header;

    final code = lines[frame.line - 1].trim();
    if (code.isEmpty) return header;
    final shown = code.length > 200 ? '${code.substring(0, 200)}…' : code;
    return '$header\n  → $shown';
  }

  /// 把脚本压成单行片段（最多 200 字符）
  static String? _snippet(String? script) {
    if (script == null) return null;
    final oneLine = script.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (oneLine.isEmpty) return null;
    return oneLine.length > 200 ? '${oneLine.substring(0, 200)}…' : oneLine;
  }
}

/// 栈帧
class _JsFrame {
  const _JsFrame({
    required this.functionName,
    required this.kind,
    required this.line,
    required this.column,
  });

  final String? functionName;

  /// `eval`（预编译/共享运行时，通常对应 jsLib）或 `input`（直接 eval 的脚本）
  final String kind;
  final int line;
  final int column;
}
