/// 内容处理器 - 对应原项目 io.legado.app.help.book.ContentProcessor
///
/// 负责书籍内容的处理和净化：
/// - 去除重复标题
/// - 简繁转换
/// - 替换规则应用
/// - 段落缩进处理
/// - 重新分段（通过 ContentHelp.reSegment 实现）
library;

import 'dart:async';
import 'dart:collection';

import 'package:legado_flutter/constants/app_log.dart';

import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart' as chapter_entities;
import '../../data/entities/replace_rule.dart' as replace_rule;
import '../../data/app_database.dart'; // 导入 appDb 全局变量
import '../../utils/string_utils.dart';
import '../../utils/chinese_utils.dart';
import '../../utils/regex_extensions.dart'; // RegexExtensions
import '../../exceptions/regex_timeout_exception.dart'; // RegexTimeoutException
import '../config/app_config.dart';
import '../config/read_book_config.dart';
import 'book_content.dart';
import 'book_help.dart';
import 'content_help.dart'; // 导入 ContentHelp

/// 内容处理器（单例缓存管理）
class ContentProcessor {
  /// 日志标签
  static const String tag = 'ContentProcessor';

  // ==================== 单例管理 ====================

  /// 缓存最大容量（LRU 策略）
  ///
  /// 原项目使用 `WeakReference<ContentProcessor>`，可在内存不足时自动回收。
  /// Dart 没有 WeakReference（Expando 无法迭代且 key 必须为对象），
  /// 因此采用 LRU 策略限制缓存大小，避免内存泄漏。
  static const int _maxCacheSize = 20;

  /// 使用 LinkedHashMap 维护访问顺序，实现 LRU 缓存
  ///
  /// LinkedHashMap 在访问时（通过 remove + 重新写入）可维护最近访问顺序，
  /// 超过 [_maxCacheSize] 时移除最旧（最久未使用）的条目。
  static final LinkedHashMap<String, ContentProcessor> _processors =
      LinkedHashMap<String, ContentProcessor>();

  /// Android 8.0-8.1 特殊处理标志
  static const bool isAndroid8 = false;

  /// 获取内容处理器实例（带缓存）
  static ContentProcessor get(Book book) {
    return getByName(book.name, book.origin);
  }

  /// 根据书名和来源获取处理器
  ///
  /// 对应原项目 ContentProcessor.getByName，原项目的 upReplaceRules() 和
  /// upRemoveSameTitle() 都是同步方法，因此这里返回未初始化的处理器，
  /// 调用方需在使用前 await init()。或者使用 getAsync 获取已初始化的处理器。
  static ContentProcessor getByName(String bookName, String bookOrigin) {
    final key = '$bookName$bookOrigin';
    var processor = _processors.remove(key);

    if (processor == null) {
      processor = ContentProcessor._(bookName, bookOrigin);
      // 首次创建时异步初始化替换规则和缓存
      // 对应原项目 init 块中的 upReplaceRules() 和 upRemoveSameTitle()
      // 注意：原项目这些方法是同步的，Dart 中数据库操作是异步的
      processor.init();
    }

    // 重新写入以更新访问顺序（LRU 策略：最近访问的放在末尾）
    _processors[key] = processor;

    // 超过最大容量时移除最旧的条目（LRU 淘汰）
    _evictIfNeed();

    return processor;
  }

  /// 异步获取已初始化的处理器（推荐方式）
  ///
  /// 对应原项目 ContentProcessor.get(book)，确保规则已加载完成。
  static Future<ContentProcessor> getAsync(Book book) async {
    final key = '${book.name}${book.origin}';
    var processor = _processors.remove(key);

    if (processor == null) {
      processor = ContentProcessor._(book.name, book.origin);
      await processor.init();
    }

    _processors[key] = processor;
    _evictIfNeed();

    return processor;
  }

  /// LRU 淘汰：超过最大容量时移除最旧的条目
  static void _evictIfNeed() {
    while (_processors.length > _maxCacheSize) {
      _processors.remove(_processors.keys.first);
    }
  }

  /// 清除所有缓存（对应原项目 WeakReference 在内存不足时的回收）
  ///
  /// 在适当时机调用，如书籍关闭、内存警告时，释放缓存资源。
  static void clearCache() {
    _processors.clear();
  }

  /// 移除指定书籍的缓存
  static void removeCache(String bookName, String bookOrigin) {
    _processors.remove('$bookName$bookOrigin');
  }

  /// 更新所有处理器的替换规则
  static Future<void> updateAllReplaceRules() async {
    for (final processor in _processors.values) {
      await processor._updateReplaceRules();
    }
  }

  // ==================== 实例字段 ====================

  final String _bookName;
  final String _bookOrigin;

  /// 获取书名（对应原项目 bookName）
  String get bookName => _bookName;

  /// 获取来源（对应原项目 bookOrigin）
  String get bookOrigin => _bookOrigin;

  /// 标题替换规则列表
  final List<replace_rule.ReplaceRule> _titleReplaceRules = [];

  /// 正文替换规则列表
  final List<replace_rule.ReplaceRule> _contentReplaceRules = [];

  /// 已去除重复标题的章节文件缓存
  final Set<String> removeSameTitleCache = {};

  ContentProcessor._(this._bookName, this._bookOrigin);

  // ==================== 异步初始化 ====================

  /// 异步初始化（推荐方式）
  Future<void> init() async {
    await _updateReplaceRules();
    await _updateRemoveSameTitle();
  }

  /// 更新替换规则（对应原项目 ContentProcessor.upReplaceRules Line 547）
  ///
  /// 从数据库重新加载替换规则，用于替换规则修改后刷新
  Future<void> upReplaceRules() async {
    await _updateReplaceRules();
  }

  // ==================== 私有方法 ====================

  /// 更新替换规则
  Future<void> _updateReplaceRules() async {
    // 清除旧规则
    _titleReplaceRules.clear();
    _contentReplaceRules.clear();

    // 从数据库加载新规则
    try {
      final titleRules = await appDb.replaceRuleDao.findEnabledByTitleScope(
        _bookName,
        _bookOrigin,
      );
      final contentRules = await appDb.replaceRuleDao.findEnabledByContentScope(
        _bookName,
        _bookOrigin,
      );

      _titleReplaceRules.addAll(titleRules);
      _contentReplaceRules.addAll(contentRules);
    } catch (e) {
      AppLog().put('加载替换规则失败', error: e);
    }
  }

  /// 更新去除重复标题缓存
  Future<void> _updateRemoveSameTitle() async {
    try {
      // 从 BookDao 查询书籍（使用 appDb 全局变量，对齐原项目）
      final book = await appDb.bookDao.getBookByOrigin(_bookName, _bookOrigin);
      if (book == null) return;

      // 获取章节文件列表
      final files = await BookHelp.getChapterFiles(book);

      // 过滤出以 "nr" 结尾的文件
      removeSameTitleCache.clear();
      removeSameTitleCache.addAll(files.where((file) => file.endsWith('nr')));
    } catch (e) {
      AppLog().put('更新去除重复标题缓存失败', error: e);
    }
  }

  // ==================== 公共方法 ====================

  /// 获取标题替换规则
  List<replace_rule.ReplaceRule> getTitleReplaceRules() {
    return List.unmodifiable(_titleReplaceRules);
  }

  /// 获取正文替换规则
  List<replace_rule.ReplaceRule> getContentReplaceRules() {
    return List.unmodifiable(_contentReplaceRules);
  }

  /// 处理章节内容
  ///
  /// [book] 书籍对象
  /// [chapter] 章节对象
  /// [content] 原始内容
  /// [includeTitle] 是否包含标题
  /// [useReplace] 是否使用替换规则
  /// [chineseConvert] 是否进行简繁转换
  /// [reSegment] 是否重新分段（通过 ContentHelp.reSegment 实现）
  ///
  /// 返回处理后的BookContent对象
  Future<BookContent> getContent(
    Book book,
    chapter_entities.BookChapter chapter,
    String content, {
    bool includeTitle = true,
    bool useReplace = true,
    bool chineseConvert = true,
    bool reSegment = true,
  }) async {
    var mContent = content;
    var sameTitleRemoved = false;
    List<replace_rule.ReplaceRule>? effectiveReplaceRules;

    if (content != 'null') {
      // ==================== 1. 去除重复标题 ====================
      // 生成章节文件名（对应原项目 Line 105: chapter.getFileName("nr")）
      final fileName = chapter.getFileName(suffix: 'nr');

      if (!removeSameTitleCache.contains(fileName)) {
        try {
          // 第一次尝试：使用原始章节标题
          final escapedName = StringUtils.escapeRegex(book.name);
          var escapedTitle = StringUtils.escapeRegex(
            chapter.title,
          ).replaceAll(RegExp(r'\s+'), r'\\s*');

          // 构建正则表达式模式（对应原项目 Line 109）
          // 使用 unicode 模式以支持 \p{P} Unicode 标点属性转义
          var pattern = RegExp(
            '^(\\s|\\p{P}|$escapedName)*$escapedTitle(\\s)*',
            unicode: true,
          );
          var matcher = pattern.firstMatch(mContent);

          if (matcher != null) {
            mContent = mContent.substring(matcher.end);
            sameTitleRemoved = true;
          } else if (useReplace && book.getUseReplaceRule()) {
            // 第二次尝试：使用替换后的标题
            // 直接调用 chapter.getDisplayTitle()（对齐原项目 BookChapter.getDisplayTitle）
            escapedTitle = StringUtils.escapeRegex(
              chapter.getDisplayTitle(
                replaceRules: _titleReplaceRules,
                useReplace: true,
                chineseConvert: false,
              ),
            ).replaceAll(RegExp(r'\s+'), r'\\s*');

            // 构建正则表达式模式（对应原项目 Line 121）
            pattern = RegExp(
              '^(\\s|\\p{P}|$escapedName)*$escapedTitle(\\s)*',
              unicode: true,
            );
            matcher = pattern.firstMatch(mContent);

            if (matcher != null) {
              mContent = mContent.substring(matcher.end);
              sameTitleRemoved = true;
            }
          }
        } catch (e) {
          // 记录日志：去除重复标题出错
          AppLog().put('去除重复标题出错', error: e);
        }
      }

      // ==================== 2. 重新分段 ====================
      if (reSegment && book.getReSegment()) {
        // 使用 ContentHelp.reSegment 进行段落重排
        mContent = ContentHelp.reSegment(mContent, chapter.title);
      }

      // ==================== 3. 简繁转换 ====================
      if (chineseConvert) {
        try {
          final converterType = AppConfig.instance.chineseConverterType;
          if (converterType == 1) {
            // 繁体转简体
            mContent = ChineseUtils.t2s(mContent);
          } else if (converterType == 2) {
            // 简体转繁体
            mContent = ChineseUtils.s2t(mContent);
          }
        } catch (e) {
          // 简繁转换出错
          AppLog().put('简繁转换出错', error: e);
        }
      }

      // ==================== 4. 替换净化 ====================
      if (useReplace && book.getUseReplaceRule()) {
        effectiveReplaceRules = [];

        // 先trim每一行
        mContent = mContent.split('\n').map((line) => line.trim()).join('\n');

        // 应用每个替换规则
        for (final item in _contentReplaceRules) {
          if (item.pattern.isEmpty) {
            continue;
          }

          try {
            String tmp;

            if (item.isRegex) {
              // 正则替换（带超时保护和 @js: 支持，对齐原项目 item.getValidTimeoutMillisecond()）
              // 复用项目已有的 RegexExtensions.replaceWithTimeout（支持 @js: 前缀和超时）
              tmp = await RegexExtensions.replaceWithTimeout(
                mContent,
                item.regex,
                item.replacement,
                timeout: item.getValidTimeoutMillisecond(),
              );
            } else {
              // 普通文本替换
              tmp = mContent.replaceAll(item.pattern, item.replacement);
            }

            // 如果内容有变化，记录生效的规则
            if (mContent != tmp) {
              effectiveReplaceRules.add(item);
              mContent = tmp;
            }
          } on RegexTimeoutException {
            // 超时异常，禁用规则（对齐原项目 RegexTimeoutException 处理）
            item.isEnabled = false;
            // 异步更新数据库（不阻塞当前流程）
            _updateReplaceRuleAsync(item);
            // 对齐原项目: mContent = item.name + e.stackTraceStr
            mContent = '${item.name}\n替换超时,3秒后还未结束将重启应用\n替换规则${item.pattern}\n替换内容:$mContent';
          } catch (e) {
            // 其他异常，记录日志（对齐原项目 AppLog.put + toastOnUi）
            AppLog().put(
              '替换净化: 规则 ${item.name}替换出错.\n$mContent',
              error: e,
              toast: true,
            );
          }
        }
      }
    }

    // ==================== 5. 重新添加标题 ====================
    if (includeTitle) {
      // 直接调用 chapter.getDisplayTitle()（对齐原项目 BookChapter.getDisplayTitle）
      final displayTitle = chapter.getDisplayTitle(
        replaceRules: _titleReplaceRules,
        useReplace: useReplace && book.getUseReplaceRule(),
      );
      mContent = '$displayTitle\n$mContent';
    }

    // ==================== 6. Android 8 特殊处理 ====================
    if (isAndroid8) {
      mContent = mContent.replaceAll('\u00A0', ' ');
    }

    // ==================== 7. 分段和缩进处理 ====================
    final contents = <String>[];
    final paragraphs = mContent.split('\n');

    for (final str in paragraphs) {
      // trim空白字符和全角空格
      final paragraph = str
          .replaceAll(RegExp(r'^[\s\u3000]+'), '')
          .replaceAll(RegExp(r'[\s\u3000]+$'), '');

      if (paragraph.isNotEmpty) {
        if (contents.isEmpty && includeTitle) {
          // 第一段（标题）不加缩进
          contents.add(paragraph);
        } else {
          // 其他段落添加缩进
          final indent = ReadBookConfig.instance.paragraphIndent;
          contents.add('$indent$paragraph');
        }
      }
    }

    return BookContent(
      sameTitleRemoved: sameTitleRemoved,
      contents: contents,
      effectiveReplaceRules: effectiveReplaceRules,
    );
  }

  // ==================== 辅助方法 ====================

  /// 异步更新替换规则（用于超时情况）
  void _updateReplaceRuleAsync(replace_rule.ReplaceRule rule) {
    // 异步执行，不阻塞当前流程
    Future.microtask(() async {
      try {
        // 使用 appDb 全局变量（对齐原项目）
        await appDb.replaceRuleDao.updateReplaceRule(replaceRule: rule);
      } catch (e) {
        AppLog().put('更新替换规则失败', error: e);
      }
    });
  }
}
