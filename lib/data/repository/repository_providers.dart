/// 仓储层的 Riverpod Provider 出口
///
/// 集中注册所有 Repository，便于：
/// 1. UI / ViewModel 通过 Provider 获取仓储，而不是各自 `new` 一份；
/// 2. 测试时用 `ProviderScope(overrides: [...])` 整体替换为内存实现。
///
/// 注意：Repository 本身是无状态的外观对象（真正的状态在 Drift 的 watch 流里），
/// 因此这里使用 [Provider] 即可，无需 StateProvider / Notifier。
///
/// 已迁移到 riverpod_annotation：由 `@Riverpod(keepAlive: true)` 生成与原先
/// 同名的 provider（如 `bookRepository` -> `bookRepositoryProvider`），
/// 因此**调用方无需任何改动**。
///
/// 使用 `keepAlive: true` 是为了保持与迁移前一致的生命周期——
/// 原先手写的是非自动释放的 [Provider]；若改用默认的 autoDispose，
/// 每次重新监听都会新建 Repository 实例，属于行为变更。
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'book_group_repository.dart';
import 'book_repository.dart';
import 'book_source_repository.dart';
import 'dict_rule_repository.dart';
import 'http_tts_repository.dart';
import 'keyboard_assists_repository.dart';
import 'replace_rule_repository.dart';
import 'rss_article_repository.dart';
import 'rss_source_repository.dart';
import 'rss_star_repository.dart';
import 'search_book_repository.dart';
import 'txt_toc_rule_repository.dart';

part 'repository_providers.g.dart';

/// 书籍仓储
@Riverpod(keepAlive: true)
BookRepository bookRepository(Ref ref) {
  return BookRepository();
}

/// 书源仓储
@Riverpod(keepAlive: true)
BookSourceRepository bookSourceRepository(Ref ref) {
  return BookSourceRepository();
}

/// 替换规则仓储
@Riverpod(keepAlive: true)
ReplaceRuleRepository replaceRuleRepository(Ref ref) {
  return ReplaceRuleRepository();
}

/// RSS 书源仓储
@Riverpod(keepAlive: true)
RssSourceRepository rssSourceRepository(Ref ref) {
  return RssSourceRepository();
}

/// 书籍分组仓储
@Riverpod(keepAlive: true)
BookGroupRepository bookGroupRepository(Ref ref) {
  return BookGroupRepository();
}

/// HTTP TTS 仓储
@Riverpod(keepAlive: true)
HttpTtsRepository httpTtsRepository(Ref ref) {
  return HttpTtsRepository();
}

/// TXT 目录规则仓储
@Riverpod(keepAlive: true)
TxtTocRuleRepository txtTocRuleRepository(Ref ref) {
  return TxtTocRuleRepository();
}

/// 词典规则仓储
@Riverpod(keepAlive: true)
DictRuleRepository dictRuleRepository(Ref ref) {
  return DictRuleRepository();
}

/// 键盘辅助仓储
@Riverpod(keepAlive: true)
KeyboardAssistsRepository keyboardAssistsRepository(Ref ref) {
  return KeyboardAssistsRepository();
}

/// RSS 收藏仓储
@Riverpod(keepAlive: true)
RssStarRepository rssStarRepository(Ref ref) {
  return RssStarRepository();
}

/// 搜索结果仓储
@Riverpod(keepAlive: true)
SearchBookRepository searchBookRepository(Ref ref) {
  return SearchBookRepository();
}

/// RSS 文章仓储
@Riverpod(keepAlive: true)
RssArticleRepository rssArticleRepository(Ref ref) {
  return RssArticleRepository();
}
