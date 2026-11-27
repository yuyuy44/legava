/// 书源脚本语法检查
///
/// 用 QuickJS 只做**解析**（把脚本包成函数表达式，不调用），
/// 解析失败时把引擎给出的行号/原因返回给编辑页。
library;

import 'dart:async';

import 'package:flutter_qjs_next/flutter_qjs.dart'; // JavascriptRuntime

import '../helpers/js_syntax_compat.dart';
import '../utils/js_engine/js_engine_manager.dart';

/// 一处语法问题
class JsSyntaxIssue {
  /// 出错行号（1 起）
  final int line;

  /// 引擎给出的原始错误文本
  final String message;

  const JsSyntaxIssue({required this.line, required this.message});

  /// 给用户看的一句话
  String get friendlyMessage {
    final text = message.trim();
    if (text.contains('SyntaxError')) {
      // 去掉 "SyntaxError: " 前缀，保留引擎补充的说明
      final idx = text.indexOf('SyntaxError');
      final detail = text.substring(idx + 'SyntaxError'.length).trim();
      final cleaned = detail.startsWith(':') ? detail.substring(1).trim() : detail;
      return cleaned.isEmpty ? '语法错误' : cleaned;
    }
    return text;
  }
}

/// 脚本语法检查器（单例引擎，避免每次检查都新建运行时）
class JsSyntaxChecker {
  static JsEngineManager? _manager;
  static JavascriptRuntime? _engine;
  static Future<void>? _starting;

  /// 超过这个长度不做检查：超大 jsLib 逐次解析会卡住编辑
  static const int maxCheckLength = 200 * 1024;

  static Future<void> _ensure() async {
    if (_engine != null) return;
    _starting ??= () async {
      _manager = JsEngineManager.createSync();
      _engine = _manager!.createEngine('syntax_check');
      _starting = null;
    }();
    await _starting;
  }

  /// 检查脚本语法；没有问题返回 null
  ///
  /// 不执行脚本：只把它包成 `(function(){ <code> })` 交给引擎解析。
  /// 包装前缀与代码第一行**同行**，这样报错行号与原文一致。
  static Future<JsSyntaxIssue?> check(String code) async {
    if (code.trim().isEmpty) return null;
    if (code.length > maxCheckLength) return null;
    try {
      await _ensure();
      final engine = _engine;
      if (engine == null) return null;
      // 与运行时一致：先归一化 Rhino 风格 `[a,b]=>`，避免 lint 误报。
      // 这里只补括号，不改变行数，报错行号仍与原文一致。
      final normalized = normalizeArrowParams(code);
      // 前缀与代码首行同行，报错行号才与原文一致
      final result = engine.evaluate('(function(){$normalized\n})');
      if (!result.isError) return null;
      final raw = result.stringResult;
      final m = RegExp(r':(\d+):(\d+)').firstMatch(raw);
      final line = m == null ? 1 : (int.tryParse(m.group(1)!) ?? 1);
      return JsSyntaxIssue(line: line < 1 ? 1 : line, message: raw);
    } catch (_) {
      // 检查失败不影响编辑（宁可漏报，不要误报）
      return null;
    }
  }

  /// 从字段值里提取需要检查的 JS 片段
  ///
  /// - `@js:` 开头 → 去掉前缀
  /// - `<js>...</js>` → 取中间
  /// - 其它（纯 CSS/JSON 规则）→ 不检查
  static String? extractJs(String value, {bool forceJs = false}) {
    final trimmed = value.trimLeft();
    if (trimmed.toLowerCase().startsWith('@js:')) {
      return trimmed.substring(4);
    }
    if (trimmed.toLowerCase().startsWith('<js>')) {
      final end = value.toLowerCase().lastIndexOf('</js>');
      if (end > 4) return value.substring(4, end);
      return value.substring(4);
    }
    if (forceJs) return value;
    return null;
  }

  /// 释放检查引擎（退出编辑页时调用）
  static Future<void> dispose() async {
    final manager = _manager;
    _manager = null;
    _engine = null;
    _starting = null;
    if (manager != null) {
      await manager.dispose();
    }
  }
}
