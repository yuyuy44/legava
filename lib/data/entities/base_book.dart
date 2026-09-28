/// 基础书籍 Mixin
///
/// 对应原项目: io.legado.app.data.entities.BaseBook.kt
///
/// **原项目架构**:
/// - BaseBook 是一个 interface,继承自 RuleDataInterface
/// - Book implements BaseBook
/// - 提供通用的书籍操作方法(变量存储、类型列表等)
///
/// **Flutter 实现**:
/// - 使用 mixin 模拟 Kotlin interface 的多重继承
/// - BaseBook mixin on RuleDataInterface,确保使用时已具备 RuleDataInterface 能力
/// - Book 通过 `with RuleDataInterfaceImpl, BaseBook` 获得所有功能
library;

import '../../models/analyze_rule/rule_data_interface.dart'; // 使用已有的 RuleDataInterface
import '../../helpers/rule_big_data_help.dart'; // RuleBigDataHelp
import '../../constants/app_pattern.dart'; // AppPattern
import '../../utils/string_extensions.dart'; // splitNotBlankByRegex

/// 基础书籍 Mixin
mixin BaseBook on RuleDataInterface {
  /// 书名
  String get name;

  /// 作者
  String get author;

  /// 书籍 URL（详情页）
  String get bookUrl;

  /// 类型/标签
  String? get kind;

  /// 字数
  String? get wordCount;

  /// 变量（JSON 格式）
  String? get variable;

  /// 信息页 HTML
  String? get infoHtml;

  /// 目录页 HTML
  String? get tocHtml;

  /// 保存自定义变量（对应原项目 Line 26-28）
  void putCustomVariable(String? value) {
    putVariable('custom', value);
  }

  /// 获取自定义变量（对应原项目 Line 30-32）
  String getCustomVariable() {
    return getVariable('custom');
  }

  @override
  void putBigVariable(String key, String? value) {
    // 对应原项目 Line 34-36: RuleBigDataHelp.putBookVariable(bookUrl, key, value)
    RuleBigDataHelp.putBookVariable(bookUrl, key, value);
  }

  @override
  String? getBigVariable(String key) {
    // 对应原项目 Line 38-40: return RuleBigDataHelp.getBookVariable(bookUrl, key)
    return RuleBigDataHelp.getBookVariable(bookUrl, key);
  }

  /// 获取类型列表
  List<String> getKindList() {
    final kindList = <String>[];

    // 添加字数
    if (wordCount != null && wordCount!.isNotEmpty) {
      kindList.add(wordCount!);
    }

    // 分割 kind（支持逗号和换行符分隔，对应原项目 splitNotBlank(",", "\n")）
    //
    // 注意：原项目 splitNotBlank 是 .map { it.trim() }.filterNot { it.isBlank() }，
    // 即**先 trim 再过滤**。改前只在 where 里 trim（仅用于判空），加进去的是未 trim
    // 的原串，`kind = "玄幻, 奇幻"` 会得到 `["玄幻", " 奇幻"]`。
    // （这是 getKindList 的第二份实现，search_book.dart 里那份同样修过。）
    if (kind != null && kind!.isNotEmpty) {
      kindList.addAll(kind!.splitNotBlankByRegex(AppPattern.kindSplitRegex));
    }

    return kindList;
  }
}
