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

import 'package:legava/constants/app_log.dart';

import '../../constants/app_pattern.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart' as chapter_entities;
import '../../data/entities/replace_rule.dart' as replace_rule;
import '../../data/app_database.dart'; // 导入 appDb 全局变量
import '../../utils/string_utils.dart';
import '../../utils/chinese_utils.dart';
import '../../utils/system_utils.dart'; // SystemUtils（Android 8.x 检测）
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

  // ==================== 静态正则（static final 避免重复编译）====================

  /// 段落首部控制字符与全角空格（trim 用，对应原项目 it.code <= 0x20 || it == '　'）
  static final RegExp _leadingCtrlSpaceRegex = RegExp(
    r'^[\u0000-\u0020\u3000]+',
  );

  /// 段落尾部控制字符与全角空格
  static final RegExp _trailingCtrlSpaceRegex = RegExp(
    r'[\u0000-\u0020\u3000]+$',
  );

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

  /// 获取内容处理器实例（带缓存）
  static ContentProcessor get(Book book) {
    return getByName(book.name, book.origin);
  }

  /// 根据书名和来源获取处理器
  ///
  /// 对应原项目 ContentProcessor.getByName，原项目的 upReplaceRules() 和
  /// upRemoveSameTitle() 都是同步方法，因此这里返回未初始化的处理器，
  /// 调用方需在使用前 await init()。或者使用 getAsync 获取已初始化的处理器。
  ///
  /// **注意**: 此方法返回的处理器可能尚未完成初始化（数据库加载）。
  /// [getContent] 方法会自动等待 [_initFuture] 完成，确保处理前规则已加载。
  /// 如需在其他地方访问规则，请使用 [getAsync] 或手动 await `processor.init()`。
  static ContentProcessor getByName(String bookName, String bookOrigin) {
    final key = '$bookName$bookOrigin';
    var processor = _processors.remove(key);

    if (processor == null) {
      processor = ContentProcessor._(bookName, bookOrigin);
      // 首次创建时异步初始化替换规则和缓存
      // 对应原项目 init 块中的 upReplaceRules() 和 upRemoveSameTitle()
      // 注意：原项目这些方法是同步的，Dart 中数据库操作是异步的
      // 将 Future 存储在 _initFuture 中，getContent 会 await 它
      processor._initFuture = processor.init();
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
      processor._initFuture = processor.init();
    }

    // 等待初始化完成（对应原项目 init 块的同步行为）
    final initFuture = processor._initFuture;
    if (initFuture != null) {
      await initFuture;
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
  ///
  /// 对应原项目 ContentProcessor.companion.upReplaceRules() (Line 41-45)
  // 平台限制：Dart 语言限制,不允许静态方法与实例方法同名(原项目 Kotlin 允许
  // companion upReplaceRules() 与实例 upReplaceRules() 同名),此处改名为
  // updateAllReplaceRules,实例方法保留原名 upReplaceRules。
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

  /// 初始化 Future（对应原项目 init 块的同步执行）
  ///
  /// 原项目 Kotlin 的 `init` 块在构造函数中同步执行 `upReplaceRules()` 和
  /// `upRemoveSameTitle()`，返回时处理器已完全初始化。
  /// Dart 中数据库操作是异步的，因此将 init() 的 Future 存储在此字段，
  /// 在 `getContent` 中 await 它，确保处理前规则已加载完成。
  Future<void>? _initFuture;

  ContentProcessor._(this._bookName, this._bookOrigin);

  // ==================== 异步初始化 ====================

  /// 异步初始化（对应原项目 init 块）
  ///
  /// 在 `getByName` 中调用但不 await（fire-and-forget），
  /// 返回的 Future 同时存储在 [_initFuture] 中，供 [getContent] 等待。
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
  /// [replaceEnabledOverride] 覆盖「是否启用替换」的判定（null=用书籍自带设置）
  /// [titleReplaceRulesOverride] 覆盖标题替换规则集合（null=用全局匹配结果）
  /// [contentReplaceRulesOverride] 覆盖正文替换规则集合（null=用全局匹配结果）
  ///
  /// 后三个参数对应原项目 `getContent` 的三个 override，供
  /// 「按书籍手动选择替换规则」把本书限定在选中的规则上。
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
    bool? replaceEnabledOverride,
    List<replace_rule.ReplaceRule>? titleReplaceRulesOverride,
    List<replace_rule.ReplaceRule>? contentReplaceRulesOverride,
  }) async {
    // 等待初始化完成（对应原项目 init 块在构造函数中同步执行）
    // 确保替换规则和去重标题缓存已加载
    final initFuture = _initFuture;
    if (initFuture != null) {
      await initFuture;
    }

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
          // 原项目 L107：`chapter.title.escapeRegex().replace(spaceRegex, "\\\\s*")`
          // ——替换串在 Kotlin 里是 `\s*`（一个反斜杠），即「空白 -> 零个或多个空白」。
          // 本端早期写成 `r'\\s*'`：Dart 的 replaceAll **不做转义处理**，
          // 会真的插入**两个**反斜杠，得到 `第\\s*1\\s*章`——那是「字面反斜杠 +
          // 零个或多个 s」，匹配不到 `第1章`。
          // 于是**标题里含空格时，正文开头的重复标题去不掉**。
          var escapedTitle = StringUtils.escapeRegex(
            chapter.title,
          ).replaceAll(AppPattern.spaceRegex, r'\s*');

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
            // 第二次尝试：使用替换后的标题。
            // 原项目 L119 是 `Pattern.quote(chapter.getDisplayTitle(...))`
            // ——**只做字面量转义，不再把空格换成 \s***（与第一次尝试不同）。
            // 本端早期也套了 spaceRegex 替换，与第一次尝试混同了。
            escapedTitle = StringUtils.escapeRegex(
              chapter.getDisplayTitle(
                replaceRules: _titleReplaceRules,
                chineseConvert: false,
              ),
            );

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
            // 繁体转简体（使用完整异步转换，对应原项目 ChineseUtils.t2s）
            mContent = await ChineseUtils.t2sConvert(mContent);
          } else if (converterType == 2) {
            // 简体转繁体（使用完整异步转换，对应原项目 ChineseUtils.s2t）
            mContent = await ChineseUtils.s2tConvert(mContent);
          }
        } catch (e) {
          // 简繁转换出错
          AppLog().put('简繁转换出错', error: e);
        }
      }

      // ==================== 4. 替换净化 ====================
      final replaceEnabled =
          replaceEnabledOverride ?? (useReplace && book.getUseReplaceRule());
      // 手动指定正文规则集时，空集合表示「一本都不应用」，
      // 与上游 contentReplaceEnabled 的语义一致
      // （contentReplaceRulesOverride == null || contentRules.isNotEmpty()）。
      final overrideContentRules = contentReplaceRulesOverride;
      final contentRules = overrideContentRules ?? _contentReplaceRules;
      final contentReplaceEnabled =
          replaceEnabled &&
          (overrideContentRules == null || contentRules.isNotEmpty);
      if (contentReplaceEnabled) {
        effectiveReplaceRules = [];

        // 先trim每一行
        mContent = mContent.split('\n').map((line) => line.trim()).join('\n');

        // 应用每个替换规则
        for (final item in contentRules) {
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
          } on RegexTimeoutException catch (e, stackTrace) {
            // 超时异常，禁用规则（对齐原项目 RegexTimeoutException 处理）
            item.isEnabled = false;
            // 异步更新数据库（不阻塞当前流程）
            _updateReplaceRuleAsync(item);
            // 对齐原项目: mContent = item.name + e.stackTraceStr
            // 用规则名 + 堆栈信息替换原始内容（丢弃原始内容）
            mContent = '${item.name}$stackTrace';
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
    var displayTitle = '';
    if (includeTitle) {
      // 直接调用 chapter.getDisplayTitle()（对齐原项目 BookChapter.getDisplayTitle）
      // 手动选择替换规则时用覆盖集合与覆盖开关（对应原项目
      // getDisplayTitle(manualRules?.title ?: ..., manualRules?.enabled ?: ...)）
      displayTitle = chapter.getDisplayTitle(
        replaceRules: titleReplaceRulesOverride ?? _titleReplaceRules,
        useReplace:
            useReplace && (replaceEnabledOverride ?? book.getUseReplaceRule()),
      );
      mContent = '$displayTitle\n$mContent';
    }

    // ==================== 6. Android 8 特殊处理 ====================
    // 对应原项目: if (isAndroid8) { mContent = mContent.replace('\u00A0', ' ') }
    if (SystemUtils.isAndroid8) {
      mContent = mContent.replaceAll('\u00A0', ' ');
    }

    // ==================== 7. 分段和缩进处理 ====================
    final contents = <String>[];
    final paragraphs = mContent.split('\n');

    for (final str in paragraphs) {
      // 对应原项目: str.trim { it.code <= 0x20 || it == '　' }
      // trim 所有 code <= 0x20 的字符（包括 NUL、SOH 等控制字符）和全角空格 U+3000
      final paragraph = str
          .replaceAll(_leadingCtrlSpaceRegex, '')
          .replaceAll(_trailingCtrlSpaceRegex, '');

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

    // 标题长度：标题可能有多行（拆分标题/换行标题），逐行累加长度 + 换行。
    // 对应上游 ContentProcessor 的 `titleLength += contents.last().length + 1`。
    var titleLength = 0;
    if (includeTitle && displayTitle.isNotEmpty) {
      final titleLineCount =
          displayTitle.split('\n').where((t) => t.trim().isNotEmpty).length;
      for (var i = 0; i < titleLineCount && i < contents.length; i++) {
        titleLength += contents[i].length + 1;
      }
      // 只有标题、没有正文时末尾换行不存在，不能超过整章文本长度
      final totalLength = contents.fold<int>(0, (sum, item) => sum + item.length) +
          (contents.isEmpty ? 0 : contents.length - 1);
      if (titleLength > totalLength) titleLength = totalLength;
    }

    return BookContent(
      sameTitleRemoved: sameTitleRemoved,
      textList: contents,
      effectiveReplaceRules: effectiveReplaceRules,
      titleLength: titleLength,
      displayTitle: displayTitle,
    );
  }

  // ==================== 辅助方法 ====================

  /// 异步更新替换规则（用于超时情况）
  void _updateReplaceRuleAsync(replace_rule.ReplaceRule rule) {
    // 异步执行，不阻塞当前流程
    unawaited(
      Future.microtask(() async {
        try {
          // 使用 appDb 全局变量（对齐原项目）
          await appDb.replaceRuleDao.updateReplaceRule(replaceRule: rule);
        } catch (e) {
          AppLog().put('更新替换规则失败', error: e);
        }
      }),
    );
  }
}
