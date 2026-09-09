/// 仓储层的 Riverpod Provider 出口
///
/// 集中注册所有 Repository，便于：
/// 1. UI / ViewModel 通过 Provider 获取仓储，而不是各自 `new` 一份；
/// 2. 测试时用 `ProviderScope(overrides: [...])` 整体替换为内存实现。
///
/// 注意：Repository 本身是无状态的外观对象（真正的状态在 Drift 的 watch 流里），
/// 因此这里使用 [Provider] 即可，无需 StateProvider / Notifier。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'book_group_repository.dart';
import 'book_repository.dart';
import 'book_source_repository.dart';
import 'http_tts_repository.dart';
import 'replace_rule_repository.dart';
import 'rss_source_repository.dart';

/// 书籍仓储
final bookRepositoryProvider = Provider<BookRepository>((ref) {
  return BookRepository();
});

/// 书源仓储
final bookSourceRepositoryProvider = Provider<BookSourceRepository>((ref) {
  return BookSourceRepository();
});

/// 替换规则仓储
final replaceRuleRepositoryProvider = Provider<ReplaceRuleRepository>((ref) {
  return ReplaceRuleRepository();
});

/// RSS 书源仓储
final rssSourceRepositoryProvider = Provider<RssSourceRepository>((ref) {
  return RssSourceRepository();
});

/// 书籍分组仓储
final bookGroupRepositoryProvider = Provider<BookGroupRepository>((ref) {
  return BookGroupRepository();
});

/// HTTP TTS 仓储
final httpTtsRepositoryProvider = Provider<HttpTtsRepository>((ref) {
  return HttpTtsRepository();
});
