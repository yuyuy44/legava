/// 书源编辑 ViewModel - 对应原 Android 项目的 BookSourceEditViewModel.kt
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/rule/toc_rule.dart';
import 'package:legava/utils/string_extensions.dart'; // isAbsUrl
import 'package:legava/exceptions/no_stack_trace_exception.dart';
import 'package:legava/helpers/config/source_config.dart';
import 'package:legava/helpers/crash_handler.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/helpers/http/http_helper.dart';
import 'package:legava/helpers/rule_complete.dart';
import 'package:legava/helpers/source/book_source_extensions.dart';
import 'package:legava/helpers/source/source_help.dart';
import 'package:legava/helpers/storage/import_old_data.dart';
import 'package:legava/models/shared_js_scope.dart';
import 'package:legava/ui/app_router.dart';
import 'package:legava/utils/app_i18n.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'book_source_edit_view_model.g.dart';

/// 编辑字段定义
class EditFieldDef {
  final String key;
  final String label;
  final String hint;
  final int maxLines;

  const EditFieldDef({
    required this.key,
    required this.label,
    this.hint = '',
    this.maxLines = 1,
  });
}

/// 基础 Tab 字段定义（对应原项目 sourceEntities）
final List<EditFieldDef> sourceFieldDefs = [
  EditFieldDef(
    key: 'bookSourceUrl',
    label: AppI18n.t('book_source_url'),
    hint: AppI18n.t('required_field'),
  ),
  EditFieldDef(
    key: 'bookSourceName',
    label: AppI18n.t('book_source_name'),
    hint: AppI18n.t('required_field'),
  ),
  EditFieldDef(key: 'bookSourceGroup', label: AppI18n.t('book_source_group')),
  EditFieldDef(key: 'bookSourceComment', label: AppI18n.t('remark_label')),
  EditFieldDef(key: 'loginUrl', label: AppI18n.t('login_url_address')),
  EditFieldDef(key: 'loginUi', label: AppI18n.t('login_ui_field')),
  EditFieldDef(key: 'loginCheckJs', label: AppI18n.t('login_check_js_field')),
  EditFieldDef(key: 'coverDecodeJs', label: AppI18n.t('cover_decrypt_js')),
  EditFieldDef(key: 'bookUrlPattern', label: AppI18n.t('book_url_regex')),
  // 请求头是 JSON 对象，上游 CodeView 是 textMultiLine + wrap_content；
  // 这里按 2 行字段处理（收起 2 行、聚焦展开、自动换行），
  // 声明成 1 行会走单行输入框，既不换行也看不出结构。
  EditFieldDef(key: 'header', label: AppI18n.t('header_label'), maxLines: 2),
  EditFieldDef(key: 'variableComment', label: AppI18n.t('variable_desc')),
  EditFieldDef(key: 'concurrentRate', label: AppI18n.t('concurrency_rate')),
  EditFieldDef(key: 'jsLib', label: AppI18n.t('js_lib'), maxLines: 3),
];

/// 搜索 Tab 字段定义（对应原项目 searchEntities）
final List<EditFieldDef> searchFieldDefs = [
  EditFieldDef(key: 'searchUrl', label: AppI18n.t('search_url'), maxLines: 3),
  EditFieldDef(key: 'checkKeyWord', label: AppI18n.t('check_keyword')),
  EditFieldDef(
    key: 'bookList',
    label: AppI18n.t('book_list_rule'),
    maxLines: 2,
  ),
  EditFieldDef(key: 'name', label: AppI18n.t('book_name_rule')),
  EditFieldDef(key: 'author', label: AppI18n.t('author_rule')),
  EditFieldDef(key: 'kind', label: AppI18n.t('category_rule')),
  EditFieldDef(key: 'wordCount', label: AppI18n.t('word_count_rule')),
  EditFieldDef(key: 'lastChapter', label: AppI18n.t('latest_chapter_rule')),
  EditFieldDef(key: 'intro', label: AppI18n.t('intro_rule'), maxLines: 2),
  EditFieldDef(key: 'coverUrl', label: AppI18n.t('cover_url_rule')),
  EditFieldDef(key: 'bookUrl', label: AppI18n.t('book_url_rule')),
];

/// 发现 Tab 字段定义（对应原项目 exploreEntities）
final List<EditFieldDef> exploreFieldDefs = [
  EditFieldDef(key: 'exploreUrl', label: AppI18n.t('explore_url'), maxLines: 3),
  EditFieldDef(
    key: 'bookList',
    label: AppI18n.t('book_list_rule'),
    maxLines: 2,
  ),
  EditFieldDef(key: 'name', label: AppI18n.t('book_name_rule')),
  EditFieldDef(key: 'author', label: AppI18n.t('author_rule')),
  EditFieldDef(key: 'kind', label: AppI18n.t('category_rule')),
  EditFieldDef(key: 'wordCount', label: AppI18n.t('word_count_rule')),
  EditFieldDef(key: 'lastChapter', label: AppI18n.t('latest_chapter_rule')),
  EditFieldDef(key: 'intro', label: AppI18n.t('intro_rule'), maxLines: 2),
  EditFieldDef(key: 'coverUrl', label: AppI18n.t('cover_url_rule')),
  EditFieldDef(key: 'bookUrl', label: AppI18n.t('book_url_rule')),
];

/// 详情 Tab 字段定义（对应原项目 infoEntities）
final List<EditFieldDef> infoFieldDefs = [
  EditFieldDef(key: 'init', label: AppI18n.t('preprocess_js'), maxLines: 2),
  EditFieldDef(key: 'name', label: AppI18n.t('book_name_rule')),
  EditFieldDef(key: 'author', label: AppI18n.t('author_rule')),
  EditFieldDef(key: 'kind', label: AppI18n.t('category_rule')),
  EditFieldDef(key: 'wordCount', label: AppI18n.t('word_count_rule')),
  EditFieldDef(key: 'lastChapter', label: AppI18n.t('latest_chapter_rule')),
  EditFieldDef(key: 'intro', label: AppI18n.t('intro_rule'), maxLines: 2),
  EditFieldDef(key: 'coverUrl', label: AppI18n.t('cover_url_rule')),
  EditFieldDef(key: 'tocUrl', label: AppI18n.t('toc_url_rule')),
  EditFieldDef(key: 'canReName', label: AppI18n.t('renameable')),
  EditFieldDef(key: 'downloadUrls', label: AppI18n.t('book_download_url_rule')),
];

/// 目录 Tab 字段定义（对应原项目 tocEntities）
final List<EditFieldDef> tocFieldDefs = [
  EditFieldDef(
    key: 'preUpdateJs',
    label: AppI18n.t('preprocess_js'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'chapterList',
    label: AppI18n.t('chapter_list_rule'),
    maxLines: 2,
  ),
  EditFieldDef(key: 'chapterName', label: AppI18n.t('chapter_name_rule')),
  EditFieldDef(key: 'chapterUrl', label: AppI18n.t('chapter_url_rule')),
  EditFieldDef(key: 'formatJs', label: AppI18n.t('format_js'), maxLines: 2),
  EditFieldDef(key: 'isVolume', label: AppI18n.t('is_split_volume')),
  EditFieldDef(key: 'updateTime', label: AppI18n.t('update_time_rule')),
  EditFieldDef(key: 'isVip', label: AppI18n.t('is_vip')),
  EditFieldDef(key: 'isPay', label: AppI18n.t('is_pay')),
  EditFieldDef(key: 'nextTocUrl', label: AppI18n.t('next_page_url_rule')),
];

/// 正文 Tab 字段定义（对应原项目 contentEntities）
final List<EditFieldDef> contentFieldDefs = [
  EditFieldDef(key: 'content', label: AppI18n.t('content_rule'), maxLines: 3),
  EditFieldDef(key: 'title', label: AppI18n.t('title_rule')),
  EditFieldDef(key: 'nextContentUrl', label: AppI18n.t('next_page_url_rule')),
  const EditFieldDef(key: 'webJs', label: 'WebView JS', maxLines: 2),
  EditFieldDef(key: 'sourceRegex', label: AppI18n.t('source_regex')),
  EditFieldDef(
    key: 'replaceRegex',
    label: AppI18n.t('replace_rule'),
    maxLines: 3,
  ),
  EditFieldDef(key: 'imageStyle', label: AppI18n.t('image_style')),
  EditFieldDef(key: 'imageDecode', label: AppI18n.t('image_decrypt')),
  EditFieldDef(key: 'payAction', label: AppI18n.t('pay_action'), maxLines: 2),
];

/// 段评 Tab 字段定义（对应上游 2026/07-09 段评规则全字段）
final List<EditFieldDef> reviewFieldDefs = [
  EditFieldDef(
    key: 'reviewUrl',
    label: AppI18n.t('review_field_reviewUrl'),
    maxLines: 2,
  ),
  EditFieldDef(key: 'avatarRule', label: AppI18n.t('review_field_avatarRule')),
  EditFieldDef(
    key: 'contentRule',
    label: AppI18n.t('review_field_contentRule'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'postTimeRule',
    label: AppI18n.t('review_field_postTimeRule'),
  ),
  EditFieldDef(
    key: 'reviewQuoteUrl',
    label: AppI18n.t('review_field_reviewQuoteUrl'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'voteUpUrl',
    label: AppI18n.t('review_vote_up'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'voteDownUrl',
    label: AppI18n.t('review_vote_down'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'postReviewUrl',
    label: AppI18n.t('post_review_url'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'postQuoteUrl',
    label: AppI18n.t('review_field_postQuoteUrl'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'deleteUrl',
    label: AppI18n.t('delete_review_url'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'reviewSummaryUrl',
    label: AppI18n.t('review_field_reviewSummaryUrl'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'summaryListRule',
    label: AppI18n.t('review_field_summaryListRule'),
    maxLines: 3,
  ),
  EditFieldDef(
    key: 'summaryParagraphIndexRule',
    label: AppI18n.t('review_field_summaryParagraphIndexRule'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'summaryParagraphDataRule',
    label: AppI18n.t('review_field_summaryParagraphDataRule'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'summaryCountRule',
    label: AppI18n.t('review_field_summaryCountRule'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'reviewDetailUrl',
    label: AppI18n.t('review_field_reviewDetailUrl'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'reviewDetailNextPageUrl',
    label: AppI18n.t('review_field_reviewDetailNextPageUrl'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'detailListRule',
    label: AppI18n.t('review_field_detailListRule'),
    maxLines: 3,
  ),
  EditFieldDef(
    key: 'detailIdRule',
    label: AppI18n.t('review_field_detailIdRule'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'detailAvatarRule',
    label: AppI18n.t('review_field_detailAvatarRule'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'detailNameRule',
    label: AppI18n.t('review_field_detailNameRule'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'detailBadgeRule',
    label: AppI18n.t('review_field_detailBadgeRule'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'detailContentRule',
    label: AppI18n.t('review_field_detailContentRule'),
    maxLines: 3,
  ),
  EditFieldDef(
    key: 'replyListRule',
    label: AppI18n.t('review_field_replyListRule'),
    maxLines: 3,
  ),
  EditFieldDef(
    key: 'replyIdRule',
    label: AppI18n.t('review_field_replyIdRule'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'replyAvatarRule',
    label: AppI18n.t('review_field_replyAvatarRule'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'replyNameRule',
    label: AppI18n.t('review_field_replyNameRule'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'replyBadgeRule',
    label: AppI18n.t('review_field_replyBadgeRule'),
    maxLines: 2,
  ),
  EditFieldDef(
    key: 'replyContentRule',
    label: AppI18n.t('review_field_replyContentRule'),
    maxLines: 3,
  ),
];

/// 书源编辑状态
class BookSourceEditState {
  /// 原始书源（用于退出时比较是否有变更）
  final BookSource? originalSource;

  /// 顶部控件状态
  final bool enabled;
  final bool enabledExplore;
  final bool enabledCookieJar;
  final bool enabledReview;
  final int bookSourceType; // 0=默认, 1=音频, 2=图片, 3=文件
  final bool autoComplete;

  /// 各 Tab 字段值（key=字段名, value=字段值）
  final Map<String, String?> sourceFields;
  final Map<String, String?> searchFields;
  final Map<String, String?> exploreFields;
  final Map<String, String?> infoFields;
  final Map<String, String?> tocFields;
  final Map<String, String?> contentFields;
  final Map<String, String?> reviewFields;

  /// 源变量（对应原项目 viewModel.bookSource?.variable）
  final String? sourceVariable;

  const BookSourceEditState({
    this.originalSource,
    this.enabled = true,
    this.enabledExplore = true,
    this.enabledCookieJar = false,
    this.enabledReview = false,
    this.bookSourceType = 0,
    this.autoComplete = false,
    this.sourceFields = const {},
    this.searchFields = const {},
    this.exploreFields = const {},
    this.infoFields = const {},
    this.tocFields = const {},
    this.contentFields = const {},
    this.reviewFields = const {},
    this.sourceVariable,
  });

  /// 是否有变更（对应原项目 finish() 中的比较逻辑）
  bool get hasChanges {
    final current = buildSource();
    return !current.equal(originalSource ?? BookSource());
  }

  /// 从字段映射构建 BookSource（对应原项目 getSource()）
  BookSource buildSource() {
    final source = BookSource();
    source.enabled = enabled;
    source.enabledExplore = enabledExplore;
    source.enabledCookieJar = enabledCookieJar;
    source.bookSourceType = bookSourceType;

    final searchRule = SearchRule();
    final exploreRule = ExploreRule();
    final bookInfoRule = BookInfoRule();
    final contentRule = ContentRule();

    // 基础字段
    for (final entry in sourceFields.entries) {
      final value = _blankToNull(entry.value);
      switch (entry.key) {
        case 'bookSourceUrl':
          source.bookSourceUrl = value ?? '';
        case 'bookSourceName':
          source.bookSourceName = value ?? '';
        case 'bookSourceGroup':
          source.bookSourceGroup = value;
        case 'bookSourceComment':
          source.bookSourceComment = value;
        case 'loginUrl':
          source.loginUrl = value;
        case 'loginUi':
          source.loginUi = value;
        case 'loginCheckJs':
          source.loginCheckJs = value;
        case 'coverDecodeJs':
          source.coverDecodeJs = value;
        case 'bookUrlPattern':
          source.bookUrlPattern = value;
        case 'header':
          source.header = value;
        case 'variableComment':
          source.variableComment = value;
        case 'concurrentRate':
          source.concurrentRate = value;
        case 'jsLib':
          source.jsLib = value;
      }
    }

    // 搜索规则字段
    for (final entry in searchFields.entries) {
      final value = _blankToNull(entry.value);
      switch (entry.key) {
        case 'searchUrl':
          source.searchUrl = value;
        case 'checkKeyWord':
          searchRule.checkKeyWord = value;
        case 'bookList':
          searchRule.bookList = value;
        case 'name':
          searchRule.name = _ruleComplete(value, searchRule.bookList);
        case 'author':
          searchRule.author = _ruleComplete(value, searchRule.bookList);
        case 'kind':
          searchRule.kind = _ruleComplete(value, searchRule.bookList);
        case 'wordCount':
          searchRule.wordCount = _ruleComplete(value, searchRule.bookList);
        case 'lastChapter':
          searchRule.lastChapter = _ruleComplete(value, searchRule.bookList);
        case 'intro':
          searchRule.intro = _ruleComplete(value, searchRule.bookList);
        case 'coverUrl':
          searchRule.coverUrl = _ruleComplete(value, searchRule.bookList, 3);
        case 'bookUrl':
          searchRule.bookUrl = _ruleComplete(value, searchRule.bookList, 2);
      }
    }

    // 发现规则字段
    for (final entry in exploreFields.entries) {
      final value = _blankToNull(entry.value);
      switch (entry.key) {
        case 'exploreUrl':
          source.exploreUrl = value;
        case 'bookList':
          exploreRule.bookList = value;
        case 'name':
          exploreRule.name = _ruleComplete(value, exploreRule.bookList);
        case 'author':
          exploreRule.author = _ruleComplete(value, exploreRule.bookList);
        case 'kind':
          exploreRule.kind = _ruleComplete(value, exploreRule.bookList);
        case 'wordCount':
          exploreRule.wordCount = _ruleComplete(value, exploreRule.bookList);
        case 'lastChapter':
          exploreRule.lastChapter = _ruleComplete(value, exploreRule.bookList);
        case 'intro':
          exploreRule.intro = _ruleComplete(value, exploreRule.bookList);
        case 'coverUrl':
          exploreRule.coverUrl = _ruleComplete(value, exploreRule.bookList, 3);
        case 'bookUrl':
          exploreRule.bookUrl = _ruleComplete(value, exploreRule.bookList, 2);
      }
    }

    // 详情规则字段
    for (final entry in infoFields.entries) {
      final value = _blankToNull(entry.value);
      switch (entry.key) {
        case 'init':
          bookInfoRule.init = value;
        case 'name':
          bookInfoRule.name = _ruleComplete(value, bookInfoRule.init);
        case 'author':
          bookInfoRule.author = _ruleComplete(value, bookInfoRule.init);
        case 'kind':
          bookInfoRule.kind = _ruleComplete(value, bookInfoRule.init);
        case 'wordCount':
          bookInfoRule.wordCount = _ruleComplete(value, bookInfoRule.init);
        case 'lastChapter':
          bookInfoRule.lastChapter = _ruleComplete(value, bookInfoRule.init);
        case 'intro':
          bookInfoRule.intro = _ruleComplete(value, bookInfoRule.init);
        case 'coverUrl':
          bookInfoRule.coverUrl = _ruleComplete(value, bookInfoRule.init, 3);
        case 'tocUrl':
          bookInfoRule.tocUrl = _ruleComplete(value, bookInfoRule.init, 2);
        case 'canReName':
          bookInfoRule.canReName = value;
        case 'downloadUrls':
          bookInfoRule.downloadUrls = _ruleComplete(value, bookInfoRule.init);
      }
    }

    // 目录规则字段（TocRule 使用 final 字段，需通过构造函数创建）
    String? tocPreUpdateJs;
    String? tocChapterList;
    String? tocChapterName;
    String? tocChapterUrl;
    String? tocFormatJs;
    String? tocIsVolume;
    String? tocUpdateTime;
    String? tocIsVip;
    String? tocIsPay;
    String? tocNextTocUrl;
    for (final entry in tocFields.entries) {
      final value = _blankToNull(entry.value);
      switch (entry.key) {
        case 'preUpdateJs':
          tocPreUpdateJs = value;
        case 'chapterList':
          tocChapterList = value;
        case 'chapterName':
          tocChapterName = _ruleComplete(value, tocChapterList);
        case 'chapterUrl':
          tocChapterUrl = _ruleComplete(value, tocChapterList, 2);
        case 'formatJs':
          tocFormatJs = value;
        case 'isVolume':
          tocIsVolume = value;
        case 'updateTime':
          tocUpdateTime = value;
        case 'isVip':
          tocIsVip = value;
        case 'isPay':
          tocIsPay = value;
        case 'nextTocUrl':
          tocNextTocUrl = _ruleComplete(value, tocChapterList, 2);
      }
    }
    final tocRule = TocRule(
      preUpdateJs: tocPreUpdateJs,
      chapterList: tocChapterList,
      chapterName: tocChapterName,
      chapterUrl: tocChapterUrl,
      formatJs: tocFormatJs,
      isVolume: tocIsVolume,
      updateTime: tocUpdateTime,
      isVip: tocIsVip,
      isPay: tocIsPay,
      nextTocUrl: tocNextTocUrl,
    );

    // 正文规则字段
    for (final entry in contentFields.entries) {
      final value = _blankToNull(entry.value);
      switch (entry.key) {
        case 'content':
          contentRule.content = _ruleCompleteType(value);
        case 'title':
          contentRule.title = _ruleCompleteType(value);
        case 'nextContentUrl':
          contentRule.nextContentUrl = _ruleCompleteType(value, type: 2);
        case 'webJs':
          contentRule.webJs = value;
        case 'sourceRegex':
          contentRule.sourceRegex = value;
        case 'replaceRegex':
          contentRule.replaceRegex = value;
        case 'imageStyle':
          contentRule.imageStyle = value;
        case 'imageDecode':
          contentRule.imageDecode = value;
        case 'payAction':
          contentRule.payAction = value;
      }
    }

    source.ruleSearch = searchRule;
    source.ruleExplore = exploreRule;
    source.ruleBookInfo = bookInfoRule;
    source.ruleToc = tocRule;
    source.ruleContent = contentRule;

    // 段评规则字段（对应原项目 BookSourceEditActivity 段评分区）
    final reviewRule = source.ruleReview ?? ReviewRule();
    reviewRule.enabled = enabledReview;
    for (final entry in reviewFields.entries) {
      final value = _blankToNull(entry.value);
      switch (entry.key) {
        case 'reviewUrl':
          reviewRule.reviewUrl = value;
        case 'avatarRule':
          reviewRule.avatarRule = value;
        case 'contentRule':
          reviewRule.contentRule = value;
        case 'postTimeRule':
          reviewRule.postTimeRule = value;
        case 'reviewQuoteUrl':
          reviewRule.reviewQuoteUrl = value;
        case 'voteUpUrl':
          reviewRule.voteUpUrl = value;
        case 'voteDownUrl':
          reviewRule.voteDownUrl = value;
        case 'postReviewUrl':
          reviewRule.postReviewUrl = value;
        case 'postQuoteUrl':
          reviewRule.postQuoteUrl = value;
        case 'deleteUrl':
          reviewRule.deleteUrl = value;
        case 'reviewSummaryUrl':
          reviewRule.reviewSummaryUrl = value;
        case 'summaryListRule':
          reviewRule.summaryListRule = value;
        case 'summaryParagraphIndexRule':
          reviewRule.summaryParagraphIndexRule = value;
        case 'summaryParagraphDataRule':
          reviewRule.summaryParagraphDataRule = value;
        case 'summaryCountRule':
          reviewRule.summaryCountRule = value;
        case 'reviewDetailUrl':
          reviewRule.reviewDetailUrl = value;
        case 'reviewDetailNextPageUrl':
          reviewRule.reviewDetailNextPageUrl = value;
        case 'detailListRule':
          reviewRule.detailListRule = value;
        case 'detailIdRule':
          reviewRule.detailIdRule = value;
        case 'detailAvatarRule':
          reviewRule.detailAvatarRule = value;
        case 'detailNameRule':
          reviewRule.detailNameRule = value;
        case 'detailBadgeRule':
          reviewRule.detailBadgeRule = value;
        case 'detailContentRule':
          reviewRule.detailContentRule = value;
        case 'replyListRule':
          reviewRule.replyListRule = value;
        case 'replyIdRule':
          reviewRule.replyIdRule = value;
        case 'replyAvatarRule':
          reviewRule.replyAvatarRule = value;
        case 'replyNameRule':
          reviewRule.replyNameRule = value;
        case 'replyBadgeRule':
          reviewRule.replyBadgeRule = value;
        case 'replyContentRule':
          reviewRule.replyContentRule = value;
      }
    }
    source.ruleReview = reviewRule;

    // 应用源变量（对应原项目 viewModel.bookSource?.variable）
    source.setVariable(sourceVariable);

    return source;
  }

  /// 规则自动补全（对应原项目 viewModel.ruleComplete()）
  String? _ruleComplete(String? rule, [String? preRule, int type = 1]) {
    if (autoComplete) {
      return RuleComplete.autoComplete(rule, preRule: preRule, type: type);
    }
    return rule;
  }

  /// 规则自动补全 - 仅指定类型（用于正文规则等无 preRule 的场景）
  String? _ruleCompleteType(String? rule, {int type = 1}) {
    if (autoComplete) {
      return RuleComplete.autoComplete(rule, type: type);
    }
    return rule;
  }

  /// 空字符串转 null
  static String? _blankToNull(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value;
  }

  BookSourceEditState copyWith({
    BookSource? originalSource,
    bool? enabled,
    bool? enabledExplore,
    bool? enabledCookieJar,
    bool? enabledReview,
    int? bookSourceType,
    bool? autoComplete,
    Map<String, String?>? sourceFields,
    Map<String, String?>? searchFields,
    Map<String, String?>? exploreFields,
    Map<String, String?>? infoFields,
    Map<String, String?>? tocFields,
    Map<String, String?>? contentFields,
    Map<String, String?>? reviewFields,
    String? sourceVariable,
    bool clearSourceVariable = false,
  }) {
    return BookSourceEditState(
      originalSource: originalSource ?? this.originalSource,
      enabled: enabled ?? this.enabled,
      enabledExplore: enabledExplore ?? this.enabledExplore,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      enabledReview: enabledReview ?? this.enabledReview,
      bookSourceType: bookSourceType ?? this.bookSourceType,
      autoComplete: autoComplete ?? this.autoComplete,
      sourceFields: sourceFields ?? this.sourceFields,
      searchFields: searchFields ?? this.searchFields,
      exploreFields: exploreFields ?? this.exploreFields,
      infoFields: infoFields ?? this.infoFields,
      tocFields: tocFields ?? this.tocFields,
      contentFields: contentFields ?? this.contentFields,
      sourceVariable: clearSourceVariable
          ? null
          : (sourceVariable ?? this.sourceVariable),
    );
  }
}

/// 书源编辑 Notifier - 对应原 Android 项目的 BookSourceEditViewModel.kt
///
/// 改为 family：以 sourceUrl 为 key，每个书源一份独立实例与 state，
/// 编辑 B 书源不会先渲染出 A 书源的字段。autoDispose 使页面关闭即释放。
@Riverpod()
class BookSourceEditViewModel extends _$BookSourceEditViewModel {
  /// family 参数：被编辑的书源地址
  late final String? _sourceUrl;

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  BookSourceEditState build(String? sourceUrl) {
    _sourceUrl = sourceUrl;
    return const BookSourceEditState();
  }

  /// 初始化数据（对应原项目 initData）
  Future<void> initData() async {
    final sourceUrl = _sourceUrl;
    if (sourceUrl == null || sourceUrl.isEmpty) {
      // 新建书源
      final newSource = BookSource();
      state = BookSourceEditState(
        originalSource: _deepCopy(newSource),
        enabled: newSource.enabled,
        enabledExplore: newSource.enabledExplore,
        enabledCookieJar: newSource.enabledCookieJar,
        bookSourceType: newSource.bookSourceType,
        sourceFields: _populateSourceFields(newSource),
        searchFields: _populateSearchFields(newSource),
        exploreFields: _populateExploreFields(newSource),
        infoFields: _populateInfoFields(newSource),
        tocFields: _populateTocFields(newSource),
        contentFields: _populateContentFields(newSource),
        reviewFields: _populateReviewFields(newSource),
      );
      return;
    }

    // 无需手动重置：改为 family 后本实例就是这个 sourceUrl 专属的，
    // build() 返回的已是初始状态。
    try {
      final source = await _appDb.bookSourceDao.getBookSource(sourceUrl);
      if (source != null) {
        loadSource(source);
      }
    } catch (e) {
      CrashHandler().talker.warning(
        AppI18n.tFormat('load_book_source_failed_arg', [e]),
      );
    }
  }

  /// 从 BookSource 填充字段映射（对应原项目 upSourceView）
  void loadSource(BookSource source) {
    state = BookSourceEditState(
      originalSource: _deepCopy(source),
      enabled: source.enabled,
      enabledExplore: source.enabledExplore,
      enabledCookieJar: source.enabledCookieJar,
      enabledReview: source.ruleReview?.enabled ?? false,
      bookSourceType: source.bookSourceType,
      sourceFields: _populateSourceFields(source),
      searchFields: _populateSearchFields(source),
      exploreFields: _populateExploreFields(source),
      infoFields: _populateInfoFields(source),
      tocFields: _populateTocFields(source),
      contentFields: _populateContentFields(source),
      reviewFields: _populateReviewFields(source),
      sourceVariable: source.getVariable(),
    );
  }

  /// 深拷贝 BookSource（用于原始书源比较）
  BookSource _deepCopy(BookSource source) {
    return BookSource.fromJson(source.toJson());
  }

  /// 填充基础字段
  Map<String, String?> _populateSourceFields(BookSource bs) {
    return {
      'bookSourceUrl': bs.bookSourceUrl,
      'bookSourceName': bs.bookSourceName,
      'bookSourceGroup': bs.bookSourceGroup,
      'bookSourceComment': bs.bookSourceComment,
      'loginUrl': bs.loginUrl,
      'loginUi': bs.loginUi,
      'loginCheckJs': bs.loginCheckJs,
      'coverDecodeJs': bs.coverDecodeJs,
      'bookUrlPattern': bs.bookUrlPattern,
      'header': bs.header,
      'variableComment': bs.variableComment,
      'concurrentRate': bs.concurrentRate,
      'jsLib': bs.jsLib,
    };
  }

  /// 填充搜索规则字段
  Map<String, String?> _populateSearchFields(BookSource bs) {
    final sr = bs.getSearchRule();
    return {
      'searchUrl': bs.searchUrl,
      'checkKeyWord': sr.checkKeyWord,
      'bookList': sr.bookList,
      'name': sr.name,
      'author': sr.author,
      'kind': sr.kind,
      'wordCount': sr.wordCount,
      'lastChapter': sr.lastChapter,
      'intro': sr.intro,
      'coverUrl': sr.coverUrl,
      'bookUrl': sr.bookUrl,
    };
  }

  /// 填充发现规则字段
  Map<String, String?> _populateExploreFields(BookSource bs) {
    final er = bs.getExploreRule();
    return {
      'exploreUrl': bs.exploreUrl,
      'bookList': er.bookList,
      'name': er.name,
      'author': er.author,
      'kind': er.kind,
      'wordCount': er.wordCount,
      'lastChapter': er.lastChapter,
      'intro': er.intro,
      'coverUrl': er.coverUrl,
      'bookUrl': er.bookUrl,
    };
  }

  /// 填充详情规则字段
  Map<String, String?> _populateInfoFields(BookSource bs) {
    final ir = bs.getBookInfoRule();
    return {
      'init': ir.init,
      'name': ir.name,
      'author': ir.author,
      'kind': ir.kind,
      'wordCount': ir.wordCount,
      'lastChapter': ir.lastChapter,
      'intro': ir.intro,
      'coverUrl': ir.coverUrl,
      'tocUrl': ir.tocUrl,
      'canReName': ir.canReName,
      'downloadUrls': ir.downloadUrls,
    };
  }

  /// 填充目录规则字段
  Map<String, String?> _populateTocFields(BookSource bs) {
    final tr = bs.getTocRule();
    return {
      'preUpdateJs': tr.preUpdateJs,
      'chapterList': tr.chapterList,
      'chapterName': tr.chapterName,
      'chapterUrl': tr.chapterUrl,
      'formatJs': tr.formatJs,
      'isVolume': tr.isVolume,
      'updateTime': tr.updateTime,
      'isVip': tr.isVip,
      'isPay': tr.isPay,
      'nextTocUrl': tr.nextTocUrl,
    };
  }

  /// 填充正文规则字段
  Map<String, String?> _populateContentFields(BookSource bs) {
    final cr = bs.getContentRule();
    return {
      'content': cr.content,
      'title': cr.title,
      'nextContentUrl': cr.nextContentUrl,
      'webJs': cr.webJs,
      'sourceRegex': cr.sourceRegex,
      'replaceRegex': cr.replaceRegex,
      'imageStyle': cr.imageStyle,
      'imageDecode': cr.imageDecode,
      'payAction': cr.payAction,
    };
  }

  /// 填充段评规则字段
  Map<String, String?> _populateReviewFields(BookSource bs) {
    final rr = bs.ruleReview;
    if (rr == null) return const {};
    return {
      'reviewUrl': rr.reviewUrl,
      'avatarRule': rr.avatarRule,
      'contentRule': rr.contentRule,
      'postTimeRule': rr.postTimeRule,
      'reviewQuoteUrl': rr.reviewQuoteUrl,
      'voteUpUrl': rr.voteUpUrl,
      'voteDownUrl': rr.voteDownUrl,
      'postReviewUrl': rr.postReviewUrl,
      'postQuoteUrl': rr.postQuoteUrl,
      'deleteUrl': rr.deleteUrl,
      'reviewSummaryUrl': rr.reviewSummaryUrl,
      'summaryListRule': rr.summaryListRule,
      'summaryParagraphIndexRule': rr.summaryParagraphIndexRule,
      'summaryParagraphDataRule': rr.summaryParagraphDataRule,
      'summaryCountRule': rr.summaryCountRule,
      'reviewDetailUrl': rr.reviewDetailUrl,
      'reviewDetailNextPageUrl': rr.reviewDetailNextPageUrl,
      'detailListRule': rr.detailListRule,
      'detailIdRule': rr.detailIdRule,
      'detailAvatarRule': rr.detailAvatarRule,
      'detailNameRule': rr.detailNameRule,
      'detailBadgeRule': rr.detailBadgeRule,
      'detailContentRule': rr.detailContentRule,
      'replyListRule': rr.replyListRule,
      'replyIdRule': rr.replyIdRule,
      'replyAvatarRule': rr.replyAvatarRule,
      'replyNameRule': rr.replyNameRule,
      'replyBadgeRule': rr.replyBadgeRule,
      'replyContentRule': rr.replyContentRule,
    };
  }

  // ==================== 字段更新方法 ====================

  /// 更新基础字段
  void updateSourceField(String key, String? value) {
    final newFields = Map<String, String?>.from(state.sourceFields);
    newFields[key] = value;
    state = state.copyWith(sourceFields: newFields);
  }

  /// 更新搜索规则字段
  void updateSearchField(String key, String? value) {
    final newFields = Map<String, String?>.from(state.searchFields);
    newFields[key] = value;
    state = state.copyWith(searchFields: newFields);
  }

  /// 更新发现规则字段
  void updateExploreField(String key, String? value) {
    final newFields = Map<String, String?>.from(state.exploreFields);
    newFields[key] = value;
    state = state.copyWith(exploreFields: newFields);
  }

  /// 更新详情规则字段
  void updateInfoField(String key, String? value) {
    final newFields = Map<String, String?>.from(state.infoFields);
    newFields[key] = value;
    state = state.copyWith(infoFields: newFields);
  }

  /// 更新目录规则字段
  void updateTocField(String key, String? value) {
    final newFields = Map<String, String?>.from(state.tocFields);
    newFields[key] = value;
    state = state.copyWith(tocFields: newFields);
  }

  /// 更新正文规则字段
  void updateContentField(String key, String? value) {
    final newFields = Map<String, String?>.from(state.contentFields);
    newFields[key] = value;
    state = state.copyWith(contentFields: newFields);
  }

  /// 更新段评规则字段
  void updateReviewField(String key, String? value) {
    final newFields = Map<String, String?>.from(state.reviewFields);
    newFields[key] = value;
    state = state.copyWith(reviewFields: newFields);
  }

  /// 切换段评启用状态（对应原项目 ruleReview.enabled）
  void toggleEnabledReview(bool value) {
    state = state.copyWith(enabledReview: value);
  }

  /// 切换启用状态
  void toggleEnabled(bool value) {
    state = state.copyWith(enabled: value);
  }

  /// 切换发现启用状态
  void toggleEnabledExplore(bool value) {
    state = state.copyWith(enabledExplore: value);
  }

  /// 切换 Cookie 自动保存
  void toggleEnabledCookieJar(bool value) {
    state = state.copyWith(enabledCookieJar: value);
  }

  /// 更新书源类型
  void updateBookSourceType(int type) {
    state = state.copyWith(bookSourceType: type);
  }

  /// 切换自动补全
  void toggleAutoComplete() {
    state = state.copyWith(autoComplete: !state.autoComplete);
  }

  // ==================== 业务方法 ====================

  /// 在 UI 上显示错误提示（对应原项目 context.toastOnUi）
  void _toastOnUi(String message) {
    final context = navigatorKey.currentContext;
    if (context != null) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
    }
  }

  /// 保存书源（对应原项目 save Line 52-83）
  Future<BookSource?> save() async {
    try {
      final source = state.buildSource();

      // 验证必填字段（对应原项目 throw NoStackTraceException(context.getString(R.string.non_null_name_url))）
      if (source.bookSourceUrl.isEmpty || source.bookSourceName.isEmpty) {
        throw NoStackTraceException(AppI18n.t('non_null_name_url'));
      }

      // 更新时间戳
      final oldSource = state.originalSource ?? BookSource();
      if (!source.equal(oldSource)) {
        source.lastUpdateTime = DateTime.now().millisecondsSinceEpoch;
        // exploreUrl 变更时清除发现分类缓存（对应原项目 Line 59-61）
        if (oldSource.exploreUrl != source.exploreUrl) {
          await oldSource.clearExploreKindsCache();
        }
        // jsLib 变更时清除共享 JS 作用域（对应原项目 Line 62-64）
        if (oldSource.jsLib != source.jsLib) {
          await SharedJsScope.remove(oldSource.jsLib);
          // 同时销毁本书源的持久作用域：其中的 jsLib 已是旧版本
          await oldSource.disposeExploreScope();
        }
        // exploreUrl 变更同样要销毁持久作用域，避免用旧脚本环境执行
        if (oldSource.exploreUrl != source.exploreUrl) {
          await oldSource.disposeExploreScope();
        }
      }

      // 处理旧书源（对应原项目 Line 66-73）
      if (oldSource.bookSourceUrl.isNotEmpty) {
        if (oldSource.bookSourceUrl != source.bookSourceUrl) {
          // URL 变更时，使用 SourceHelp.deleteBookSource 删除旧书源
          // （对应原项目 Line 68: SourceHelp.deleteBookSource(it.bookSourceUrl)）
          await SourceHelp.deleteBookSource(oldSource.bookSourceUrl);
        } else {
          // URL 未变更时，先删除旧记录再插入（对应原项目 Line 70-71）
          await _appDb.bookSourceDao.deleteBookSource(oldSource);
          SourceConfig.removeSource(oldSource.bookSourceUrl);
        }
      }

      await _appDb.bookSourceDao.insertBookSource(bookSource: source);

      // 更新原始书源为当前保存的书源（深拷贝）
      state = state.copyWith(
        originalSource: BookSource.fromJson(source.toJson()),
      );

      return source;
    } catch (e) {
      // 对应原项目 onError: context.toastOnUi(it.localizedMessage)
      _toastOnUi(e is NoStackTraceException ? e.message : e.toString());
      CrashHandler().talker.error(
        AppI18n.tFormat('save_book_source_failed_arg', [e]),
      );
      return null;
    }
  }

  /// 从剪贴板粘贴书源（对应原项目 pasteSource）
  Future<BookSource?> pasteSource() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text;
      // 对应原项目 throw NoStackTraceException("剪贴板为空")
      if (text == null || text.trim().isEmpty) {
        throw NoStackTraceException(AppI18n.t('clipboard_empty'));
      }

      final source = await importSource(text);
      if (source != null) {
        loadSource(source);
        return source;
      }
      return null;
    } catch (e) {
      // 对应原项目 onError: context.toastOnUi(it.localizedMessage ?: "Error")
      _toastOnUi(e is NoStackTraceException ? e.message : e.toString());
      CrashHandler().talker.warning(
        AppI18n.tFormat('paste_book_source_failed_arg', [e]),
      );
      return null;
    }
  }

  /// 导入书源（对应原项目 importSource Line 110-138）
  ///
  /// 支持三种格式：
  /// 1. URL 导入：text 为绝对 URL 时先下载远程内容再解析
  /// 2. 旧格式兼容：检测 ruleSearchUrl 或 ruleFindUrl 字段，调用转换
  /// 3. 标准 JSON：直接解析
  Future<BookSource?> importSource(String text) async {
    final trimmed = text.trim();
    try {
      // 1. URL 导入（对应原项目 text.isAbsUrl()）
      if (_isAbsUrl(trimmed)) {
        final remoteContent = await _downloadFromUrl(trimmed);
        if (remoteContent != null && remoteContent.isNotEmpty) {
          return await importSource(remoteContent);
        }
        return null;
      }

      // 2. JSON 数组格式
      if (trimmed.startsWith('[')) {
        final list = jsonDecode(trimmed) as List<dynamic>;
        if (list.isEmpty) return null;

        final firstItem = list[0];
        if (firstItem is! Map<String, dynamic>) return null;

        // 检测旧格式（对应原项目 Line 118: text.contains("ruleSearchUrl") || text.contains("ruleFindUrl")）
        if (trimmed.contains('ruleSearchUrl') ||
            trimmed.contains('ruleFindUrl')) {
          return ImportOldData.fromOldBookSource(firstItem);
        }

        return BookSource.fromJson(firstItem);
      }

      // 3. JSON 对象格式
      if (trimmed.startsWith('{')) {
        final json = jsonDecode(trimmed) as Map<String, dynamic>;

        // 检测旧格式（对应原项目 Line 128-129）
        if (trimmed.contains('ruleSearchUrl') ||
            trimmed.contains('ruleFindUrl')) {
          return ImportOldData.fromOldBookSource(json);
        }

        return BookSource.fromJson(json);
      }

      // 其他格式不支持
      // 对应原项目 else -> throw NoStackTraceException("格式不对")
      throw NoStackTraceException(AppI18n.t('wrong_format'));
    } catch (e) {
      // 对应原项目 onError: context.toastOnUi(it.localizedMessage ?: "Error")
      _toastOnUi(e is NoStackTraceException ? e.message : e.toString());
      CrashHandler().talker.warning(
        AppI18n.tFormat('import_book_source_parse_failed_arg', [e]),
      );
    }
    return null;
  }

  /// 判断是否为绝对 URL（对应原项目 BookSourceEditViewModel.kt Line 112: text.isAbsUrl()）
  ///
  /// 注意 http/https 前缀判断是**大小写不敏感**的（StringExtensions.kt Line 36-39）。
  static bool _isAbsUrl(String text) => text.isAbsUrl();

  /// 从 URL 下载内容（对应原项目 okHttpClient.newCallStrResponse）
  static Future<String?> _downloadFromUrl(String url) async {
    try {
      final dio = HttpHelper().dio;
      final response = await dio.get<String>(
        url,
        options: Options(responseType: ResponseType.plain),
      );
      return response.data;
    } catch (e) {
      CrashHandler().talker.warning(
        AppI18n.tFormat('url_import_download_failed_arg', [e]),
      );
      return null;
    }
  }

  /// 清除 Cookie（对应原项目 clearCookie）
  void clearCookie(String url) {
    try {
      cookieStore.removeCookie(url);
      CrashHandler().talker.info(AppI18n.tFormat('clear_cookie_arg', [url]));
    } catch (e) {
      CrashHandler().talker.error('clearCookie error: $e');
    }
  }

  /// 获取当前 loginUrl（用于菜单显示判断）
  String? get loginUrl => state.sourceFields['loginUrl'];

  /// 构建当前书源（对应原项目 getSource()）
  BookSource buildCurrentSource() => state.buildSource();

  /// 更新源变量（对应原项目 viewModel.bookSource?.setVariable(variable)）
  void updateSourceVariable(String? variable) {
    state = state.copyWith(
      sourceVariable: variable,
      clearSourceVariable: variable == null,
    );
  }
}
