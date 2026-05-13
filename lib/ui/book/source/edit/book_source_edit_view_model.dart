import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book_source.dart';
import 'package:legado_flutter/data/entities/rule/toc_rule.dart' as toc_rule;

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
class BookSourceEditViewModel extends StateNotifier<BookSourceEditState> {
  String? _originalUrl; // 原始 URL（用于判断是新建还是编辑）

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

  /// 保存书源（对应原项目 BookSourceEditViewModel.save）
  Future<bool> saveSource() async {
    // 1. 验证必填字段
    if (state.bookSourceName.isEmpty) {
      print('错误: 书源名称不能为空');
      return false;
    }
    if (state.bookSourceUrl.isEmpty) {
      print('错误: 书源 URL 不能为空');
      return false;
    }

    try {
      // 2. 构建 BookSource 实体
      final bookSource = BookSource(
        bookSourceName: state.bookSourceName,
        bookSourceUrl: state.bookSourceUrl,
        bookSourceGroup: state.bookSourceGroup,
        enabled: state.enabled,
        enabledExplore: state.enabledExplore,
        searchUrl: state.searchUrl.isEmpty ? null : state.searchUrl,
        ruleSearch: _buildSearchRule(),
        ruleExplore: _buildExploreRule(),
        ruleBookInfo: _buildBookInfoRule(),
        ruleToc: _buildTocRule(),
        ruleContent: _buildContentRule(),
      );

      // 3. 保存到数据库
      await appDb.bookSourceDao.insert(bookSource);

      print('书源保存成功: ${bookSource.bookSourceName}');
      return true;
    } catch (e) {
      print('保存书源失败: $e');
      return false;
    }
  }

  /// 构建搜索规则（公开方法，供 Activity 调用）
  SearchRule buildSearchRule() {
    return _buildSearchRule();
  }

  /// 构建探索规则（公开方法，供 Activity 调用）
  ExploreRule buildExploreRule() {
    return _buildExploreRule();
  }

  /// 构建书籍信息规则（公开方法，供 Activity 调用）
  BookInfoRule buildBookInfoRule() {
    return _buildBookInfoRule();
  }

  /// 构建目录规则（公开方法，供 Activity 调用）
  toc_rule.TocRule buildTocRule() {
    return _buildTocRule();
  }

  /// 构建正文规则（公开方法，供 Activity 调用）
  ContentRule buildContentRule() {
    return _buildContentRule();
  }

  /// 构建搜索规则（内部方法）
  SearchRule _buildSearchRule() {
    return SearchRule(
      checkKeyWord: null,
      bookList: state.ruleBookList.isEmpty ? null : state.ruleBookList,
      name: state.ruleBookName.isEmpty ? null : state.ruleBookName,
      author: state.ruleBookAuthor.isEmpty ? null : state.ruleBookAuthor,
    );
  }

  /// 构建发现规则
  ExploreRule _buildExploreRule() {
    return ExploreRule();
  }

  /// 构建书籍信息规则（内部方法）
  BookInfoRule _buildBookInfoRule() {
    return BookInfoRule();
  }

  /// 构建目录规则（内部方法）
  toc_rule.TocRule _buildTocRule() {
    return toc_rule.TocRule(
      chapterList: state.ruleTocList.isEmpty ? null : state.ruleTocList,
    );
  }

  /// 构建正文规则（内部方法）
  ContentRule _buildContentRule() {
    return ContentRule(
      content: state.ruleBookContent.isEmpty ? null : state.ruleBookContent,
    );
  }

  /// 加载现有书源（对应原项目 initData）
  Future<void> loadSource(String bookSourceUrl) async {
    _originalUrl = bookSourceUrl;

    try {
      // 从数据库加载书源数据
      final source = await appDb.bookSourceDao.getBookSource(bookSourceUrl);

      if (source != null) {
        state = state.copyWith(
          bookSourceName: source.bookSourceName,
          bookSourceUrl: source.bookSourceUrl,
          bookSourceGroup: source.bookSourceGroup,
          enabled: source.enabled,
          enabledExplore: source.enabledExplore,
          searchUrl: source.searchUrl ?? '',
          ruleBookList: source.ruleSearch?.bookList ?? '',
          ruleBookName: source.ruleSearch?.name ?? '',
          ruleBookAuthor: source.ruleSearch?.author ?? '',
          exploreUrl: '', // ExploreRule 没有 URL 字段
          tocUrl: '', // TocRule 没有 URL 字段
          ruleTocList: source.ruleToc?.chapterList ?? '',
          ruleBookContent: source.ruleContent?.content ?? '',
        );

        print('加载书源成功: ${source.bookSourceName}');
      }
    } catch (e) {
      print('加载书源失败: $e');
    }
  }
}

final bookSourceEditViewModelProvider =
    StateNotifierProvider<BookSourceEditViewModel, BookSourceEditState>(
      (ref) => BookSourceEditViewModel(),
    );
