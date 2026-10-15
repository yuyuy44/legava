/// JS 单文件书源配置提取 - 对应原项目 model/jsSource/JsSourceConfig.kt
///
/// 单文件 JS 书源的保存链路：
/// 1. 在独立 QuickJS 引擎中执行整段源码
/// 2. 取顶层 `config`（兼容旧版 `source`）对象并规范化为 JSON
/// 3. 剥离托管字段（规则/Js 由函数运行时提供，不落库）
/// 4. 反序列化为 [BookSource] 并校验必备函数配对
library;

import 'dart:convert';

import 'package:quickjs_engine/quickjs_engine.dart';

import '../../constants/book_source_type.dart';
import '../../data/entities/book_source.dart';
import '../../exceptions/no_stack_trace_exception.dart';
import '../../utils/js_engine/js_engine_manager.dart';

/// JS 书源载荷问题（对应原项目 JsSourceUpsert.PayloadIssue）
enum PayloadIssue { empty, tooLarge }

/// JS 单文件书源配置提取
class JsSourceConfig {
  /// 顶层配置对象属性名（对应原项目 CONFIG_PROPERTY）
  static const String configProperty = 'config';

  /// 旧版顶层配置对象属性名（对应原项目 LEGACY_CONFIG_PROPERTY）
  static const String legacyConfigProperty = 'source';

  /// 段评统计/详情函数名（对应原项目 reviewFunctionNames）
  static const Set<String> reviewFunctionNames = {
    'getReviewSummary',
    'getReviewDetail',
  };

  /// 段评回复函数名（对应原项目 reviewReplyFunctionNames）
  static const Set<String> reviewReplyFunctionNames = {'getReviewReplies'};

  /// 普通书源必备函数（对应原项目 requiredFunctions）
  static const List<String> requiredFunctions = [
    'search',
    'getChapters',
    'getContent',
  ];

  /// 文件书源必备函数（对应原项目 fileSourceRequiredFunctions）
  static const List<String> fileSourceRequiredFunctions = [
    'search',
    'getBookInfo',
  ];

  /// 保存时从 config JSON 中剥离的托管字段（对应原项目 strippedKeys）
  static const List<String> strippedKeys = [
    'mainJs',
    'ruleSearch',
    'ruleExplore',
    'ruleBookInfo',
    'ruleToc',
    'ruleContent',
    'ruleReview',
  ];

  /// 源码大小上限（对应原项目 MAX_SOURCE_BYTES，1MB）
  static const int maxSourceBytes = 1024 * 1024;

  /// 校验源码载荷
  static PayloadIssue? validatePayload(String? text) {
    if (text == null || text.trim().isEmpty) return PayloadIssue.empty;
    if (text.length > maxSourceBytes ||
        utf8.encode(text).length > maxSourceBytes) {
      return PayloadIssue.tooLarge;
    }
    return null;
  }

  /// 从 JS 源码提取书源配置（对应原项目 extract）
  ///
  /// 在独立引擎中执行 [text]，取顶层 config 对象反序列化为 [BookSource]，
  /// 校验必备函数配对后返回（`mainJs` 字段为整段源码）。
  static BookSource extract(String text) {
    return JsEngineManager.withEngine((engine) {
      // 1. 执行整段源码（顶层函数与 config 对象进入全局作用域）
      try {
        engine.evaluate(text);
      } catch (e) {
        throw NoStackTraceException('JS源脚本执行失败: $e');
      }

      // 2. 取顶层 config（兼容旧版 source）
      final configName = _findConfigName(engine);
      final configJson = _readGlobalAsJson(engine, configName);
      if (configJson == null) {
        throw NoStackTraceException('$configName 配置对象无法解析');
      }
      final jsonObject = _decodeObject(configJson);
      if (jsonObject == null) {
        throw NoStackTraceException('$configName 配置对象不是合法对象');
      }

      // 3. 读取批量数并剥离托管字段
      final maxBatchSize = _readMaxBatchSize(jsonObject, configName);
      for (final key in strippedKeys) {
        jsonObject.remove(key);
      }

      // 4. 规范化 exploreUrl / loginUi 后反序列化
      _normalizeExploreUrl(jsonObject);
      _normalizeLoginUi(jsonObject);
      final source = _decodeBookSource(jsonObject);
      if (source == null) {
        throw NoStackTraceException('$configName 配置对象字段类型不符');
      }
      if (source.bookSourceUrl.trim().isEmpty) {
        throw NoStackTraceException('JS源 $configName.bookSourceUrl 不能为空');
      }
      if (source.bookSourceName.trim().isEmpty) {
        throw NoStackTraceException('JS源 $configName.bookSourceName 不能为空');
      }

      // 5. 必备函数配对校验
      _validateFunctions(engine, source);

      // 6. 批量正文：maxBatchSize 与 getContentBatch 成对
      final hasBatchFn = _hasFunction(engine, 'getContentBatch');
      if (maxBatchSize != null) {
        if (!hasBatchFn) {
          throw const NoStackTraceException(
            'JS源声明了 maxBatchSize,缺少配对的 getContentBatch 函数',
          );
        }
        // ruleContent 已被剥离，批量数量单独回填供批量下载调度使用
        source.ruleContent = ContentRule(maxBatchSize: maxBatchSize);
      } else if (hasBatchFn) {
        throw const NoStackTraceException(
          'JS源声明了 getContentBatch,缺少配对的 config.maxBatchSize',
        );
      }

      source.mainJs = text;
      return source;
    });
  }

  /// 查找顶层配置对象属性名（对应原项目 findConfig）
  static String _findConfigName(JavascriptRuntime engine) {
    final hasConfig = _readGlobal(engine, configProperty) != null;
    final hasLegacy = _readGlobal(engine, legacyConfigProperty) != null;
    if (hasConfig &&
        (!hasLegacy || _isCompleteConfig(engine, configProperty))) {
      return configProperty;
    }
    if (hasLegacy) return legacyConfigProperty;
    throw const NoStackTraceException(
      'JS源缺少顶层 config 配置对象（兼容旧版 source）',
    );
  }

  /// config 是否包含必填的 URL/名称（对应原项目 isCompleteConfig）
  static bool _isCompleteConfig(JavascriptRuntime engine, String name) {
    final json = _readGlobalAsJson(engine, name);
    final obj = json == null ? null : _decodeObject(json);
    if (obj == null) return false;
    return (obj['bookSourceUrl'] as String?)?.trim().isNotEmpty == true &&
        (obj['bookSourceName'] as String?)?.trim().isNotEmpty == true;
  }

  /// 读取全局属性原始值（不存在返回 null）
  static Object? _readGlobal(JavascriptRuntime engine, String name) {
    try {
      final result = engine.evaluate(
        'typeof $name === "undefined" ? null : $name',
      );
      final text = result.toString();
      if (text == 'null' || text.isEmpty) return null;
      return result;
    } catch (_) {
      return null;
    }
  }

  /// 读取全局属性并规范化为 JSON 字符串（对应原项目 normalizeJsResult）
  static String? _readGlobalAsJson(JavascriptRuntime engine, String name) {
    try {
      final result = engine.evaluate(
        'typeof $name === "undefined" || $name === null ? null : JSON.stringify($name)',
      );
      final text = result.toString();
      if (text.isEmpty || text == 'null') return null;
      return text;
    } catch (_) {
      return null;
    }
  }

  /// 顶层属性是否为函数（对应原项目 ScriptableObject.getProperty is Function）
  static bool _hasFunction(JavascriptRuntime engine, String name) {
    try {
      final result = engine.evaluate('typeof $name === "function"');
      return result.toString() == 'true';
    } catch (_) {
      return false;
    }
  }

  static Map<String, dynamic>? _decodeObject(String json) {
    try {
      final decoded = jsonDecode(json);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static BookSource? _decodeBookSource(Map<String, dynamic> json) {
    try {
      return BookSource.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  /// 读取 config.maxBatchSize（对应原项目 readMaxBatchSize）
  static int? _readMaxBatchSize(Map<String, dynamic> json, String configName) {
    final element = json['maxBatchSize'];
    if (element == null) return null;
    final size = element is int ? element : int.tryParse('$element');
    if (size == null) {
      throw NoStackTraceException('$configName.maxBatchSize 必须是整数');
    }
    if (size <= 1) {
      throw NoStackTraceException(
        '$configName.maxBatchSize 必须大于1,不启用批量时删除该字段',
      );
    }
    return size;
  }

  /// 规范化 exploreUrl（对应原项目 normalizeExploreUrl）
  static void _normalizeExploreUrl(Map<String, dynamic> json) {
    final element = json['exploreUrl'];
    if (element is! List) return;
    if (element.isEmpty) {
      json.remove('exploreUrl');
      return;
    }
    for (var i = 0; i < element.length; i++) {
      final item = element[i];
      final title = item is Map ? item['title'] as String? : null;
      if (title == null || title.trim().isEmpty) {
        throw NoStackTraceException('exploreUrl 第 ${i + 1} 项缺少 title');
      }
    }
    json['exploreUrl'] = jsonEncode(element);
  }

  /// 规范化 loginUi（对应原项目 normalizeLoginUi）
  static void _normalizeLoginUi(Map<String, dynamic> json) {
    final element = json['loginUi'];
    if (element is String) {
      if (element.replaceAll(RegExp(r'\s'), '') == '[]') {
        json.remove('loginUi');
      }
      return;
    }
    if (element is! List) return;
    if (element.isEmpty) {
      json.remove('loginUi');
      return;
    }
    for (var i = 0; i < element.length; i++) {
      final item = element[i];
      final name = item is Map ? item['name'] as String? : null;
      if (name == null || name.trim().isEmpty) {
        throw NoStackTraceException('loginUi 第 ${i + 1} 项缺少 name');
      }
    }
    json['loginUi'] = jsonEncode(element);
  }

  /// 必备函数配对校验（对应原项目 extractInternal 的校验段）
  static void _validateFunctions(JavascriptRuntime engine, BookSource source) {
    final required = source.bookSourceType == BookSourceType.file
        ? fileSourceRequiredFunctions
        : requiredFunctions;
    for (final name in required) {
      if (!_hasFunction(engine, name)) {
        throw NoStackTraceException('JS源缺少必备函数 $name');
      }
    }
    final hasExploreUrl = (source.exploreUrl ?? '').trim().isNotEmpty;
    if (hasExploreUrl && !_hasFunction(engine, 'explore')) {
      throw const NoStackTraceException(
        'JS源声明了 exploreUrl,缺少配对的 explore 函数',
      );
    }
    final hasLoginUiFn = _hasFunction(engine, 'loginUi');
    final hasLoginData = (source.loginUi ?? '').trim().isNotEmpty;
    if (hasLoginUiFn) {
      if (hasLoginData) {
        throw const NoStackTraceException(
          'loginUi 函数与 config.loginUi 数据只能二选一',
        );
      }
      if (!_hasFunction(engine, 'loginAction')) {
        throw const NoStackTraceException(
          'JS源声明了 loginUi 函数,缺少配对的 loginAction 函数',
        );
      }
    } else if (hasLoginData && !_hasFunction(engine, 'login')) {
      throw const NoStackTraceException(
        'JS源声明了 loginUi,缺少配对的 login 函数',
      );
    }

    // 段评函数配对：summary ↔ detail ↔ replies
    final hasSummary = _hasFunction(engine, 'getReviewSummary');
    final hasDetail = _hasFunction(engine, 'getReviewDetail');
    final hasReplies = _hasFunction(engine, 'getReviewReplies');
    if (hasSummary && !hasDetail) {
      throw const NoStackTraceException(
        'JS源声明了 getReviewSummary,缺少配对的 getReviewDetail 函数',
      );
    }
    if (hasDetail && !hasSummary) {
      throw const NoStackTraceException(
        'JS源声明了 getReviewDetail,缺少配对的 getReviewSummary 函数',
      );
    }
    if (hasReplies && (!hasSummary || !hasDetail)) {
      throw const NoStackTraceException(
        'JS源声明了 getReviewReplies,缺少配对的 getReviewSummary/getReviewDetail 函数',
      );
    }
  }

  /// 源码是否声明段评函数（对应原项目 declaresReviewFunctions）
  ///
  /// 供读取链路判断 JS 书源是否具备段评能力（不依赖落库的 ruleReview）。
  static bool declaresReviewFunctions(String mainJs) {
    if (mainJs.isEmpty) return false;
    return JsEngineManager.withEngine((engine) {
      try {
        engine.evaluate(mainJs);
      } catch (_) {
        return false;
      }
      return _hasFunction(engine, 'getReviewSummary') &&
          _hasFunction(engine, 'getReviewDetail');
    });
  }

  /// 源码是否声明段评回复函数（对应原项目 declaresReviewRepliesFunction）
  static bool declaresReviewRepliesFunction(String mainJs) {
    if (mainJs.isEmpty) return false;
    return JsEngineManager.withEngine((engine) {
      try {
        engine.evaluate(mainJs);
      } catch (_) {
        return false;
      }
      return _hasFunction(engine, 'getReviewReplies');
    });
  }
}
