/// 登录 UI v2 工具类 - 对应原项目 model/login/LoginUiV2.kt
///
/// 解析登录 UI v2 格式的渲染结果和动作结果。
/// v2 格式标志：loginUi 字段以 `{` 开头且包含 `"version":2`。
library;

import 'dart:convert';

import 'package:legava/data/entities/rule/row_ui.dart';

/// 登录 UI v2 工具类
class LoginUiV2 {
  LoginUiV2._();

  /// 判断登录 UI 是否为 v2 格式
  ///
  /// [loginUi] 登录 UI JSON 字符串
  /// 返回：是否为 v2 格式
  static bool isV2(String? loginUi) {
    final text = loginUi?.trim() ?? '';
    if (!text.startsWith('{')) return false;
    try {
      final obj = jsonDecode(text);
      if (obj is! Map<String, dynamic>) return false;
      return obj['version'] == 2;
    } catch (_) {
      return false;
    }
  }

  /// 解析渲染结果 JSON 为 RowUi 列表
  ///
  /// [json] 渲染脚本返回的 JSON 字符串
  /// 返回：RowUi 列表，解析失败返回 null
  static List<RowUi>? parseRender(String? json) {
    if (json == null || json.isEmpty) return null;
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) return null;
      final rowsJson = decoded['rows'];
      if (rowsJson == null || rowsJson is! List) return null;
      final rows = <RowUi>[];
      for (final item in rowsJson) {
        if (item is! Map<String, dynamic>) continue;
        try {
          final row = RowUi.fromJson(item);
          rows.add(row);
        } catch (_) {
          return null;
        }
      }
      if (rows.isEmpty || rows.any((r) => !_isValid(r))) return null;
      // 检查 key 和 action 的唯一性
      final keys = <String>[];
      final actions = <String>[];
      for (final row in rows) {
        if (row.type == RowUiType.text ||
            row.type == RowUiType.password ||
            row.type == RowUiType.select ||
            row.type == RowUiType.toggle) {
          if (row.key != null && row.key!.isNotEmpty) {
            keys.add(row.key!);
          }
        }
        if (row.type == RowUiType.button ||
            (row.type == RowUiType.toggle && row.action != null)) {
          if (row.action != null && row.action!.isNotEmpty) {
            actions.add(row.action!);
          }
        }
      }
      if (keys.toSet().length != keys.length ||
          actions.toSet().length != actions.length) {
        return null;
      }
      return rows;
    } catch (_) {
      return null;
    }
  }

  /// RowUi 有效性校验
  static bool _isValid(RowUi row) {
    if (row.name.isEmpty) return false;
    if (row.countdown != null && row.countdown! < 0) return false;
    switch (row.type) {
      case RowUiType.text:
      case RowUiType.password:
        return row.key != null && row.key!.isNotEmpty;
      case RowUiType.label:
        return true;
      case RowUiType.select:
        return row.key != null &&
            row.key!.isNotEmpty &&
            row.options != null &&
            row.options!.isNotEmpty;
      case RowUiType.toggle:
        return row.key != null &&
            row.key!.isNotEmpty &&
            (row.value == null ||
                row.value == 'true' ||
                row.value == 'false') &&
            (row.action == null || row.action!.isNotEmpty);
      case RowUiType.button:
        return row.action != null && row.action!.isNotEmpty;
      default:
        return false;
    }
  }

  /// 解析字段值（优先级：renderValue > sessionInput > stored）
  ///
  /// 对应原项目: `fun resolveFieldValue(renderValue, sessionInput, stored)`
  static String? resolveFieldValue(
    String? renderValue,
    String? sessionInput,
    String? stored,
  ) {
    return renderValue ?? sessionInput ?? stored;
  }

  /// 已知动作结果命令键
  static const Set<String> _knownCommands = {
    'state',
    'error',
    'login',
    'close',
  };
}

/// 动作结果（对应原项目 LoginUiV2.ActionResult）
class LoginUiV2ActionResult {
  /// 下一状态 JSON 字符串
  final String? stateJson;

  /// 字段错误映射
  final Map<String, String>? error;

  /// 登录信息 JSON 字符串
  final String? loginJson;

  /// 是否关闭对话框
  final bool close;

  /// 未知命令键
  final List<String> unknownKeys;

  /// 格式是否畸形
  final bool malformed;

  const LoginUiV2ActionResult({
    this.stateJson,
    this.error,
    this.loginJson,
    this.close = false,
    this.unknownKeys = const [],
    this.malformed = false,
  });
}

/// 解析动作结果 JSON
///
/// [json] 动作脚本返回的 JSON 字符串
/// 返回：LoginUiV2ActionResult
LoginUiV2ActionResult parseLoginUiV2ActionResult(String? json) {
  if (json == null || json.isEmpty) {
    return const LoginUiV2ActionResult(malformed: true);
  }
  try {
    final decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) {
      return const LoginUiV2ActionResult(malformed: true);
    }

    final state = decoded['state'];
    final error = decoded['error'];
    final login = decoded['login'];
    final close = decoded['close'];

    if (state != null && state is! Map<String, dynamic>) {
      return const LoginUiV2ActionResult(malformed: true);
    }
    if (error != null && error is! Map<String, dynamic>) {
      return const LoginUiV2ActionResult(malformed: true);
    }
    if (login != null && login is! Map<String, dynamic>) {
      return const LoginUiV2ActionResult(malformed: true);
    }
    if (close != null && close is! bool) {
      return const LoginUiV2ActionResult(malformed: true);
    }

    Map<String, String>? errors;
    if (error != null) {
      errors = <String, String>{};
      (error as Map<String, dynamic>).forEach((k, v) {
        errors![k.toString()] = v.toString();
      });
    }

    final closeValue = close ?? false;

    final unknownKeys = <String>[];
    for (final k in decoded.keys) {
      final key = k.toString();
      if (!LoginUiV2._knownCommands.contains(key)) {
        unknownKeys.add(key);
      }
    }

    return LoginUiV2ActionResult(
      stateJson: state != null ? jsonEncode(state) : null,
      error: errors,
      loginJson: login != null ? jsonEncode(login) : null,
      close: closeValue,
      unknownKeys: unknownKeys,
    );
  } catch (_) {
    return const LoginUiV2ActionResult(malformed: true);
  }
}
