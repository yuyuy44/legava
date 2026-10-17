/// HTTP 日志存储 - 对应原项目 help/http/HttpLogRecord.kt
///
/// 内存环形缓冲（默认 50 条）：记录书源请求的方法/URL/状态码/耗时/头/体，
/// add 时同步写 AppLog 摘要（`[HTTP#id] METHOD path -> code 123ms`），
/// 供 MCP 工具与调试面板只读查询。
library;

import 'dart:collection';

import '../../constants/app_log.dart';

/// 单条 HTTP 日志（对应上游 HttpLogRecord）
class HttpLogRecord {
  /// 自增 ID（对应上游 AtomicLong）
  final int id;

  /// 请求时间（毫秒时间戳）
  final int time;

  /// 请求方法（GET/POST 等）
  final String method;

  /// 请求路径（URL 的 path 部分）
  final String path;

  /// 完整 URL
  final String url;

  /// 响应状态码（0 表示未到达响应阶段）
  final int statusCode;

  /// 耗时（毫秒）
  final int duration;

  /// 请求头（多行文本）
  final String requestHeaders;

  /// 请求体
  final String requestBody;

  /// 响应头（多行文本）
  final String responseHeaders;

  /// 响应体
  final String responseBody;

  /// 错误信息（异常时）
  final String? error;

  const HttpLogRecord({
    required this.id,
    required this.time,
    required this.method,
    required this.path,
    required this.url,
    required this.statusCode,
    required this.duration,
    this.requestHeaders = '',
    this.requestBody = '',
    this.responseHeaders = '',
    this.responseBody = '',
    this.error,
  });

  /// 单行摘要（对应上游 summary）
  String get summary {
    final buffer = StringBuffer()
      ..write('[HTTP#$id] ')
      ..write(method)
      ..write(' ')
      ..write(path.isEmpty ? '/' : path)
      ..write(' -> $statusCode ')
      ..write(duration)
      ..write('ms');
    if (error != null && error!.isNotEmpty) buffer.write(' | $error');
    return buffer.toString();
  }

  /// 详情文本（对应上游 detail）
  String get detail {
    final buffer = StringBuffer()
      ..writeln('HTTP request')
      ..writeln('Time: ${_formatTime(time)}')
      ..writeln('Duration: ${duration}ms')
      ..writeln()
      ..writeln('Request')
      ..writeln('$method $url');
    if (requestHeaders.isNotEmpty) buffer.writeln(requestHeaders);
    if (requestBody.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln(requestBody);
    }
    buffer
      ..writeln()
      ..writeln('Response')
      ..writeln('Status: $statusCode');
    if (responseHeaders.isNotEmpty) buffer.writeln(responseHeaders);
    if (responseBody.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln(responseBody);
    }
    if (error != null && error!.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('Error')
        ..writeln(error);
    }
    return buffer.toString();
  }

  Map<String, Object?> toSummaryJson() => {
    'id': id,
    'time': time,
    'method': method,
    'url': url,
    'statusCode': statusCode,
    'duration': duration,
    'error': error,
  };

  static String _formatTime(int epochMs) {
    final time = DateTime.fromMillisecondsSinceEpoch(epochMs);
    String two(int v) => v.toString().padLeft(2, '0');
    String three(int v) => v.toString().padLeft(3, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}:${two(time.second)}.'
        '${three(time.millisecond)}';
  }

  /// 从 AppLog 摘要解析 ID（对应上游 parseId）
  static int? parseId(String message) {
    final match = RegExp(r'^\[HTTP#(\d+)\]').firstMatch(message);
    return match == null ? null : int.tryParse(match.group(1)!);
  }
}

/// HTTP 日志存储（对应上游 HttpLogStore）
class HttpLogStore {
  const HttpLogStore._();

  /// 最大记录数（对应上游 MAX_RECORDS）
  static const int maxRecords = 50;

  static final Queue<HttpLogRecord> _records = Queue<HttpLogRecord>();
  static int _idGenerator = 0;

  /// 下一个 ID（对应上游 nextId）
  static int nextId() => ++_idGenerator;

  /// 添加记录（对应上游 add：队首插入 + 溢出淘汰 + 写 AppLog）
  static void add(HttpLogRecord record) {
    _records.addFirst(record);
    while (_records.length > maxRecords) {
      _records.removeLast();
    }
    AppLog().put(record.summary);
  }

  /// 按 ID 查询（对应上游 get）
  static HttpLogRecord? get(int id) {
    for (final record in _records) {
      if (record.id == id) return record;
    }
    return null;
  }

  /// 最近 N 条（对应上游 latest，clamp 1..maxRecords）
  static List<HttpLogRecord> latest(int limit) {
    final count = limit.clamp(1, maxRecords);
    return _records.take(count).toList();
  }

  /// 清空（对应上游 clear）
  static void clear() {
    _records.clear();
  }
}
