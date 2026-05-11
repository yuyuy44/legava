/// 基础 RSS 文章 Mixin
///
/// 对应原项目: io.legado.app.data.entities.BaseRssArticle.kt
///
/// **原项目架构**:
/// - BaseRssArticle 是一个 interface,继承自 RuleDataInterface
/// - RssArticle implements BaseRssArticle
/// - 提供通用的 RSS 文章字段和方法
///
/// **Flutter 实现**:
/// - 使用 mixin 模拟 Kotlin interface 的多重继承
/// - BaseRssArticle mixin on RuleDataInterface,确保使用时已具备 RuleDataInterface 能力
/// - RssArticle 通过 `with RuleDataInterface, BaseRssArticle` 获得所有功能
library;

import '../../models/analyze_rule/rule_data_interface.dart';

/// 基础 RSS 文章 Mixin
mixin BaseRssArticle on RuleDataInterface {
  /// 源 URL
  String get origin;

  /// 文章链接
  String get link;

  /// 变量（JSON 格式）
  String? get variable;

  // putVariable, putBigVariable, getBigVariable, variableMap 由子类 RssArticle 实现
}
