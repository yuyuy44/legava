/// Model层统一导出文件
/// 
/// Model层对应原Android项目的model包，包含业务逻辑和状态管理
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
/// import 'package:legado_flutter/models/models.dart';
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
export 'read_book.dart';
export 'audio_play.dart';
export 'read_aloud.dart';
export 'cache_book.dart';
export 'read_manga.dart';      // ⭐ 新增
export 'check_source.dart';    // ⭐ 新增

// 子模块Model
export 'web_book/web_book.dart';
export 'local_book/local_book.dart';
export 'rss/rss.dart';
export 'rss/rss_parsers.dart';  // RSS解析器
export 'remote/remote.dart';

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
