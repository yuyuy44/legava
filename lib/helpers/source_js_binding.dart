/// 统一的 JS `source` 绑定
///
/// 上游 Rhino 里 `bindings["source"]` 就是书源实体本身（BaseSource），
/// 所有字段与方法在任何脚本作用域都可用。本端用 QuickJS，不能直接暴露
/// Dart 对象，历史上出现过三份各自手写/半序列化的 `source` 脚本，
/// 字段和方法互不相同 —— 同一个书源脚本在发现页能跑、在规则里就报
/// `source.xxx is not a function`。
///
/// 这里集中生成唯一的绑定脚本，三个作用域共用。
library;

import 'dart:convert';

import '../utils/json_utils.dart';
import 'js_syntax_compat.dart';

/// 把书源序列化为 camelCase 的 JS 对象字面量
///
/// 排除运行时字段（mainJs / source / jsLib）：前两者会循环引用或把运行时
/// 上下文写回源对象；jsLib 动辄 1MB+，塞进每条规则的绑定脚本会让
/// QuickJS 在大规模文本下静默丢失 IIFE 的完成值。
String sourceFieldsLiteral(dynamic source) {
  Map<String, dynamic> json = <String, dynamic>{};
  try {
    final raw = source is Map ? source : source.toJson();
    if (raw is Map) {
      json = JsonUtils.snakeToCamelKeys(Map<String, dynamic>.from(raw));
    }
  } catch (_) {
    // 个别源对象没有 toJson：仍提供空对象 + 方法
  }
  json.remove('mainJs');
  json.remove('source');
  json.remove('jsLib');

  // 上游 Rhino 允许无括号解构箭头参数，QuickJS 不允许。书源常把
  // 这类脚本放在注释/规则字段里再用 eval(String(...)) 执行；外层脚本
  // 已归一化，内层字段也必须归一化，否则报错行会指向 eval 调用处。
  const scriptFields = <String>{
    'bookSourceComment',
    'variableComment',
    'ruleSearch',
    'ruleExplore',
    'ruleToc',
    'ruleContent',
    'ruleReview',
    'ruleImage',
    'ruleVideo',
    'ruleAudio',
    'loginUi',
  };
  for (final key in scriptFields) {
    final value = json[key];
    if (value is String && needsArrowParamFix(value)) {
      json[key] = normalizeArrowParams(value);
    }
  }
  try {
    return jsonEncode(json);
  } catch (_) {
    return '{}';
  }
}

/// 构建统一的 `source` / `sourceApi` 绑定脚本
///
/// 方法与上游 BaseSource 对齐；桥调用全部用 try/catch 包裹，某个作用域
/// 没注册对应桥时优雅降级（返回空值），而不是抛 ReferenceError 让整段
/// 脚本中断。字段一律从序列化结果取，包含 lastUpdateTime、
/// bookSourceComment、variableComment 等书源常读的属性。
String buildSourceObjectScript(dynamic source) {
  return '''
    var source = ${sourceFieldsLiteral(source)};

    // 上游 BaseSource 的简写属性名（书源普遍用 source.key / source.name）
    source.key = source.bookSourceUrl || '';
    source.name = source.bookSourceName || '';
    source.group = source.bookSourceGroup || '';
    source.type = source.bookSourceType || 0;

    source.getKey = function() {
      try { return sourceGetKey(); } catch (e) { return source.key || ''; }
    };
    source.getTag = function() {
      try { return sourceGetTag(); } catch (e) { return source.name || ''; }
    };
    source.getSource = function() { return source; };

    source.getVariable = function() {
      try { return sourceGetVariable(); } catch (e) { return ''; }
    };
    source.setVariable = function(v) {
      try { return sourceSetVariable(v); } catch (e) { return false; }
    };
    // 上游 putVariable 与 setVariable 是同一套存储，新书源常用这个方法名
    source.putVariable = function(v) {
      try { return sourceSetVariable(v); } catch (e) { return false; }
    };
    source.put = function(k, v) {
      try { return sourcePut(k, v); } catch (e) { return ''; }
    };
    source.get = function(k) {
      try { return sourceGet(k); } catch (e) { return ''; }
    };

    source.getLoginInfo = function() {
      try { return sourceGetLoginInfo(); } catch (e) { return ''; }
    };
    source.putLoginInfo = function(v) {
      try { return sourcePutLoginInfo(v); } catch (e) { return false; }
    };
    source.getLoginHeader = function() {
      try { return sourceGetLoginHeader(); } catch (e) { return ''; }
    };
    source.putLoginHeader = function(v) {
      try { return sourcePutLoginHeader(v); } catch (e) { return false; }
    };
    source.removeLoginHeader = function() {
      try { return sourceRemoveLoginHeader(); } catch (e) { return false; }
    };
    source.removeLoginInfo = function() {
      try { return sourceRemoveLoginInfo(); } catch (e) { return false; }
    };
    source.login = function() {
      try { return sourceLogin(); } catch (e) { return false; }
    };
    // 上游 getLoginInfoMap() 无数据时返回空 MutableMap（不是 null），
    // 书源普遍直接写 map['key']；返回 null 会抛 TypeError。
    source.getLoginInfoMap = function() {
      try { return JSON.parse(sourceGetLoginInfoMap()) || {}; }
      catch (e) { return {}; }
    };
    source.getLoginHeaderMap = function() {
      try { return JSON.parse(sourceGetLoginHeaderMap()) || {}; }
      catch (e) { return {}; }
    };
    source.getHeaderMap = function(hasLoginHeader) {
      try {
        return JSON.parse(sourceGetHeaderMap(hasLoginHeader === true));
      } catch (e) { return {}; }
    };

    source.getConcurrentRate = function() {
      try { return sourceGetConcurrentRate(); } catch (e) { return ''; }
    };
    source.putConcurrent = function(v) {
      try { return sourcePutConcurrent(v); } catch (e) { return false; }
    };
    source.refreshExplore = function() {
      try { return javaRefreshExplore(); } catch (e) { return false; }
    };
    source.refreshJSLib = function() {
      try { return sourceRefreshJSLib(); } catch (e) { return false; }
    };

    // 上游 BookSource 的规则 getter。规则对象本身已随书源序列化进来，
    // 这里补同名方法，书源脚本读自己的规则配置时不必依赖字段名。
    source.getSearchRule = function() {
      return source.ruleSearch || source.rule_search || {};
    };
    source.getExploreRule = function() {
      return source.ruleExplore || source.rule_explore || {};
    };
    source.getBookInfoRule = function() {
      return source.ruleBookInfo || source.rule_book_info || {};
    };
    source.getTocRule = function() {
      return source.ruleToc || source.rule_toc || {};
    };
    source.getContentRule = function() {
      return source.ruleContent || source.rule_content || {};
    };
    source.getReviewRule = function() {
      return source.ruleReview || source.rule_review || {};
    };

    // 登录 UI v2 相关方法（对应上游 BaseSource.kt:112-200）。
    // Rhino 绑定的是书源实例本身，这些无注解方法同样能从 JS 调用；
    // Dart 侧逻辑已全部存在，这里只补绑定。桥的 bool 会被序列化成字符串，
    // 统一转回真正的布尔，否则 'false' 也是 truthy。
    function _legadoBool(v) {
      return v === true || String(v) === 'true';
    }
    source.getLoginUiJs = function() {
      try { return sourceGetLoginUiJs() || null; } catch (e) { return null; }
    };
    source.isLoginUiV2 = function() {
      try { return _legadoBool(sourceIsLoginUiV2()); } catch (e) { return false; }
    };
    source.evalLoginUiV2 = function(stateJson) {
      try { return sourceEvalLoginUiV2(String(stateJson || '{}')); }
      catch (e) { return null; }
    };
    source.evalLoginActionV2 = function(action, stateJson, formJson) {
      try {
        return sourceEvalLoginActionV2(
          String(action || ''), String(stateJson || '{}'),
          String(formJson || '{}'));
      } catch (e) { return null; }
    };
    source.getLoginJs = function() {
      try { return sourceGetLoginJs() || null; } catch (e) { return null; }
    };
    source.hasLoginForm = function() {
      try { return _legadoBool(sourceHasLoginForm()); } catch (e) { return false; }
    };
    source.hasLogin = function() {
      try { return _legadoBool(sourceHasLogin()); } catch (e) { return false; }
    };

    var sourceApi = source;
  ''';
}
