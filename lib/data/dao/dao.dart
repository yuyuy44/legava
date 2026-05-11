/// DAO 层统一导出
///
/// 对应原项目: io.legado.app.data.dao
///
/// 包含所有数据访问对象（Data Access Objects）
library;

// ==================== 书籍相关 ====================
export 'book_dao.dart'; // 书籍 DAO
export 'book_chapter_dao.dart'; // 章节 DAO
export 'book_group_dao.dart'; // 书籍分组 DAO
export 'book_source_dao.dart'; // 书源 DAO

// ==================== RSS 相关 ====================
export 'rss_source_dao.dart'; // RSS 源 DAO
export 'rss_article_dao.dart'; // RSS 文章 DAO
export 'rss_read_record_dao.dart'; // RSS 阅读记录 DAO
export 'rss_star_dao.dart'; // RSS 收藏 DAO

// ==================== 搜索相关 ====================
export 'search_book_dao.dart'; // 搜索书籍 DAO
export 'search_keyword_dao.dart'; // 搜索关键词 DAO

// ==================== 规则相关 ====================
export 'replace_rule_dao.dart'; // 替换规则 DAO
export 'txt_toc_rule_dao.dart'; // TXT 目录规则 DAO
export 'rule_sub_dao.dart'; // 规则订阅 DAO
export 'dict_rule_dao.dart'; // 字典规则 DAO

// ==================== 其他 ====================
export 'bookmark_dao.dart'; // 书签 DAO
export 'cache_dao.dart'; // 缓存 DAO
export 'cookie_dao.dart'; // Cookie DAO
export 'http_tts_dao.dart'; // HTTP TTS DAO
export 'keyboard_assists_dao.dart'; // 键盘辅助 DAO
export 'read_record_dao.dart'; // 阅读记录 DAO
export 'server_dao.dart'; // 服务器 DAO
