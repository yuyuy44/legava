import 'package:flutter_riverpod/legacy.dart';

/// 书源编辑状态
class BookSourceEditState {
  final String bookSourceName;
  final String bookSourceUrl;
  final String? bookSourceGroup;
  final bool enabled;
  final bool enabledExplore;

  // 搜索规则
  final String searchUrl;
  final String ruleBookList;
  final String ruleBookName;
  final String ruleBookAuthor;

  // 发现规则
  final String exploreUrl;

  // 正文规则
  final String tocUrl;
  final String ruleTocList;
  final String ruleBookContent;

  const BookSourceEditState({
    this.bookSourceName = '',
    this.bookSourceUrl = '',
    this.bookSourceGroup,
    this.enabled = true,
    this.enabledExplore = false,
    this.searchUrl = '',
    this.ruleBookList = '',
    this.ruleBookName = '',
    this.ruleBookAuthor = '',
    this.exploreUrl = '',
    this.tocUrl = '',
    this.ruleTocList = '',
    this.ruleBookContent = '',
  });

  BookSourceEditState copyWith({
    String? bookSourceName,
    String? bookSourceUrl,
    String? bookSourceGroup,
    bool? enabled,
    bool? enabledExplore,
    String? searchUrl,
    String? ruleBookList,
    String? ruleBookName,
    String? ruleBookAuthor,
    String? exploreUrl,
    String? tocUrl,
    String? ruleTocList,
    String? ruleBookContent,
  }) {
    return BookSourceEditState(
      bookSourceName: bookSourceName ?? this.bookSourceName,
      bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
      bookSourceGroup: bookSourceGroup ?? this.bookSourceGroup,
      enabled: enabled ?? this.enabled,
      enabledExplore: enabledExplore ?? this.enabledExplore,
      searchUrl: searchUrl ?? this.searchUrl,
      ruleBookList: ruleBookList ?? this.ruleBookList,
      ruleBookName: ruleBookName ?? this.ruleBookName,
      ruleBookAuthor: ruleBookAuthor ?? this.ruleBookAuthor,
      exploreUrl: exploreUrl ?? this.exploreUrl,
      tocUrl: tocUrl ?? this.tocUrl,
      ruleTocList: ruleTocList ?? this.ruleTocList,
      ruleBookContent: ruleBookContent ?? this.ruleBookContent,
    );
  }
}

/// 书源编辑 Notifier - 对应原 Android 项目的 BookSourceEditViewModel.kt
///
/// TODO: 需要实现完整的书源编辑逻辑（加载、验证、保存）
class BookSourceEditViewModel extends StateNotifier<BookSourceEditState> {
  BookSourceEditViewModel() : super(const BookSourceEditState());

  /// 更新书源名称
  void updateBookSourceName(String name) {
    state = state.copyWith(bookSourceName: name);
  }

  /// 更新书源 URL
  void updateBookSourceUrl(String url) {
    state = state.copyWith(bookSourceUrl: url);
  }

  /// 更新分组
  void updateBookSourceGroup(String? group) {
    state = state.copyWith(bookSourceGroup: group);
  }

  /// 切换启用状态
  void toggleEnabled(bool enabled) {
    state = state.copyWith(enabled: enabled);
  }

  /// 切换探索启用状态
  void toggleEnabledExplore(bool enabled) {
    state = state.copyWith(enabledExplore: enabled);
  }

  /// 更新搜索 URL
  void updateSearchUrl(String url) {
    state = state.copyWith(searchUrl: url);
  }

  /// 更新书籍列表规则
  void updateRuleBookList(String rule) {
    state = state.copyWith(ruleBookList: rule);
  }

  /// 更新书名规则
  void updateRuleBookName(String rule) {
    state = state.copyWith(ruleBookName: rule);
  }

  /// 更新作者规则
  void updateRuleBookAuthor(String rule) {
    state = state.copyWith(ruleBookAuthor: rule);
  }

  /// 更新探索 URL
  void updateExploreUrl(String url) {
    state = state.copyWith(exploreUrl: url);
  }

  /// 更新目录 URL
  void updateTocUrl(String url) {
    state = state.copyWith(tocUrl: url);
  }

  /// 更新目录列表规则
  void updateRuleTocList(String rule) {
    state = state.copyWith(ruleTocList: rule);
  }

  /// 更新正文内容规则
  void updateRuleBookContent(String rule) {
    state = state.copyWith(ruleBookContent: rule);
  }

  /// 保存书源
  Future<void> saveSource() async {
    // TODO: 实现书源保存逻辑
    // 1. 验证必填字段
    // 2. 构建 BookSource 实体
    // 3. 保存到数据库
    print('保存书源: ${state.bookSourceName}');
  }

  /// 加载现有书源
  Future<void> loadSource(String bookSourceUrl) async {
    // TODO: 从数据库加载书源数据
    print('加载书源: $bookSourceUrl');
  }
}

final bookSourceEditViewModelProvider =
    StateNotifierProvider<BookSourceEditViewModel, BookSourceEditState>(
      (ref) => BookSourceEditViewModel(),
    );
