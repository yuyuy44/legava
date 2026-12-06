/// Legado 数据库定义 - 对应原项目的 AppDatabase (version 75)
///
/// 使用 Drift ORM 实现类型安全的 SQLite 数据库访问
library;

import 'package:drift/drift.dart';

import '../helpers/default_data.dart';
import 'database_migrations.dart';

part 'app_database_schema.g.dart';

// ==================== 1. Books Table ====================

/// 书籍表 - 存储用户添加的书籍信息
@TableIndex(
  name: 'index_books_name_author',
  columns: {#name, #author},
  unique: true,
)
// 书架几乎所有列表查询都以 durChapterTime 降序排序（book_dao 中 15+ 处），
// 无索引时每次加载书架都要对全表做一次 filesort。
@TableIndex(name: 'index_books_dur_chapter_time', columns: {#durChapterTime})
// 按书源维度查询/更新书籍（book_dao.getBookByNameAndOrigin 等）
@TableIndex(name: 'index_books_origin', columns: {#origin})
class Books extends Table {
  TextColumn get bookUrl => text()(); // 书籍 URL（主键）
  TextColumn get tocUrl => text().withDefault(const Constant(''))(); // 目录 URL
  TextColumn get origin =>
      text().withDefault(const Constant('loc_book'))(); // 来源
  TextColumn get originName => text().withDefault(const Constant(''))(); // 来源名称
  TextColumn get name => text().withDefault(const Constant(''))(); // 书名
  TextColumn get author => text().withDefault(const Constant(''))(); // 作者
  TextColumn? get kind => text().nullable()(); // 分类
  TextColumn? get customTag => text().nullable()(); // 自定义标签
  TextColumn? get coverUrl => text().nullable()(); // 封面 URL
  TextColumn? get customCoverUrl => text().nullable()(); // 自定义封面 URL
  TextColumn? get intro => text().nullable()(); // 简介
  TextColumn? get customIntro => text().nullable()(); // 自定义简介
  TextColumn? get charset => text().nullable()(); // 编码
  IntColumn get type => integer().withDefault(const Constant(0))(); // 类型
  IntColumn get group => integer().withDefault(const Constant(0))(); // 分组
  TextColumn? get latestChapterTitle => text().nullable()(); // 最新章节标题
  IntColumn get latestChapterTime =>
      integer().withDefault(const Constant(0))(); // 最新章节时间
  IntColumn get lastCheckTime =>
      integer().withDefault(const Constant(0))(); // 最后检查时间
  IntColumn get lastCheckCount =>
      integer().withDefault(const Constant(0))(); // 最后检查计数
  IntColumn get totalChapterNum =>
      integer().withDefault(const Constant(0))(); // 总章节数
  TextColumn? get durChapterTitle => text().nullable()(); // 当前章节标题
  IntColumn get durChapterIndex =>
      integer().withDefault(const Constant(0))(); // 当前章节索引
  IntColumn get durChapterPos =>
      integer().withDefault(const Constant(0))(); // 当前章节位置
  IntColumn get durChapterTime =>
      integer().withDefault(const Constant(0))(); // 当前章节时间
  TextColumn? get wordCount => text().nullable()(); // 字数
  IntColumn get canUpdate =>
      integer().withDefault(const Constant(1))(); // 是否可更新
  IntColumn get order => integer().withDefault(const Constant(0))(); // 排序
  IntColumn get originOrder =>
      integer().withDefault(const Constant(0))(); // 来源排序
  TextColumn? get variable => text().nullable()(); // 变量
  TextColumn? get readConfig => text().nullable()(); // 阅读配置
  IntColumn get syncTime => integer().withDefault(const Constant(0))(); // 同步时间

  /// 已持久化到本地的封面路径（对应上游 persistedCoverUrl）
  ///
  /// 自定义封面选图后会存到书籍缓存目录，这里记路径；显示时优先用它，
  /// 避免网络封面 URL 过期（番茄系封面带 x-expires）后变空白。
  TextColumn? get persistedCoverUrl => text().nullable()();

  /// 分卷书籍的当前卷索引（对应上游 durVolumeIndex）
  IntColumn get durVolumeIndex => integer().withDefault(const Constant(0))();

  /// 当前卷内的章节索引（对应上游 chapterInVolumeIndex）
  IntColumn get chapterInVolumeIndex =>
      integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {bookUrl};
}

// ==================== 2. Book Groups Table ====================

/// 书籍分组表
class BookGroups extends Table {
  IntColumn get groupId => integer()(); // 分组 ID（主键）
  TextColumn get groupName => text()(); // 分组名称
  TextColumn? get cover => text().nullable()(); // 封面
  IntColumn get order => integer()(); // 排序
  IntColumn get enableRefresh =>
      integer().withDefault(const Constant(1))(); // 是否启用刷新
  IntColumn get show => integer().withDefault(const Constant(1))(); // 是否显示
  IntColumn get bookSort => integer().withDefault(const Constant(-1))(); // 书籍排序

  /// 只更新已读（对应上游 onlyUpdateRead；上游仅存储，更新逻辑用全局开关）
  IntColumn get onlyUpdateRead => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {groupId};
}

// ==================== 3. Book Sources Table ====================

/// 书源表
@TableIndex(name: 'index_book_sources_bookSourceUrl', columns: {#bookSourceUrl})
class BookSources extends Table {
  TextColumn get bookSourceUrl => text()(); // 书源 URL（主键）
  TextColumn get bookSourceName => text()(); // 书源名称
  TextColumn? get bookSourceGroup => text().nullable()(); // 书源分组
  IntColumn get bookSourceType => integer()(); // 书源类型
  TextColumn? get bookUrlPattern => text().nullable()(); // 书籍 URL 模式
  IntColumn get customOrder =>
      integer().withDefault(const Constant(0))(); // 自定义排序
  IntColumn get enabled => integer().withDefault(const Constant(1))(); // 是否启用
  IntColumn get enabledExplore =>
      integer().withDefault(const Constant(1))(); // 是否启用发现
  TextColumn? get jsLib => text().nullable()(); // JS 库
  IntColumn? get enabledCookieJar =>
      integer().nullable().withDefault(const Constant(0))(); // 是否启用 Cookie Jar
  TextColumn? get concurrentRate => text().nullable()(); // 并发率
  TextColumn? get header => text().nullable()(); // 请求头
  TextColumn? get loginUrl => text().nullable()(); // 登录 URL
  TextColumn? get loginUi => text().nullable()(); // 登录 UI
  TextColumn? get loginCheckJs => text().nullable()(); // 登录检查 JS
  TextColumn? get coverDecodeJs => text().nullable()(); // 封面解码 JS
  TextColumn? get bookSourceComment => text().nullable()(); // 书源注释
  TextColumn? get variableComment => text().nullable()(); // 变量注释
  IntColumn get lastUpdateTime => integer()(); // 最后更新时间
  IntColumn get respondTime => integer()(); // 响应时间
  IntColumn get weight => integer()(); // 权重
  TextColumn? get exploreUrl => text().nullable()(); // 发现 URL
  TextColumn? get exploreScreen => text().nullable()(); // 发现页面
  TextColumn? get ruleExplore => text().nullable()(); // 发现规则
  TextColumn? get searchUrl => text().nullable()(); // 搜索 URL
  TextColumn? get ruleSearch => text().nullable()(); // 搜索规则
  TextColumn? get ruleBookInfo => text().nullable()(); // 书籍信息规则
  TextColumn? get ruleToc => text().nullable()(); // 目录规则
  TextColumn? get ruleContent => text().nullable()(); // 内容规则
  TextColumn? get ruleReview => text().nullable()(); // 评论规则
  TextColumn? get mainJs => text().nullable()(); // JS 单文件书源源码（非空即 JS 书源）
  // 对应上游 BookSource.kt:101-103。导入这类书源时缺列会静默丢字段。
  IntColumn get eventListener =>
      integer().withDefault(const Constant(0))(); // 是否监听事件执行回调规则
  IntColumn get customButton =>
      integer().withDefault(const Constant(0))(); // 书源控制的自定义按钮

  @override
  Set<Column> get primaryKey => {bookSourceUrl};
}

// ==================== 3.1. Book Sources Part View ====================
// 注意：Drift 视图不支持复杂的 SQL 表达式（如 CASE WHEN）
// 因此，BookSourcePart 相关方法在 BookSourceDao 中使用 customSelect 实现
// 详见 book_source_dao.dart 中的 getBookSourcePart() 方法

// ==================== 4. Chapters Table ====================

/// 章节表
@TableIndex(name: 'index_chapters_bookUrl', columns: {#bookUrl})
@TableIndex(
  name: 'index_chapters_bookUrl_index',
  columns: {#bookUrl, #index},
  unique: true,
)
class Chapters extends Table {
  TextColumn get url => text()(); // 章节 URL
  TextColumn get title => text()(); // 章节标题
  IntColumn get isVolume => integer()(); // 是否卷
  TextColumn get baseUrl => text()(); // 基础 URL
  TextColumn get bookUrl => text()(); // 书籍 URL（外键）
  IntColumn get index => integer()(); // 索引
  IntColumn get isVip => integer()(); // 是否 VIP
  IntColumn get isPay => integer()(); // 是否付费
  TextColumn? get resourceUrl => text().nullable()(); // 资源 URL
  TextColumn? get tag => text().nullable()(); // 标签
  TextColumn? get wordCount => text().nullable()(); // 字数
  IntColumn? get start => integer().nullable()(); // 开始位置
  IntColumn? get end => integer().nullable()(); // 结束位置
  TextColumn? get startFragmentId => text().nullable()(); // 开始片段 ID
  TextColumn? get endFragmentId => text().nullable()(); // 结束片段 ID
  TextColumn? get variable => text().nullable()(); // 变量

  /// 章节配图（对应上游 imgUrl：标题段评图 / 视频封面）
  TextColumn? get imgUrl => text().nullable()();

  @override
  Set<Column> get primaryKey => {url, bookUrl};
}

// ==================== 5. Replace Rules Table ====================

/// 替换规则表
@TableIndex(name: 'index_replace_rules_id', columns: {#id})
class ReplaceRules extends Table {
  IntColumn get id => integer()(); // ID（主键）
  TextColumn get name => text().withDefault(const Constant(''))(); // 名称
  TextColumn? get group => text().nullable()(); // 分组
  TextColumn get pattern => text().withDefault(const Constant(''))(); // 匹配模式
  TextColumn get replacement =>
      text().withDefault(const Constant(''))(); // 替换内容
  TextColumn? get scope => text().nullable()(); // 作用域
  IntColumn get scopeTitle =>
      integer().withDefault(const Constant(0))(); // 作用域标题
  IntColumn get scopeContent =>
      integer().withDefault(const Constant(1))(); // 作用域内容
  IntColumn get scopeSource =>
      integer().withDefault(const Constant(0))(); // 作用域：书源（导入时替换）
  TextColumn? get excludeScope => text().nullable()(); // 排除作用域
  IntColumn get isEnabled => integer().withDefault(const Constant(1))(); // 是否启用
  IntColumn get isRegex => integer().withDefault(const Constant(1))(); // 是否正则
  IntColumn get timeoutMillisecond =>
      integer().withDefault(const Constant(3000))(); // 超时毫秒
  IntColumn get sortOrder => integer().withDefault(const Constant(0))(); // 排序

  @override
  Set<Column> get primaryKey => {id};
}

// ==================== 6. Search Books Table ====================

/// 搜索书籍表
@TableIndex(
  name: 'index_search_books_bookUrl',
  columns: {#bookUrl},
  unique: true,
)
@TableIndex(name: 'index_search_books_origin', columns: {#origin})
// 搜索结果按「书名 + 作者」去重/查询（search_book_dao 中 4 处）
@TableIndex(name: 'index_search_books_name_author', columns: {#name, #author})
class SearchBooks extends Table {
  TextColumn get bookUrl => text()(); // 书籍 URL（主键）
  TextColumn get origin => text()(); // 来源（外键）
  TextColumn get originName => text()(); // 来源名称
  IntColumn get type => integer()(); // 类型
  TextColumn get name => text()(); // 书名
  TextColumn get author => text()(); // 作者
  TextColumn? get kind => text().nullable()(); // 分类
  TextColumn? get coverUrl => text().nullable()(); // 封面 URL
  TextColumn? get intro => text().nullable()(); // 简介
  TextColumn? get wordCount => text().nullable()(); // 字数
  TextColumn? get latestChapterTitle => text().nullable()(); // 最新章节标题
  TextColumn get tocUrl => text()(); // 目录 URL
  IntColumn get time => integer()(); // 时间
  TextColumn? get variable => text().nullable()(); // 变量
  IntColumn get originOrder => integer()(); // 来源排序
  TextColumn? get chapterWordCountText => text().nullable()(); // 章节字数文本
  IntColumn get chapterWordCount =>
      integer().withDefault(const Constant(-1))(); // 章节字数
  IntColumn get respondTime =>
      integer().withDefault(const Constant(-1))(); // 响应时间

  @override
  Set<Column> get primaryKey => {bookUrl};
}

// ==================== 7. Search Keywords Table ====================

/// 搜索关键词表
@TableIndex(name: 'index_search_keywords_word', columns: {#word}, unique: true)
class SearchKeywords extends Table {
  TextColumn get word => text()(); // 关键词（主键）
  IntColumn get usage => integer()(); // 使用次数
  IntColumn get lastUseTime => integer()(); // 最后使用时间

  @override
  Set<Column> get primaryKey => {word};
}

// ==================== 8. Cookies Table ====================

/// Cookie 表
@TableIndex(name: 'index_cookies_url', columns: {#url}, unique: true)
class Cookies extends Table {
  TextColumn get url => text()(); // URL（主键）
  TextColumn get cookie => text()(); // Cookie

  @override
  Set<Column> get primaryKey => {url};
}

// ==================== 9. RSS Sources Table ====================

/// 订阅源表
///
/// 表名使用 camelCase（rssSources）与原项目 Android 保持一致
/// 对应原项目: @Entity(tableName = "rssSources")
@TableIndex(name: 'index_rss_sources_sourceUrl', columns: {#sourceUrl})
class RssSources extends Table {
  @override
  String get tableName => 'rssSources';

  TextColumn get sourceUrl => text()(); // 源 URL（主键）
  TextColumn get sourceName => text()(); // 源名称
  TextColumn get sourceIcon => text()(); // 源图标
  TextColumn? get sourceGroup => text().nullable()(); // 源分组
  TextColumn? get sourceComment => text().nullable()(); // 源注释
  IntColumn get enabled => integer()(); // 是否启用
  TextColumn? get variableComment => text().nullable()(); // 变量注释
  TextColumn? get jsLib => text().nullable()(); // JS 库
  IntColumn? get enabledCookieJar =>
      integer().nullable().withDefault(const Constant(0))(); // 是否启用 Cookie Jar
  TextColumn? get concurrentRate => text().nullable()(); // 并发率
  TextColumn? get header => text().nullable()(); // 请求头
  TextColumn? get loginUrl => text().nullable()(); // 登录 URL
  TextColumn? get loginUi => text().nullable()(); // 登录 UI
  TextColumn? get loginCheckJs => text().nullable()(); // 登录检查 JS
  TextColumn? get coverDecodeJs => text().nullable()(); // 封面解码 JS
  TextColumn? get sortUrl => text().nullable()(); // 排序 URL
  IntColumn get singleUrl => integer()(); // 是否单 URL
  IntColumn get articleStyle =>
      integer().withDefault(const Constant(0))(); // 文章样式
  TextColumn? get ruleArticles => text().nullable()(); // 文章规则
  TextColumn? get ruleNextPage => text().nullable()(); // 下一页规则
  TextColumn? get ruleTitle => text().nullable()(); // 标题规则
  TextColumn? get rulePubDate => text().nullable()(); // 发布日期规则
  TextColumn? get ruleDescription => text().nullable()(); // 描述规则
  TextColumn? get ruleImage => text().nullable()(); // 图片规则
  TextColumn? get ruleLink => text().nullable()(); // 链接规则
  TextColumn? get ruleContent => text().nullable()(); // 内容规则
  TextColumn? get contentWhitelist => text().nullable()(); // 内容白名单
  TextColumn? get contentBlacklist => text().nullable()(); // 内容黑名单
  TextColumn? get shouldOverrideUrlLoading => text().nullable()(); // URL 加载覆盖
  TextColumn? get style => text().nullable()(); // 样式
  // 以下字段对应上游 RssSource（v83 → v84 迁移补齐）
  TextColumn? get startStyle => text().nullable()(); // 启动页样式
  TextColumn? get startHtml => text().nullable()(); // 启动页 HTML
  TextColumn? get startJs => text().nullable()(); // 启动页 JS
  TextColumn? get preloadJs => text().nullable()(); // 预加载 JS
  TextColumn? get searchUrl => text().nullable()(); // 订阅源搜索地址
  TextColumn? get nextContentUrl => text().nullable()(); // 正文下一页规则
  IntColumn get type =>
      integer().withDefault(const Constant(0))(); // 类型：0网页 1图片 2视频
  IntColumn get cacheFirst =>
      integer().withDefault(const Constant(0))(); // 是否优先使用缓存
  IntColumn get enableJs =>
      integer().withDefault(const Constant(1))(); // 是否启用 JS
  IntColumn get loadWithBaseUrl =>
      integer().withDefault(const Constant(1))(); // 是否使用基础 URL 加载
  TextColumn? get injectJs => text().nullable()(); // 注入 JS
  IntColumn get lastUpdateTime =>
      integer().withDefault(const Constant(0))(); // 最后更新时间
  IntColumn get customOrder =>
      integer().withDefault(const Constant(0))(); // 自定义排序

  /// 是否预加载文章列表（对应上游 preload）
  IntColumn get preload => integer().withDefault(const Constant(0))();

  /// 是否记录阅读时长（对应上游 enableReadRecord，默认开）
  IntColumn get enableReadRecord => integer().withDefault(const Constant(1))();

  /// 阅读页是否显示网页日志（对应上游 showWebLog）
  IntColumn get showWebLog => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {sourceUrl};
}

// ==================== 10. Bookmarks Table ====================

/// 书签表
@TableIndex(
  name: 'index_bookmarks_bookName_bookAuthor',
  columns: {#bookName, #bookAuthor},
)
class Bookmarks extends Table {
  IntColumn get time => integer()(); // 时间（主键）
  TextColumn get bookName => text()(); // 书名
  TextColumn get bookAuthor => text()(); // 作者
  IntColumn get chapterIndex => integer()(); // 章节索引
  IntColumn get chapterPos => integer()(); // 章节位置
  TextColumn get chapterName => text()(); // 章节名称
  TextColumn get bookText => text()(); // 书籍文本
  TextColumn get content => text()(); // 内容

  @override
  Set<Column> get primaryKey => {time};
}

// ==================== 11. RSS Articles Table ====================

/// RSS 文章表
///
/// 表名使用 camelCase（rssArticles）与原项目 Android 保持一致
/// 对应原项目: @Entity(tableName = "rssArticles")
// 文章列表主查询：WHERE origin = ? AND sort = ? ORDER BY `order` DESC
// 主键对齐上游为 (origin, link, sort)，同一链接可分别属于多个分类。
@TableIndex(
  name: 'index_rss_articles_origin_sort_order',
  columns: {#origin, #sort, #order},
)
class RssArticles extends Table {
  @override
  String get tableName => 'rssArticles';

  TextColumn get origin => text()(); // 来源
  TextColumn get sort => text()(); // 分类
  TextColumn get title => text()(); // 标题
  IntColumn get order => integer()(); // 排序
  TextColumn get link => text()(); // 链接
  TextColumn? get pubDate => text().nullable()(); // 发布日期
  TextColumn? get description => text().nullable()(); // 描述
  TextColumn? get content => text().nullable()(); // 内容
  TextColumn? get image => text().nullable()(); // 图片
  // 对应上游 RssArticle.type（0网页 1图片 2视频），v83 → v84 补齐
  IntColumn get type => integer().withDefault(const Constant(0))();
  TextColumn get group => text().withDefault(const Constant('默认分组'))(); // 分组
  IntColumn get read => integer()(); // 是否已读
  TextColumn? get variable => text().nullable()(); // 变量

  /// 音视频播放进度（对应上游 durPos）
  IntColumn get durPos => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {origin, link, sort};
}

// ==================== 12. RSS Read Records Table ====================

/// RSS 阅读记录表
///
/// 表名使用 camelCase（rssReadRecords）与原项目 Android 保持一致
/// 对应原项目: @Entity(tableName = "rssReadRecords")
class RssReadRecords extends Table {
  @override
  String get tableName => 'rssReadRecords';

  TextColumn get record => text()(); // 记录（主键）
  TextColumn? get title => text().nullable()(); // 标题
  IntColumn? get readTime => integer().nullable()(); // 阅读时间
  IntColumn get read => integer()(); // 是否已读

  // ===== 对齐上游 RssReadRecord.kt:15-26（原缺 6 列）=====
  /// 来源订阅源 URL，用于按源筛选（=0 时上游显示 menu_more）
  TextColumn get origin => text().withDefault(const Constant(''))();

  /// 分类
  TextColumn get sort => text().withDefault(const Constant(''))();
  TextColumn? get image => text().nullable()();

  /// 0 网页 / 1 图片 / 2 视频
  IntColumn get type => integer().withDefault(const Constant(0))();

  /// 阅读进度
  IntColumn get durPos => integer().withDefault(const Constant(0))();
  TextColumn? get pubDate => text().nullable()();

  @override
  Set<Column> get primaryKey => {record};
}

// ==================== 13. RSS Stars Table ====================

/// RSS 收藏表
///
/// 表名使用 camelCase（rssStars）与原项目 Android 保持一致
/// 对应原项目: @Entity(tableName = "rssStars")
// 收藏列表主查询：WHERE `group` = ? ORDER BY star_time DESC
@TableIndex(
  name: 'index_rss_stars_group_star_time',
  columns: {#group, #starTime},
)
class RssStars extends Table {
  @override
  String get tableName => 'rssStars';

  TextColumn get origin => text()(); // 来源
  TextColumn get sort => text()(); // 分类
  TextColumn get title => text()(); // 标题
  IntColumn get starTime => integer()(); // 收藏时间
  TextColumn get link => text()(); // 链接
  TextColumn? get pubDate => text().nullable()(); // 发布日期
  TextColumn? get description => text().nullable()(); // 描述
  TextColumn? get content => text().nullable()(); // 内容
  TextColumn? get image => text().nullable()(); // 图片
  TextColumn get group => text().withDefault(const Constant('默认分组'))(); // 分组
  TextColumn? get variable => text().nullable()(); // 变量
  /// 0 网页 / 1 图片 / 2 视频（对齐上游 RssStar.kt:28-33）
  IntColumn get type => integer().withDefault(const Constant(0))();

  /// 阅读进度
  IntColumn get durPos => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {origin, link};
}

// ==================== 14. TXT TOC Rules Table ====================

/// TXT 目录规则表
class TxtTocRules extends Table {
  IntColumn get id => integer()(); // ID（主键）
  TextColumn get name => text()(); // 名称
  TextColumn get rule => text()(); // 规则

  /// 标题净化脚本（对应上游 `TxtTocRule.replacement`）
  ///
  /// 空串表示不处理。老库没有该列，迁移时补默认值。
  TextColumn get replacement => text().withDefault(const Constant(''))();

  TextColumn? get example => text().nullable()(); // 示例
  IntColumn get serialNumber => integer()(); // 序号
  IntColumn get enable => integer()(); // 是否启用

  @override
  Set<Column> get primaryKey => {id};
}

// ==================== 15. Read Records Table ====================

/// 阅读记录表
// 按书名统计阅读时长：SELECT SUM(read_time) FROM read_records WHERE book_name = ?
// 主键是 (device_id, book_name)，单独按 book_name 查询无法走主键索引。
//
// D1 阅读记录增强：
// - 主键加入 author，同名不同作者的书分别累计（对齐上游 ReadRecord.kt）
// - 快照字段（章节/封面）让书架删书后记录依然可读、可跳转
@TableIndex(name: 'index_read_records_book_name', columns: {#bookName})
@TableIndex(
  name: 'index_read_records_snapshot',
  columns: {#bookName, #author, #lastRead},
)
@TableIndex(
  name: 'index_read_records_snapshot_order',
  columns: {#bookName, #lastRead, #deviceId, #author},
)
class ReadRecords extends Table {
  TextColumn get deviceId => text()(); // 设备 ID
  TextColumn get bookName => text()(); // 书名
  TextColumn get author => text().withDefault(const Constant(''))(); // 作者（联合主键）
  IntColumn get readTime => integer().withDefault(const Constant(0))(); // 阅读时间
  IntColumn get lastRead =>
      integer().withDefault(const Constant(0))(); // 最后阅读时间

  /// 最后阅读章节标题（书架删书后仍可展示）
  TextColumn get lastChapterTitle => text().nullable()();

  /// 最后阅读章节序号，-1 表示未知
  IntColumn get lastChapterIndex => integer().withDefault(const Constant(-1))();

  /// 最后阅读位置（章节内滚动偏移）
  IntColumn get lastChapterPos => integer().withDefault(const Constant(0))();

  /// 封面快照 URL
  TextColumn get coverUrl => text().nullable()();

  /// 旧版空作者行被首次真实阅读补齐的作者（对应上游 resolvedAuthor）
  ///
  /// 旧数据作者为 ''；用户以真实作者重读时回填该列，聚合查询据此
  /// 把空作者行归并到真实作者分组，避免同一本书拆成两行、时长被平分。
  TextColumn? get resolvedAuthor => text().nullable()();

  /// 展示用书名（用户手动改过则与 [bookName] 不同）
  ///
  /// [bookName]/[author] 是身份键，改名只写这一列，避免同一条记录被拆成两条。
  TextColumn get displayBookName => text().withDefault(const Constant(''))();

  /// 展示用作者（作者为空时默认取 resolvedAuthor）
  TextColumn get displayAuthor => text().withDefault(const Constant(''))();

  /// 元数据最后编辑时间（毫秒），0 表示从未编辑
  IntColumn get metadataEditedAt => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {deviceId, bookName, author};
}

// ==================== 16. HTTP TTS Table ====================

/// HTTP TTS 表
@DataClassName('HttpTTSData')
class HttpTTS extends Table {
  IntColumn get id => integer()(); // ID（主键）
  TextColumn get name => text()(); // 名称
  TextColumn get url => text()(); // URL
  TextColumn? get contentType => text().nullable()(); // 内容类型
  TextColumn? get concurrentRate =>
      text().nullable().withDefault(const Constant('0'))(); // 并发率
  TextColumn? get loginUrl => text().nullable()(); // 登录 URL
  TextColumn? get loginUi => text().nullable()(); // 登录 UI
  TextColumn? get header => text().nullable()(); // 请求头
  TextColumn? get jsLib => text().nullable()(); // JS 库
  IntColumn? get enabledCookieJar =>
      integer().nullable().withDefault(const Constant(0))(); // 是否启用 Cookie Jar
  TextColumn? get loginCheckJs => text().nullable()(); // 登录检查 JS
  IntColumn get lastUpdateTime =>
      integer().withDefault(const Constant(0))(); // 最后更新时间

  @override
  Set<Column> get primaryKey => {id};
}

// ==================== 17. Caches Table ====================

/// 缓存表
@TableIndex(name: 'index_caches_key', columns: {#key}, unique: true)
class Caches extends Table {
  TextColumn get key => text()(); // 键（主键）
  TextColumn? get value => text().nullable()(); // 值
  IntColumn get deadline => integer()(); // 过期时间

  @override
  Set<Column> get primaryKey => {key};
}

// ==================== 17.5 Auto Task Rules Table ====================

/// 定时任务规则表 - 对应原项目 AutoTaskRule.kt（2026/09 持久化定时任务）
///
/// script 为动作脚本：`({type:"refreshToc",bookUrl:"..."})` 形式的内联 JSON，
/// 或 `@js:`/`<js>` 包裹的 JavaScript。
///
/// 数据类命名为 AutoTaskRuleRow：避开同名实体 AutoTaskRule
/// （entities/auto_task_rule.dart）。
@DataClassName('AutoTaskRuleRow')
@TableIndex(
  name: 'index_auto_task_rules_enable_order',
  columns: {#enable, #customOrder},
)
class AutoTaskRules extends Table {
  TextColumn get id => text()(); // 任务 ID（主键，UUID）
  TextColumn get name => text().withDefault(const Constant(''))(); // 名称
  BoolColumn get enable =>
      boolean().withDefault(const Constant(true))(); // 是否启用
  TextColumn? get cron => text().nullable().withDefault(
    const Constant('*/30 * * * *'),
  )(); // 五段 Cron
  TextColumn? get loginUrl => text().nullable()(); // 登录 URL
  TextColumn? get loginUi => text().nullable()(); // 登录 UI
  TextColumn? get loginCheckJs => text().nullable()(); // 登录检查 JS
  TextColumn? get comment => text().nullable()(); // 注释
  TextColumn get script => text().withDefault(const Constant(''))(); // 动作脚本
  TextColumn? get header => text().nullable()(); // 请求头
  TextColumn? get jsLib => text().nullable()(); // JS 库
  TextColumn? get concurrentRate => text().nullable()(); // 并发率
  BoolColumn get enabledCookieJar =>
      boolean().withDefault(const Constant(true))(); // 是否启用 Cookie Jar
  IntColumn get customOrder =>
      integer().withDefault(const Constant(0))(); // 自定义排序
  IntColumn get lastRunAt =>
      integer().withDefault(const Constant(0))(); // 上次运行时间
  TextColumn? get lastResult => text().nullable()(); // 上次运行结果
  TextColumn? get lastError => text().nullable()(); // 上次错误
  TextColumn? get lastLog => text().nullable()(); // 上次日志

  @override
  Set<Column> get primaryKey => {id};
}

// ==================== 18. Rule Subs Table ====================

/// 规则订阅表
class RuleSubs extends Table {
  IntColumn get id => integer()(); // ID（主键）
  TextColumn get name => text()(); // 名称
  TextColumn get url => text()(); // URL
  IntColumn get type => integer()(); // 类型
  IntColumn get customOrder => integer()(); // 自定义排序
  IntColumn get autoUpdate => integer()(); // 是否自动更新
  IntColumn get update => integer()(); // 更新

  // ===== 对齐上游 RuleSub.kt:16-24（原缺 4 列）=====
  /// 更新间隔
  IntColumn get updateInterval => integer().withDefault(const Constant(0))();

  /// 静默更新（不弹导入界面）
  IntColumn get silentUpdate => integer().withDefault(const Constant(0))();
  TextColumn get js => text().withDefault(const Constant(''))();
  TextColumn? get showRule => text().nullable()();
  TextColumn get sourceUrl => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

// ==================== 19. Dict Rules Table ====================

/// 字典规则表
class DictRules extends Table {
  TextColumn get name => text()(); // 名称（主键）
  TextColumn get urlRule => text()(); // URL 规则
  TextColumn get showRule => text()(); // 显示规则
  IntColumn get enabled => integer().withDefault(const Constant(1))(); // 是否启用
  IntColumn get sortNumber => integer().withDefault(const Constant(0))(); // 排序号

  @override
  Set<Column> get primaryKey => {name};
}

// ==================== 20. Keyboard Assists Table ====================

/// 键盘辅助表
class KeyboardAssists extends Table {
  IntColumn get type => integer().withDefault(const Constant(0))(); // 类型
  TextColumn get key => text().withDefault(const Constant(''))(); // 键
  TextColumn get value => text().withDefault(const Constant(''))(); // 值
  IntColumn get serialNo => integer().withDefault(const Constant(0))(); // 序号

  @override
  Set<Column> get primaryKey => {type, key};
}

// ==================== 21. Servers Table ====================

/// 服务器表
class Servers extends Table {
  IntColumn get id => integer()(); // ID（主键）
  TextColumn get name => text()(); // 名称
  TextColumn get type => text()(); // 类型
  TextColumn? get config => text().nullable()(); // 配置
  IntColumn get sortNumber => integer()(); // 排序号

  @override
  Set<Column> get primaryKey => {id};
}

// ==================== 25. Book Memos Table ====================

/// 书籍备忘录表
///
/// 对应原项目 `@Entity(tableName = "book_memos")`（BookMemo.kt）。
/// 上游明确不设外键级联：导入时替换书架行必须保留备忘录；
/// 删除书籍时的清理在 [BookDao] 里显式级联。
///
/// 列名跟随本端 drift 的 snake_case 约定（备份导出走 JSON，不依赖列名）。
@DataClassName('BookMemoRow')
class BookMemos extends Table {
  TextColumn get bookUrl => text()();

  TextColumn get content => text().withDefault(const Constant(''))();

  /// 毫秒时间戳，恢复时用于判定版本新旧
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {bookUrl};
}

// ==================== 书源校验状态表 ====================

/// 书源本地校验状态（对应上游 `BookSourceCheckState.kt`）
///
/// 上游是独立 @Entity + 外键 CASCADE，并通过 DatabaseView `book_sources_part`
/// JOIN 进 BookSourcePart。本端此前用 cache 模拟，缺 revision 乐观锁字段。
/// 这里建表并镜像写入，读取侧暂仍以 cache 为主，逐步切换。
class BookSourceCheckStates extends Table {
  TextColumn get bookSourceUrl => text()();
  TextColumn get revision => text().withDefault(const Constant(''))();
  TextColumn get sourceRevision => text().withDefault(const Constant(''))();
  TextColumn get status => text().withDefault(const Constant('NEEDS_CHECK'))();
  IntColumn get checkedAt => integer().withDefault(const Constant(0))();
  TextColumn get detail => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {bookSourceUrl};
}

// ==================== Database Class ====================

/// Legado 数据库类
// ==================== 22. Highlight Rules Table ====================

/// 高亮规则表（自动高亮）
///
/// 对应原项目: @Entity(tableName = "highlightRules")
///
/// 列名一律用 drift 默认的 snake_case（如 sortOrder → sort_order）。原项目
/// 的列名是 sortOrder，但本项目的旧表已经统一为 snake_case，新表跟随本地
/// 约定；备份导出走的是 JSON，不依赖列名与上游一致。
/// uuid 唯一：导入合并时靠它判定「同一条规则」。
// 数据类名加 Row 后缀：drift 默认会把 HighlightRules 推导成 HighlightRule，
// 与实体类 HighlightRule 重名
@DataClassName('HighlightRuleRow')
@TableIndex(name: 'index_highlightRules_uuid', columns: {#uuid}, unique: true)
class HighlightRules extends Table {
  @override
  String get tableName => 'highlightRules';

  IntColumn get id => integer().autoIncrement()(); // 主键
  TextColumn get uuid => text()(); // 唯一标识（导入合并用）
  TextColumn get name => text().withDefault(const Constant(''))(); // 规则名
  TextColumn get pattern => text().withDefault(const Constant(''))(); // 关键词/正则
  BoolColumn get isRegex =>
      boolean().withDefault(const Constant(false))(); // 是否正则
  TextColumn? get scope => text().nullable()(); // 作用范围（书名/书源）
  BoolColumn get isEnabled =>
      boolean().withDefault(const Constant(true))(); // 是否启用
  TextColumn get style => text().withDefault(const Constant(''))(); // 样式 JSON

  /// 排序；默认取 Int.MIN_VALUE，未显式排序的规则排在最后
  IntColumn get sortOrder =>
      integer().withDefault(const Constant(-2147483648))();

  IntColumn get timeoutMillisecond =>
      integer().withDefault(const Constant(3000))(); // 正则超时
  TextColumn? get group => text().nullable()(); // 分组
  BoolColumn get applyToTitle =>
      boolean().withDefault(const Constant(false))(); // 作用于标题
  BoolColumn get applyToBody =>
      boolean().withDefault(const Constant(true))(); // 作用于正文
}

// ==================== 23. Highlights Table ====================

/// 正文标注表（手动划线）
///
/// 对应原项目: @Entity(tableName = "highlights")
///
/// 主键是创建时间戳（与上游一致，非自增）。
/// `layoutTitleLength` 记录**创建时**的标题长度：正文重排后标题长度可能变化，
/// 用它才能把标注稳定映射回正文区间，-1 表示未知。
// 同理，避免与实体类 BookHighlight 重名
@DataClassName('BookHighlightRow')
@TableIndex(name: 'index_highlights_bookUrl', columns: {#bookUrl})
class Highlights extends Table {
  @override
  String get tableName => 'highlights';

  IntColumn get time => integer()(); // 创建时间（主键）
  TextColumn get bookUrl => text().withDefault(const Constant(''))(); // 书籍
  TextColumn get chapterUrl => text().withDefault(const Constant(''))(); // 章节
  TextColumn get bookName => text().withDefault(const Constant(''))(); // 书名
  TextColumn get bookAuthor => text().withDefault(const Constant(''))(); // 作者
  IntColumn get chapterIndex =>
      integer().withDefault(const Constant(0))(); // 章节序号
  IntColumn get chapterPos =>
      integer().withDefault(const Constant(0))(); // 起始布局位置
  IntColumn get chapterPosEnd =>
      integer().withDefault(const Constant(0))(); // 结束布局位置
  IntColumn get layoutTitleLength =>
      integer().withDefault(const Constant(-1))(); // 创建时的标题长度
  TextColumn get chapterName => text().withDefault(const Constant(''))(); // 章节名
  TextColumn get bookText => text().withDefault(const Constant(''))(); // 划中的文本
  TextColumn get style => text().withDefault(const Constant(''))(); // 样式 JSON
  TextColumn get note => text().withDefault(const Constant(''))(); // 备注

  @override
  Set<Column> get primaryKey => {time};
}

@DriftDatabase(
  tables: [
    Books,
    BookGroups,
    BookSources,
    Chapters,
    ReplaceRules,
    SearchBooks,
    SearchKeywords,
    Cookies,
    RssSources,
    Bookmarks,
    RssArticles,
    RssReadRecords,
    RssStars,
    TxtTocRules,
    ReadRecords,
    HttpTTS,
    Caches,
    RuleSubs,
    DictRules,
    KeyboardAssists,
    Servers,
    HighlightRules,
    Highlights,
    AutoTaskRules,
    BookMemos,
    BookSourceCheckStates,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 94;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onUpgrade: (Migrator m, int from, int to) async {
        for (var version = from; version < to; version++) {
          await DatabaseMigrations.migrate(this, version, version + 1);
        }
      },
      // 对应原项目 AppDatabase.kt onOpen 中插入默认分组逻辑（Line 163-205）
      // 每次打开数据库时检查并补充缺失的默认分组
      beforeOpen: (details) async {
        // 使用 INSERT OR IGNORE 确保幂等性（对应原项目 WHERE NOT EXISTS）
        await customStatement('''
          INSERT OR IGNORE INTO book_groups (group_id, group_name, `order`, enable_refresh, show, book_sort)
          VALUES
            (-1, '全部', -10, 1, 1, -1),
            (-2, '本地', -9, 0, 1, -1),
            (-3, '音频', -8, 1, 1, -1),
            (-4, '网络未分组', -7, 1, 1, -1),
            (-5, '本地未分组', -6, 1, 0, -1),
            (-11, '更新失败', -1, 1, 1, -1)
        ''');

        // 脏数据清理（对应原项目 AppDatabase.kt Line 207-221）
        // 这 4 条是无 WHERE 索引可用的全表 UPDATE，书源量级上千时每次开库都有可感知开销。
        // 脏数据只可能来自「旧版本写入」或「导入旧备份」，因此仅在建库/升级后执行一次。
        if (details.wasCreated || details.hadUpgrade) {
          await customStatement(
            "UPDATE book_sources SET login_ui = NULL WHERE login_ui = 'null'",
          );
          await customStatement(
            "UPDATE rssSources SET login_ui = NULL WHERE login_ui = 'null'",
          );
          await customStatement(
            "UPDATE http_t_t_s SET login_ui = NULL WHERE login_ui = 'null'",
          );
          await customStatement(
            "UPDATE http_t_t_s SET concurrent_rate = '0' WHERE concurrent_rate IS NULL",
          );
        }

        // keyboardAssists 默认数据插入（对应原项目 AppDatabase.kt Line 222-238）
        // 表为空才插入，因此只有首次安装（或用户清空后）才会走到写入分支。
        final keyboardAssistsCount = await customSelect(
          'SELECT COUNT(*) AS count FROM keyboard_assists',
        ).getSingle();
        if (keyboardAssistsCount.data['count'] == 0) {
          final defaultKeyboardAssists = await DefaultData.keyboardAssists;
          // 单条循环会为每行产生一次 isolate 往返，改为单事务批量写入。
          await batch((batch) {
            batch.insertAll(
              keyboardAssists,
              defaultKeyboardAssists
                  .map(
                    (a) => KeyboardAssistsCompanion.insert(
                      type: Value(a.type),
                      key: Value(a.key),
                      value: Value(a.value),
                      serialNo: Value(a.serialNo),
                    ),
                  )
                  .toList(growable: false),
              mode: InsertMode.insertOrReplace,
            );
          });
        }
      },
    );
  }
}
