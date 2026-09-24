/// Model层统一导出文件
/// 
/// Model层对应原Android项目的model包，包含数据模型与解析逻辑。
///
/// ⚠️ 2026-09-24 分层迁移（阶段 6）：原先混在本目录下的 10 个**应用级状态**
///    （Riverpod Notifier）已迁到 `lib/view_models/`，本文件不再导出它们，
///    清单见下方「已迁出」注释。数据模型（analyze_rule / local_book 解析器 /
///    web_book 解析器 / rss 解析器 / remote / check_source）保持原位。
/// 
/// 目录结构（对齐原项目）：
/// - read_book.dart          - ReadBook.kt (阅读器核心)
/// - audio_play.dart         - AudioPlay.kt (音频播放)
/// - read_aloud.dart         - ReadAloud.kt (朗读服务)
/// - cache_book.dart         - CacheBook.kt (书籍缓存)
/// - web_book/               - model/webBook/ (网络书籍)
/// - local_book/             - model/localBook/ (本地书籍)
/// - analyze_rule/           - model/analyzeRule/ (规则解析)
/// - rss/                    - model/rss/ (RSS订阅)
/// - remote/                 - model/remote/ (远程管理)
/// 
/// 使用方式：
/// ```dart
/// import 'package:legava/models/models.dart';
/// 
/// // 使用阅读器
/// final readBookState = ref.watch(readBookProvider);
/// await ref.read(readBookProvider.notifier).openBook(book);
/// 
/// // 使用音频播放
/// final audioState = ref.watch(audioPlayProvider);
/// await ref.read(audioPlayProvider.notifier).play();
/// 
/// // 使用朗读服务
/// final aloudState = ref.watch(readAloudProvider);
/// await ref.read(readAloudProvider.notifier).start();
/// 
/// // 使用缓存服务
/// final cacheState = ref.watch(cacheBookProvider);
/// ref.read(cacheBookProvider.notifier).addTask(book, chapters);
/// 
/// // 使用网络书籍
/// final webBookState = ref.watch(webBookProvider);
/// await ref.read(webBookProvider.notifier).searchBooks('关键词');
/// 
/// // 使用本地书籍
/// final localBookState = ref.watch(localBookProvider);
/// await ref.read(localBookProvider.notifier).importFiles(filePaths);
/// ```
library;

// 核心Model
export 'check_source.dart';    // ⭐ 新增

// 子模块Model
export 'rss/rss_parsers.dart';  // RSS解析器

// ⚠️ 2026-09-24 分层迁移（阶段 6）：以下 8 个文件不是数据模型，而是**应用级状态**
//    （Riverpod Notifier），已迁到 `lib/view_models/`，请直接 import 新位置：
//      read_book.dart            -> view_models/read_book.dart
//      audio_play.dart           -> view_models/audio_play.dart
//      read_aloud.dart           -> view_models/read_aloud.dart
//      cache_book.dart           -> view_models/cache_book.dart
//      read_manga.dart           -> view_models/read_manga.dart
//      web_book/web_book.dart    -> view_models/web_book.dart
//      local_book/local_book.dart-> view_models/local_book.dart
//      rss/rss.dart              -> view_models/rss.dart
//      web_book/search_model.dart-> view_models/search_model.dart
//      download_view_model.dart  -> view_models/download_view_model.dart
//    这里刻意**不再**转发 export：models/ 是数据层，不该反向依赖状态层。

// AnalyzeRule模块（规则解析引擎）
export 'analyze_rule/analyze_rule.dart';
export 'analyze_rule/analyze_rule_tool.dart';  // AnalyzeRule工具类
export 'analyze_rule/source_rule.dart';         // SourceRule类
export 'analyze_rule/rule_analyzer.dart';
export 'analyze_rule/analyze_by_jsoup.dart' hide SourceRule;  // 隐藏内部的SourceRule
export 'analyze_rule/analyze_by_xpath.dart';
export 'analyze_rule/analyze_by_jsonpath.dart';
export 'analyze_rule/analyze_by_regex.dart';
export 'analyze_rule/analyze_url.dart';
export 'analyze_rule/custom_url.dart';
export 'analyze_rule/rule_data.dart';
export 'analyze_rule/rule_data_interface.dart';
export 'analyze_rule/query_ttf.dart';
