import '../../data/app_database.dart';
import '../../data/entities/replace_rule.dart';
import '../../utils/app_i18n.dart';
import '../../utils/json_utils.dart';
import '../../utils/string_utils.dart';
import '../return_data.dart';

/// 替换规则控制器（对应原项目 api/controller/ReplaceRuleController.kt）
///
/// 提供替换规则管理相关的 API 接口：
/// - 获取所有规则
/// - 保存规则
/// - 删除规则
/// - 测试规则
///
/// 原项目位置：io.legado.app.api.controller.ReplaceRuleController (Line 1-97)
class ReplaceRuleController {
  /// 获取所有规则
  ///
  /// 对应原项目 Line 13-19:
  /// ```kotlin
  /// val allRules: ReturnData
  ///     get() {
  ///         val rules = appDb.replaceRuleDao.all
  ///         val returnData = ReturnData()
  ///         returnData.setData(GSON.toJson(rules))
  ///         return returnData
  ///     }
  /// ```
  static Future<ReturnData> get allRules async {
    final rules = await appDb.replaceRuleDao.all;
    final returnData = ReturnData();
    returnData.setData(rules); // Flutter 直接返回对象列表，由调用方序列化
    return returnData;
  }

  /// 保存规则
  ///
  /// 对应原项目 Line 22-35:
  /// ```kotlin
  /// fun saveRule(postData: String?): ReturnData {
  ///     val rule = GSON.fromJsonObject<ReplaceRule>(postData).getOrNull()
  ///     if (rule == null) {
  ///         returnData.setErrorMsg("格式不对")
  ///     } else {
  ///         if (rule.order == Int.MIN_VALUE) {
  ///             rule.order = appDb.replaceRuleDao.maxOrder + 1
  ///         }
  ///         appDb.replaceRuleDao.insert(rule)
  ///     }
  ///     return returnData
  /// }
  /// ```
  static Future<ReturnData> saveRule(String? postData) async {
    final returnData = ReturnData();

    if (postData == null || postData.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('data_can_not_be_empty'));
    }

    final rule = JsonUtils.fromJson<ReplaceRule>(
      postData,
      ReplaceRule.fromJson,
    );

    if (rule == null) {
      return returnData.setErrorMsg(AppI18n.t('wrong_format'));
    }

    // Dart 中没有 int.min 常量，使用 int 的最小值
    if (rule.order == -9223372036854775808) {
      final maxOrder = await appDb.replaceRuleDao.maxOrder;
      rule.order = (maxOrder ?? 0) + 1;
    }

    await appDb.replaceRuleDao.insertReplaceRule(replaceRule: rule);
    return returnData;
  }

  /// 删除规则
  ///
  /// 对应原项目 Line 38-48:
  /// ```kotlin
  /// fun delete(postData: String?): ReturnData {
  ///     val rule = GSON.fromJsonObject<ReplaceRule>(postData).getOrNull()
  ///     if (rule == null) {
  ///         returnData.setErrorMsg("格式不对")
  ///     } else {
  ///         appDb.replaceRuleDao.delete(rule)
  ///     }
  ///     return returnData
  /// }
  /// ```
  static Future<ReturnData> delete(String? postData) async {
    final returnData = ReturnData();

    if (postData == null || postData.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('data_can_not_be_empty'));
    }

    final rule = JsonUtils.fromJson<ReplaceRule>(
      postData,
      ReplaceRule.fromJson,
    );

    if (rule == null) {
      return returnData.setErrorMsg(AppI18n.t('wrong_format'));
    }

    await appDb.replaceRuleDao.deleteReplaceRule(replaceRule: rule);
    return returnData;
  }

  /// 测试规则
  ///
  /// 对应原项目 Line 57-95:
  /// ```kotlin
  /// fun testRule(postData: String?): ReturnData {
  ///     val map = GSON.fromJsonObject<Map<String, *>>(postData).getOrNull()
  ///     val rule = map["rule"]?.let {
  ///         if (it is String) {
  ///             GSON.fromJsonObject<ReplaceRule>(it).getOrNull()
  ///         } else {
  ///             GSON.fromJsonObject<ReplaceRule>(GSON.toJson(it)).getOrNull()
  ///         }
  ///     }
  ///     val text = map["text"] as String
  ///     val content = try {
  ///         if (rule.isRegex) {
  ///             text.replace(rule.pattern.toRegex(), rule.replacement, rule.getValidTimeoutMillisecond())
  ///         } else {
  ///             text.replace(rule.pattern, rule.replacement)
  ///         }
  ///     } catch (e: Exception) {
  ///         e.stackTraceStr
  ///     }
  ///     returnData.setData(content)
  /// }
  /// ```
  static Future<ReturnData> testRule(String? postData) async {
    final returnData = ReturnData();

    if (postData == null || postData.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('data_can_not_be_empty'));
    }

    final map = JsonUtils.fromJson<Map<String, dynamic>>(
      postData,
      (json) => json,
    );

    if (map == null) {
      return returnData.setErrorMsg(AppI18n.t('wrong_format'));
    }

    // 解析规则
    ReplaceRule? rule;
    final ruleData = map['rule'];
    if (ruleData is String) {
      rule = JsonUtils.fromJson<ReplaceRule>(ruleData, ReplaceRule.fromJson);
    } else if (ruleData != null) {
      rule = JsonUtils.fromJson<ReplaceRule>(
        JsonUtils.toJson(ruleData),
        ReplaceRule.fromJson,
      );
    }

    if (rule == null) {
      return returnData.setErrorMsg(AppI18n.t('wrong_format'));
    }

    if (rule.pattern.isEmpty) {
      return returnData.setErrorMsg(AppI18n.t('replace_rule_can_not_be_empty'));
    }

    final text = map['text'] as String?;
    if (text == null) {
      return returnData.setErrorMsg(AppI18n.t('test_text_can_not_be_empty'));
    }

    try {
      String content;
      if (rule.isRegex) {
        // 正则替换
        content = StringUtils.replaceWithRegex(
          text,
          rule.pattern,
          rule.replacement,
          rule.getValidTimeoutMillisecond(),
        );
      } else {
        // 普通替换
        content = text.replaceAll(rule.pattern, rule.replacement);
      }
      returnData.setData(content);
    } catch (e) {
      returnData.setData(e.toString());
    }

    return returnData;
  }
}
