/// 全文搜索范围（对应上游 `ContentSearchScope`）
///
/// 以「当前阅读章节」为基准：
/// - [all] 全书，从第一章往后扫
/// - [down] 从当前章往后（含当前章）
/// - [up] 从当前章往前（含当前章），越靠近当前章越先出结果
enum ContentSearchScope {
  all(0),
  down(1),
  up(2);

  const ContentSearchScope(this.value);

  /// 持久化的取值（对应 `AppConfig.contentSearchScope`）
  final int value;

  static ContentSearchScope fromValue(int? value) {
    for (final scope in ContentSearchScope.values) {
      if (scope.value == value) return scope;
    }
    return ContentSearchScope.all;
  }
}

/// 按搜索范围挑章节并决定顺序
///
/// 以当前阅读章节为基准：向下取「当前章及之后」，向上取「当前章及之前」并
/// **反转**——越靠近当前章越先搜，符合「往前找我刚读过的内容」的预期。
/// 全书保持原顺序。
///
/// 抽成顶层函数便于单测：它只依赖章节的 `index`，不需要数据库。
List<T> applyContentSearchScope<T>(
  List<T> chapters,
  ContentSearchScope scope,
  int currentIndex,
  int Function(T chapter) indexOf,
) {
  switch (scope) {
    case ContentSearchScope.all:
      return chapters;
    case ContentSearchScope.down:
      return chapters.where((c) => indexOf(c) >= currentIndex).toList();
    case ContentSearchScope.up:
      return chapters
          .where((c) => indexOf(c) <= currentIndex)
          .toList()
          .reversed
          .toList();
  }
}
