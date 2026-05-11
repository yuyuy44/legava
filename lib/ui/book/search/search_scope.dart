/// 搜索范围枚举 - 对应原 Android 项目的 SearchScope.kt
///
/// TODO: 需要实现搜索范围的配置和管理
enum SearchScope {
  all, // 全部书源
  local, // 本地书源
  network, // 网络书源
  favorite, // 收藏书源
}

/// 搜索范围配置
class SearchScopeConfig {
  SearchScope currentScope;
  Set<String> selectedOrigins; // 选中的书源标识

  SearchScopeConfig({
    this.currentScope = SearchScope.all,
    this.selectedOrigins = const {},
  });

  /// 是否包含指定书源
  bool containsOrigin(String origin) {
    if (currentScope == SearchScope.all) return true;
    if (selectedOrigins.isEmpty) return true;
    return selectedOrigins.contains(origin);
  }

  /// 更新搜索范围
  void updateScope(SearchScope scope, {Set<String>? origins}) {
    currentScope = scope;
    if (origins != null) {
      selectedOrigins = origins;
    }
  }
}
