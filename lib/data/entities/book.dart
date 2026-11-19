import 'package:json_annotation/json_annotation.dart';
import 'package:flutter/foundation.dart';
import 'package:charset/charset.dart';
import 'package:legava/utils/app_charset.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/helpers/book/content_processor.dart';
import 'dart:convert';
import '../../constants/constants.dart';
import '../../helpers/book/book_help.dart';
import '../../helpers/rule_big_data_help.dart';
import '../../models/analyze_rule/rule_data_interface.dart';
import '../../utils/network_utils.dart';
import '../../utils/md5_utils.dart';
import '../../utils/json_utils.dart';
import '../../helpers/config/app_config.dart';
import '../../helpers/config/read_book_config.dart';
import '../../view_models/local_book.dart';
import 'search_book.dart';
import 'book_chapter.dart';
import 'bookmark.dart';
import 'base_book.dart';

part 'book.g.dart';

/// 书籍实体类 - 对应原 Android 项目的 Book.kt
///
/// **原项目架构**: Book implements BaseBook (interface extends RuleDataInterface)
/// **Flutter 实现**: Book with RuleDataInterface, BaseBook (mixin 组合,模拟多重继承)
@JsonSerializable()
class Book with RuleDataInterface, BaseBook {
  // 详情页Url(本地书源存储完整文件路径)
  @override
  @JsonKey(name: 'book_url', defaultValue: '')
  String bookUrl;

  // 目录页Url (toc=table of Contents)
  @JsonKey(name: 'toc_url', defaultValue: '')
  String tocUrl;

  // 书源URL(默认BookType.localTag)
  @JsonKey(name: 'origin', defaultValue: BookType.localTag)
  String origin;

  // 书源名称 or 本地书籍文件名
  @JsonKey(name: 'origin_name', defaultValue: '')
  String originName;

  // 书籍名称(书源获取)
  @override
  @JsonKey(name: 'name', defaultValue: '')
  String name;

  // 作者名称(书源获取)
  @override
  @JsonKey(name: 'author', defaultValue: '')
  String author;

  // 分类信息(书源获取)
  @override
  @JsonKey(name: 'kind')
  String? kind;

  // 分类信息(用户修改)
  @JsonKey(name: 'custom_tag')
  String? customTag;

  // 封面Url(书源获取)
  @JsonKey(name: 'cover_url')
  String? coverUrl;

  // 封面Url(用户修改)
  @JsonKey(name: 'custom_cover_url')
  String? customCoverUrl;

  // 简介内容(书源获取)
  @JsonKey(name: 'intro')
  String? intro;

  // 简介内容(用户修改)
  @JsonKey(name: 'custom_intro')
  String? customIntro;

  // 自定义字符集名称(仅适用于本地书籍)
  @JsonKey(name: 'charset')
  String? charset;

  // 类型,详见BookType
  @JsonKey(name: 'type', defaultValue: 0)
  int type;

  // 自定义分组索引号
  @JsonKey(name: 'group', defaultValue: 0)
  int group;

  // 最新章节标题
  @JsonKey(name: 'latest_chapter_title')
  String? latestChapterTitle;

  // 最新章节标题更新时间
  @JsonKey(name: 'latest_chapter_time', defaultValue: 0)
  int latestChapterTime;

  // 最近一次更新书籍信息的时间
  @JsonKey(name: 'last_check_time', defaultValue: 0)
  int lastCheckTime;

  // 最近一次发现新章节的数量
  @JsonKey(name: 'last_check_count', defaultValue: 0)
  int lastCheckCount;

  // 书籍目录总数
  @JsonKey(name: 'total_chapter_num', defaultValue: 0)
  int totalChapterNum;

  // 当前章节名称
  @JsonKey(name: 'dur_chapter_title')
  String? durChapterTitle;

  // 当前章节索引
  @JsonKey(name: 'dur_chapter_index', defaultValue: 0)
  int durChapterIndex;

  // 当前阅读的进度(首行字符的索引位置)
  @JsonKey(name: 'dur_chapter_pos', defaultValue: 0)
  int durChapterPos;

  // 最近一次阅读书籍的时间(打开正文的时间)
  @JsonKey(name: 'dur_chapter_time', defaultValue: 0)
  int durChapterTime;

  // 字数
  @override
  @JsonKey(name: 'word_count')
  String? wordCount;

  // 刷新书架时更新书籍信息
  @JsonKey(name: 'can_update', defaultValue: true)
  bool canUpdate;

  // 手动排序
  @JsonKey(name: 'order', defaultValue: 0)
  int order;

  // 书源排序
  @JsonKey(name: 'origin_order', defaultValue: 0)
  int originOrder;

  // 自定义书籍变量信息(用于书源规则检索书籍信息)
  @override
  @JsonKey(name: 'variable')
  String? variable;

  // 阅读设置
  @JsonKey(name: 'read_config')
  ReadConfig? readConfig;

  // 同步时间
  @JsonKey(name: 'sync_time', defaultValue: 0)
  int syncTime;

  /// 已持久化到本地的封面路径（对应上游 persistedCoverUrl）
  ///
  /// 自定义封面选图后会把图片拷进书籍缓存目录并记在这里；显示时优先用它，
  /// 避免网络封面 URL 过期后变空白。
  @JsonKey(name: 'persisted_cover_url')
  String? persistedCoverUrl;

  /// 分卷书籍的当前卷索引（对应上游 durVolumeIndex）
  @JsonKey(name: 'dur_volume_index', defaultValue: 0)
  int durVolumeIndex;

  /// 当前卷内的章节索引（对应上游 chapterInVolumeIndex）
  @JsonKey(name: 'chapter_in_volume_index', defaultValue: 0)
  int chapterInVolumeIndex;

  // ==================== 临时缓存字段（不序列化到数据库）====================

  /// 详情页HTML缓存（对应原项目 infoHtml）
  @override
  String? infoHtml;

  /// 目录页HTML缓存（对应原项目 tocHtml）
  @override
  String? tocHtml;

  /// 下载URL列表（对应原项目 downloadUrls，Web文件类书源使用）
  ///
  /// 必须显式声明 snake 键：Book.fromJson 入口会做 camelToSnakeKeys，
  /// 不声明时 toJson 输出 camelCase、fromJson 查找 snakeCase，往返即丢
  /// （JS 书源 getBookInfo 返回的下载链接曾因此被丢弃）。
  @JsonKey(name: 'download_urls')
  List<String>? downloadUrls;

  /// 变量映射表（对应原项目 variableMap）
  Map<String, String>? _variableMap;

  Book({
    this.bookUrl = '',
    this.tocUrl = '',
    this.origin = BookType.localTag,
    this.originName = '',
    this.name = '',
    this.author = '',
    this.kind,
    this.customTag,
    this.coverUrl,
    this.customCoverUrl,
    this.intro,
    this.customIntro,
    this.charset,
    this.type = 0,
    this.group = 0,
    this.latestChapterTitle,
    this.latestChapterTime = 0,
    this.lastCheckTime = 0,
    this.lastCheckCount = 0,
    this.totalChapterNum = 0,
    this.durChapterTitle,
    this.durChapterIndex = 0,
    this.durChapterPos = 0,
    this.durChapterTime = 0,
    this.wordCount,
    this.canUpdate = true,
    this.order = 0,
    this.originOrder = 0,
    this.variable,
    this.readConfig,
    this.syncTime = 0,
    this.persistedCoverUrl,
    this.durVolumeIndex = 0,
    this.chapterInVolumeIndex = 0,
    this.downloadUrls,
  });

  factory Book.fromJson(Map<String, dynamic> json) => _$BookFromJson(JsonUtils.camelToSnakeKeys(json));
  Map<String, dynamic> toJson() => _$BookToJson(this);

  /// 获取显示封面
  String? getDisplayCover() {
    // 对应上游：persistedCoverUrl > customCoverUrl > coverUrl
    if (persistedCoverUrl != null && persistedCoverUrl!.isNotEmpty) {
      return persistedCoverUrl;
    }
    return customCoverUrl?.isNotEmpty == true ? customCoverUrl : coverUrl;
  }

  /// 获取封面 URL（兼容方法）
  String? getCoverUrl() {
    return getDisplayCover();
  }

  /// 获取显示简介
  String? getDisplayIntro() {
    return customIntro?.isNotEmpty == true ? customIntro : intro;
  }

  /// 封面请求应使用的书源 origin（对应上游 getCoverSourceOrigin）
  ///
  /// 上游只在自定义封面与书源同 baseUrl 时才复用书源凭据；跨站返回 null，
  /// 否则会把书源 Cookie/Referer 泄露给第三方图床，或被防盗链拒绝。
  /// 本地持久化封面不走网络，也返回 null。
  String? getCoverSourceOrigin() {
    if (persistedCoverUrl != null && persistedCoverUrl!.isNotEmpty) {
      return null;
    }
    return coverSourceOrigin(origin, customCoverUrl);
  }

  /// 获取未读章节数
  int getUnreadChapterNum() {
    return (totalChapterNum - durChapterIndex - 1)
        .clamp(0, double.infinity)
        .toInt();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Book && other.bookUrl == bookUrl;
  }

  @override
  int get hashCode => bookUrl.hashCode;

  Book copyWith({
    String? bookUrl,
    String? tocUrl,
    String? origin,
    String? originName,
    String? name,
    String? author,
    String? kind,
    String? customTag,
    String? coverUrl,
    String? customCoverUrl,
    String? intro,
    String? customIntro,
    String? charset,
    int? type,
    int? group,
    String? latestChapterTitle,
    int? latestChapterTime,
    int? lastCheckTime,
    int? lastCheckCount,
    int? totalChapterNum,
    String? durChapterTitle,
    int? durChapterIndex,
    int? durChapterPos,
    int? durChapterTime,
    String? wordCount,
    bool? canUpdate,
    int? order,
    int? originOrder,
    String? variable,
    ReadConfig? readConfig,
    int? syncTime,
    String? persistedCoverUrl,
    int? durVolumeIndex,
    int? chapterInVolumeIndex,
  }) {
    return Book(
      bookUrl: bookUrl ?? this.bookUrl,
      tocUrl: tocUrl ?? this.tocUrl,
      origin: origin ?? this.origin,
      originName: originName ?? this.originName,
      name: name ?? this.name,
      author: author ?? this.author,
      kind: kind ?? this.kind,
      customTag: customTag ?? this.customTag,
      coverUrl: coverUrl ?? this.coverUrl,
      customCoverUrl: customCoverUrl ?? this.customCoverUrl,
      intro: intro ?? this.intro,
      customIntro: customIntro ?? this.customIntro,
      charset: charset ?? this.charset,
      type: type ?? this.type,
      group: group ?? this.group,
      latestChapterTitle: latestChapterTitle ?? this.latestChapterTitle,
      latestChapterTime: latestChapterTime ?? this.latestChapterTime,
      lastCheckTime: lastCheckTime ?? this.lastCheckTime,
      lastCheckCount: lastCheckCount ?? this.lastCheckCount,
      totalChapterNum: totalChapterNum ?? this.totalChapterNum,
      durChapterTitle: durChapterTitle ?? this.durChapterTitle,
      durChapterIndex: durChapterIndex ?? this.durChapterIndex,
      durChapterPos: durChapterPos ?? this.durChapterPos,
      durChapterTime: durChapterTime ?? this.durChapterTime,
      wordCount: wordCount ?? this.wordCount,
      canUpdate: canUpdate ?? this.canUpdate,
      order: order ?? this.order,
      originOrder: originOrder ?? this.originOrder,
      variable: variable ?? this.variable,
      readConfig: readConfig ?? this.readConfig,
      syncTime: syncTime ?? this.syncTime,
      persistedCoverUrl: persistedCoverUrl ?? this.persistedCoverUrl,
      durVolumeIndex: durVolumeIndex ?? this.durVolumeIndex,
      chapterInVolumeIndex:
          chapterInVolumeIndex ?? this.chapterInVolumeIndex,
    );
  }

  // ==================== RuleDataInterface 实现 ====================

  String getRule() {
    // 返回书籍URL作为规则标识
    return bookUrl;
  }

  dynamic getSource() {
    // 返回自身作为数据源
    return this;
  }

  /// 获取变量映射表（懒加载）
  @override
  Map<String, String> get variableMap {
    if (_variableMap == null) {
      if (variable != null && variable!.isNotEmpty) {
        try {
          _variableMap = Map<String, String>.from(jsonDecode(variable!) as Map);
        } catch (e) {
          _variableMap = {};
        }
      } else {
        _variableMap = {};
      }
    }
    return _variableMap!;
  }

  @override
  bool putVariable(String key, String? value) {
    final keyExist = variableMap.containsKey(key);

    if (value == null || value.isEmpty) {
      // 值为空，删除变量
      variableMap.remove(key);
      _putBigVariable(key, null);
      return keyExist;
    } else if (value.length < 10000) {
      // 值小于 10000，存储在内存中
      _putBigVariable(key, null);
      variableMap[key] = value;
      return true;
    } else {
      // 值大于等于 10000，存储到大文件
      variableMap.remove(key);
      _putBigVariable(key, value);
      return keyExist;
    }
  }

  /// 存储大变量到文件系统（对应原项目 putBigVariable）
  void _putBigVariable(String key, String? value) {
    RuleBigDataHelp.putBookVariable(bookUrl, key, value);
  }

  @override
  String getVariable(String key) {
    final memoryValue = variableMap[key];
    if (memoryValue != null && memoryValue.isNotEmpty) {
      return memoryValue;
    }

    final bigValue = getBigVariable(key);
    if (bigValue != null && bigValue.isNotEmpty) {
      return bigValue;
    }

    return '';
  }

  /// 存储大变量到文件系统（对应原项目 putBigVariable）
  @override
  void putBigVariable(String key, String? value) {
    RuleBigDataHelp.putBookVariable(bookUrl, key, value);
  }

  /// 从文件系统获取大变量（对应原项目 getBigVariable）
  @override
  String? getBigVariable(String key) {
    // RuleBigDataHelp 已重构为同步方法，直接调用
    return RuleBigDataHelp.getBookVariable(bookUrl, key);
  }

  /// 检查是否包含指定变量（对应原项目 hasVariable）
  Future<bool> hasVariable(String key) async {
    if (variableMap.containsKey(key)) {
      return true;
    }
    return RuleBigDataHelp.hasBookVariable(bookUrl, key);
  }

  // ==================== 类型管理方法（对应原项目 BookExtensions.kt）====================

  /// 设置书籍类型（清除所有类型后添加新类型）
  void setType(List<int> types) {
    type = 0;
    addType(types);
  }

  /// 添加书籍类型（使用位运算 OR）
  void addType(List<int> types) {
    for (final t in types) {
      type = type | t;
    }
  }

  /// 移除书籍类型（使用位运算 AND NOT）
  void removeType(List<int> types) {
    for (final t in types) {
      type = type & (~t);
    }
  }

  /// 移除所有书籍类型（对应原项目 removeAllBookType）
  void removeAllBookType() {
    removeType([BookType.allBookType]);
  }

  /// 清除所有类型
  void clearType() {
    type = 0;
  }

  /// 检查是否是指定类型（对应原项目 isType）
  bool isType(int bookType) {
    return (type & bookType) > 0;
  }

  /// 是否是 Web 文件类书源（对应原项目 isWebFile）
  bool get isWebFile => isType(BookType.webFile);

  /// 是否是本地书籍（对应原项目 BookExtensions.kt Line 45-51）
  bool get isLocal {
    if (type == 0) {
      return origin == BookType.localTag ||
          origin.startsWith(BookType.webDavTag);
    }
    return isType(BookType.local);
  }

  /// 是否是本地 TXT 书籍（对应原项目 BookExtensions.kt Line 53-54）
  bool get isLocalTxt => isLocal && originName.toLowerCase().endsWith('.txt');

  /// 是否不在书架上（对应原项目 BookExtensions.kt Line 82-83）
  bool get isNotShelf => isType(BookType.notShelf);

  /// 是否是音频书籍（对应原项目 BookExtensions.kt Line 39-40）
  bool get isAudio => isType(BookType.audio);

  /// 是否是视频书籍（对应原项目 BookExtensions.kt Line 44-45）
  bool get isVideo => isType(BookType.video);

  /// 是否是漫画书籍（对应原项目 BookExtensions.kt Line 42-43）
  bool get isImage => isType(BookType.image);

  /// 是否是在线文本（对应原项目 BookExtensions.kt Line 75-76）
  ///
  /// `!isLocal && isType(BookType.text)`：正文的分页缩进、副文拼接
  /// 等分支都依赖它，不能简单用 "非本地" 代替。
  bool get isOnLineTxt => !isLocal && isType(BookType.text);

  /// 是否是 PDF 书籍（对应原项目 BookExtensions.kt Line 62-63）
  bool get isPdf => isLocal && originName.toLowerCase().endsWith('.pdf');

  /// 是否是 EPUB 书籍（对应原项目 BookExtensions.kt Line 56-57）
  bool get isEpub => isLocal && originName.toLowerCase().endsWith('.epub');

  /// 获取绝对URL（对应原项目 getAbsoluteURL）
  String getAbsoluteURL() {
    // 使用 NetworkUtils 统一处理 URL 解析
    return NetworkUtils.getAbsoluteURL(bookUrl, tocUrl);
  }

  // ==================== P1 优先级方法 ====================

  /// 转换为搜索书籍对象（对应原项目 toSearchBook）
  SearchBook toSearchBook() {
    final searchBook = SearchBook(
      name: name,
      author: author,
      kind: kind,
      bookUrl: bookUrl,
      origin: origin,
      originName: originName,
      type: type,
      wordCount: wordCount,
      latestChapterTitle: latestChapterTitle,
      coverUrl: coverUrl,
      intro: intro,
      tocUrl: tocUrl,
      originOrder: originOrder,
      variable: variable,
    );
    searchBook.infoHtml = infoHtml;
    return searchBook;
  }

  /// 迁移旧书籍信息到新书籍（对应原项目 Book.migrateTo Line 341-358）
  ///
  /// 将旧书籍的用户自定义数据迁移到新书籍中，包括：
  /// - 阅读进度（通过 BookHelp.getDurChapter 智能匹配章节）
  /// - 分组、排序、自定义封面/简介/标签
  /// - canUpdate、readConfig 等设置
  ///
  /// [newBook] 新书籍对象
  /// [toc] 章节目录列表
  /// 返回更新后的新书籍对象
  Future<Book> migrateTo(Book newBook, List<BookChapter> toc) async {
    // 计算新的当前章节索引（对应原项目 BookHelp.getDurChapter）
    newBook.durChapterIndex = BookHelp.getDurChapter(this, toc);

    // 获取显示标题（对应原项目 toc[newBook.durChapterIndex].getDisplayTitle(...)）
    if (toc.isNotEmpty &&
        newBook.durChapterIndex >= 0 &&
        newBook.durChapterIndex < toc.length) {
      final contentProcessor = await ContentProcessor.getAsync(newBook);
      newBook.durChapterTitle = toc[newBook.durChapterIndex].getDisplayTitle(
        replaceRules: contentProcessor.getTitleReplaceRules(),
        useReplace: getUseReplaceRule(),
      );
    }

    // 迁移其他字段（对应原项目 Line 348-357）
    newBook.durChapterPos = durChapterPos;
    newBook.durChapterTime = durChapterTime;
    newBook.group = group;
    newBook.order = order;
    newBook.customCoverUrl = customCoverUrl;
    // 上游 Book.kt:458：本地固化封面随换源迁移，否则历史封面丢失
    newBook.persistedCoverUrl = persistedCoverUrl;
    newBook.customIntro = customIntro;
    newBook.customTag = customTag;
    newBook.canUpdate = canUpdate;
    newBook.readConfig = readConfig;

    return newBook;
  }

  /// 获取文件夹名称（对应原项目 getFolderName）
  ///
  /// 使用缓存优化，避免重复计算
  String? _folderNameCache;

  String getFolderName() {
    if (_folderNameCache != null) {
      return _folderNameCache!;
    }
    _folderNameCache = getFolderNameNoCache();
    return _folderNameCache!;
  }

  /// 获取文件夹名称（不含缓存，对应原项目 getFolderNameNoCache）
  ///
  /// 防止书名过长，只取前9位 + MD5(bookUrl)的16位
  String getFolderNameNoCache() {
    // 移除文件名非法字符
    final cleanName = name.replaceAll(AppPattern.fileNameRegex, '');
    // 取前9个字符
    final namePart = cleanName.substring(
      0,
      cleanName.length < 9 ? cleanName.length : 9,
    );
    // 添加16位MD5
    final md5Part = MD5Utils.md5Encode16(bookUrl);
    return '$namePart$md5Part';
  }

  /// 模拟总章节数（对应原项目 simulatedTotalChapterNum）
  ///
  /// 如果启用阅读模拟，则根据日期计算已解锁章节数
  int simulatedTotalChapterNum() {
    if (getReadSimulating()) {
      final startDate = getStartDate();
      if (startDate != null) {
        final now = DateTime.now();
        final start = DateTime.parse(startDate);
        final daysPassed = now.difference(start).inDays + 1;
        final chaptersToUnlock =
            (getStartChapter() ?? 0) + (daysPassed * getDailyChapters());
        return chaptersToUnlock < totalChapterNum
            ? chaptersToUnlock
            : totalChapterNum;
      }
    }
    return totalChapterNum;
  }

  /// 最后一章索引 getter（对应原项目 lastChapterIndex）
  int get lastChapterIndex => totalChapterNum - 1;

  // ==================== P2 优先级方法 ====================

  /// 获取真实作者（去除作者标记，对应原项目 getRealAuthor）
  String getRealAuthor() {
    return author.replaceAll(AppPattern.authorRegex, '');
  }

  /// 更新自定义简介（对应原项目 upCustomIntro）
  void upCustomIntro() {
    customIntro = intro;
  }

  /// 获取文件字符集（对应原项目 fileCharset）
  ///
  /// 原项目是 `charset(charset ?: "UTF-8")`，即 JVM 的 `Charset.forName`——
  /// **任意合法编码名都能解析**。
  ///
  /// 之前这里用 `Encoding.getByName`，它只认 Dart 内置的那几个
  /// （utf-8 / latin1 / ascii / system），`GBK` 返回 null 从而静默降级成 UTF-8。
  /// 后果：本地 GBK 编码的 txt（中文小说最常见的来源）检测出 charset='GBK' 后
  /// 仍被按 UTF-8 解码 → **整本乱码**；同时 `TextFile._decodeBytes` 与
  /// `_stringToByteLength` 里 `charset == gbk` 的分支永远走不到，
  /// 连章节字节长度都会算错（章节定位偏移）。
  ///
  /// 改用 `charset` 包的 [Charset.getByName]（约 330 个编码名）。
  /// 该包没有实现 big5，由 [AppCharset] 顶上 legava 自带的 Big5 码表
  /// （见 lib/utils/big5_codec.dart，码表从 JDK 25 导出并与 JDK 全码位对拍通过）。
  /// 剩余未覆盖的编码见评审文档待办 25-C（EUC-KR 不全、EUC-JP 半角/全角取舍）。
  Encoding fileCharset() {
    final charsetName = charset ?? 'UTF-8';
    try {
      return AppCharset.getByName(charsetName, utf8) ?? utf8;
    } catch (e) {
      return utf8;
    }
  }

  /// 获取阅读配置（懒加载，对应原项目 config getter）
  ReadConfig get config {
    readConfig ??= ReadConfig();
    return readConfig!;
  }

  // ==================== P3 优先级方法（ReadConfig 代理）====================

  /// 设置目录反转（对应原项目 setReverseToc）
  void setReverseToc(bool reverseToc) {
    config.reverseToc = reverseToc;
  }

  /// 获取目录反转状态（对应原项目 getReverseToc）
  bool getReverseToc() {
    return config.reverseToc;
  }

  // 目录显示反转 / 展开（对应上游 Book.kt:214-226）
  void setReverseTocDisplay(bool reversed) => config.reverseTocDisplay = reversed;
  bool getReverseTocDisplay() => config.reverseTocDisplay;
  void setTocExpanded(bool expanded) => config.tocExpanded = expanded;
  bool getTocExpanded() => config.tocExpanded;

  // 播放模式 / 倍速（对应上游 Book.kt:366-381）
  void setPlayMode(int playMode) => config.playMode = playMode;
  int getPlayMode() => config.playMode;
  void setPlaySpeed(double playSpeed) => config.playSpeed = playSpeed;
  double getPlaySpeed() => config.playSpeed;

  /// 设置是否使用替换规则（对应原项目 setUseReplaceRule）
  void setUseReplaceRule(bool useReplaceRule) {
    config.useReplaceRule = useReplaceRule;
  }

  /// 获取是否使用替换规则（对应原项目 getUseReplaceRule）
  bool getUseReplaceRule() {
    final useReplaceRule = config.useReplaceRule;
    if (useReplaceRule != null) {
      return useReplaceRule;
    }
    // 图片类书源、EPUB本地默认关闭净化
    if (isImage || isEpub) {
      return false;
    }
    // 从 AppConfig 获取默认值（对应原项目 AppConfig.replaceEnableDefault）
    //
    // AppConfig 未初始化时（后台 isolate / 单测）不能抛异常：
    // 章节解析会整条中断，表现为「目录页一解析就崩」。
    try {
      return AppConfig.instance.replaceEnableDefault;
    } catch (_) {
      return false;
    }
  }

  /// 设置重新分段（对应原项目 setReSegment）
  void setReSegment(bool reSegment) {
    config.reSegment = reSegment;
  }

  /// 获取重新分段状态（对应原项目 getReSegment）
  bool getReSegment() {
    return config.reSegment;
  }

  /// 设置翻页动画（对应原项目 setPageAnim）
  void setPageAnim(int? pageAnim) {
    config.pageAnim = pageAnim;
  }

  /// 获取翻页动画（对应原项目 getPageAnim）
  int getPageAnim() {
    var pageAnim = config.pageAnim;
    pageAnim ??= 0;
    if (pageAnim < 0) {
      // 从 ReadBookConfig 获取默认值（对应原项目 ReadBookConfig.pageAnim）
      pageAnim = ReadBookConfig.instance.pageAnim;
    }
    return pageAnim;
  }

  /// 设置图片样式（对应原项目 setImageStyle）
  void setImageStyle(String? imageStyle) {
    config.imageStyle = imageStyle;
  }

  /// 获取图片样式（对应原项目 getImageStyle）
  String? getImageStyle() {
    return config.imageStyle;
  }

  /// 设置TTS引擎（对应原项目 setTtsEngine）
  void setTtsEngine(String? ttsEngine) {
    config.ttsEngine = ttsEngine;
  }

  /// 获取TTS引擎（对应原项目 getTtsEngine）
  String? getTtsEngine() {
    return config.ttsEngine;
  }

  /// 设置分割长章节（对应原项目 setSplitLongChapter）
  void setSplitLongChapter(bool splitLongChapter) {
    config.splitLongChapter = splitLongChapter;
  }

  /// 获取分割长章节状态（对应原项目 getSplitLongChapter）
  bool getSplitLongChapter() {
    return config.splitLongChapter;
  }

  /// 设置阅读模拟（对应原项目 setReadSimulating）
  void setReadSimulating(bool readSimulating) {
    config.readSimulating = readSimulating;
  }

  /// 获取阅读模拟状态（对应原项目 getReadSimulating）
  bool getReadSimulating() {
    return config.readSimulating;
  }

  /// 设置开始日期（对应原项目 setStartDate）
  void setStartDate(String? startDate) {
    config.startDate = startDate;
  }

  /// 获取开始日期（对应原项目 getStartDate）
  String? getStartDate() {
    if (!config.readSimulating || config.startDate == null) {
      return DateTime.now().toIso8601String();
    }
    return config.startDate;
  }

  /// 设置开始章节（对应原项目 setStartChapter）
  void setStartChapter(int? startChapter) {
    config.startChapter = startChapter;
  }

  /// 获取开始章节（对应原项目 getStartChapter）
  int? getStartChapter() {
    if (config.readSimulating) {
      return config.startChapter ?? 0;
    }
    return durChapterIndex;
  }

  /// 设置每日章节数（对应原项目 setDailyChapters）
  void setDailyChapters(int dailyChapters) {
    config.dailyChapters = dailyChapters;
  }

  /// 获取每日章节数（对应原项目 getDailyChapters）
  int getDailyChapters() {
    return config.dailyChapters;
  }

  /// 检查删除标签（对应原项目 getDelTag）
  bool getDelTag(int tag) {
    return (config.delTag & tag) == tag;
  }

  /// 添加删除标签（对应原项目 addDelTag）
  void addDelTag(int tag) {
    config.delTag = config.delTag | tag;
  }

  /// 移除删除标签（对应原项目 removeDelTag）
  void removeDelTag(int tag) {
    config.delTag = config.delTag & (~tag);
  }

  // ==================== 原项目其他方法 ====================

  /// 释放HTML数据（对应原项目 releaseHtmlData）
  void releaseHtmlData() {
    infoHtml = null;
    tocHtml = null;
  }

  /// 创建书签（对应原项目 createBookMark）
  Bookmark createBookMark() {
    return Bookmark(bookName: name, bookAuthor: author);
  }

  // ==================== 常量定义（对应原项目 companion object）====================

  /// h标签标记（对应原项目 hTag）
  static const int hTag = 2;

  /// ruby标签标记（对应原项目 rubyTag）
  static const int rubyTag = 4;

  /// 图片样式-默认（对应原项目 imgStyleDefault）
  static const String imgStyleDefault = 'DEFAULT';

  /// 图片样式-全屏（对应原项目 imgStyleFull）
  static const String imgStyleFull = 'FULL';

  /// 图片样式-文字环绕（对应原项目 imgStyleText）
  static const String imgStyleText = 'TEXT';

  /// 图片样式-单页（对应原项目 imgStyleSingle）
  static const String imgStyleSingle = 'SINGLE';

  // ==================== 数据库操作方法（对应原项目 Book.kt L367-380）====================

  /// 保存书籍（对应原项目 save）
  ///
  /// 直接调用 appDb.bookDao 进行插入或更新
  Future<void> save() async {
    try {
      // 检查书籍是否已存在（对应原项目 appDb.bookDao.has(bookUrl)）
      final exists = await appDb.bookDao.has(bookUrl);

      if (exists) {
        // 如果已存在，更新（对应原项目 appDb.bookDao.update(this)）
        await appDb.bookDao.updateBook(book: this);
      } else {
        // 如果不存在，插入（对应原项目 appDb.bookDao.insert(this)）
        await appDb.bookDao.insertBook(book: this);
      }
    } catch (e) {
      rethrow;
    }
  }

  /// 删除书籍（对应原项目 delete）
  ///
  /// **参数**:
  /// - `clearReadState`: 是否同时清除 ReadBook 状态（默认 false）
  /// - `onClearReadState`: 清除阅读状态的回调函数（可选）
  ///
  /// **使用示例**:
  /// ```dart
  /// // 方式1: 仅删除数据库记录
  /// await book.delete();
  ///
  /// // 方式2: 通过 Riverpod 清除阅读状态
  /// await book.delete(
  ///   clearReadState: true,
  ///   onClearReadState: () => ref.read(readBookProvider.notifier).closeBook(),
  /// );
  ///
  /// // 方式3: 使用 ReadBookNotifier.deleteBook()（推荐）
  /// await ref.read(readBookProvider.notifier).deleteBook(book);
  /// ```
  Future<void> delete({
    bool clearReadState = false,
    VoidCallback? onClearReadState,
  }) async {
    try {
      if (clearReadState && onClearReadState != null) {
        onClearReadState();
      }
      await appDb.bookDao.deleteBook(book: this);
      await appDb.bookChapterDao.deleteByBook(bookUrl);
      if (isLocal) {
        await BookHelp.clearCacheByBook(this);
      }
      postEvent(EventBus.upBookShelf, bookUrl);
    } catch (e) {
      rethrow;
    }
  }

  // ==================== Converters 静态方法（对应原项目 Book.Converters）====================

  /// 将 ReadConfig 序列化为 JSON 字符串（对应原项目 readConfigToString）
  static String readConfigToString(ReadConfig? config) {
    if (config == null) return 'null';
    return jsonEncode(config.toJson());
  }

  /// 从 JSON 字符串反序列化为 ReadConfig（对应原项目 stringToReadConfig）
  static ReadConfig? stringToReadConfig(String? json) {
    if (json == null || json.isEmpty || json == 'null') {
      return null;
    }
    try {
      final Map<String, dynamic> jsonData =
          jsonDecode(json) as Map<String, dynamic>;
      return ReadConfig.fromJson(jsonData);
    } catch (e) {
      return null;
    }
  }
}

/// 段落阅读模式的阅读位置锚点
///
/// 对应原项目 `Book.ParagraphAnchor`（Book.kt Line 499-504）。
/// 同一章节位置可能同时命中正文与图片，单靠字符位置无法区分，
/// 因此额外记录段落项 id；章节 url 用于判定锚点是否仍属于当前章。
class ParagraphAnchor {
  final String chapterUrl;
  final String itemId;
  final int chapterPosition;

  const ParagraphAnchor({
    required this.chapterUrl,
    required this.itemId,
    required this.chapterPosition,
  });

  factory ParagraphAnchor.fromJson(Map<String, dynamic> json) =>
      ParagraphAnchor(
        // 上游 GSON 直接输出 camelCase，本端 ReadConfig 走 snake_case，
        // 两种键都兼容，避免旧备份/上游数据互通时锚点丢失。
        chapterUrl:
            (json['chapter_url'] ?? json['chapterUrl']) as String? ?? '',
        itemId: (json['item_id'] ?? json['itemId']) as String? ?? '',
        chapterPosition:
            ((json['chapter_position'] ?? json['chapterPosition']) as num?)
                ?.toInt() ??
            0,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'chapter_url': chapterUrl,
    'item_id': itemId,
    'chapter_position': chapterPosition,
  };

  static ParagraphAnchor? maybeFromJson(Object? value) {
    if (value is Map) {
      return ParagraphAnchor.fromJson(Map<String, dynamic>.from(value));
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ParagraphAnchor &&
      other.chapterUrl == chapterUrl &&
      other.itemId == itemId &&
      other.chapterPosition == chapterPosition;

  @override
  int get hashCode => Object.hash(chapterUrl, itemId, chapterPosition);
}

/// 阅读配置 - 对应原 Android 项目的 Book.ReadConfig
@JsonSerializable()
class ReadConfig {
  @JsonKey(name: 'reverse_toc', defaultValue: false)
  bool reverseToc;

  /// 目录界面显示反转（不同于 reverseToc 的正文方向，对应上游 reverseTocDisplay）
  @JsonKey(name: 'reverse_toc_display', defaultValue: false)
  bool reverseTocDisplay;

  /// 目录展开状态（对应上游 tocExpanded）
  @JsonKey(name: 'toc_expanded', defaultValue: true)
  bool tocExpanded;

  /// 播放模式（对应上游 playMode）
  @JsonKey(name: 'play_mode', defaultValue: 0)
  int playMode;

  /// 播放倍速（对应上游 playSpeed）
  @JsonKey(name: 'play_speed', defaultValue: 1.0)
  double playSpeed;

  @JsonKey(name: 'page_anim')
  int? pageAnim;

  @JsonKey(name: 're_segment', defaultValue: false)
  bool reSegment;

  @JsonKey(name: 'image_style')
  String? imageStyle;

  @JsonKey(name: 'use_replace_rule')
  bool? useReplaceRule;

  @JsonKey(name: 'del_tag', defaultValue: 0)
  int delTag;

  @JsonKey(name: 'tts_engine')
  String? ttsEngine;

  @JsonKey(name: 'split_long_chapter', defaultValue: true)
  bool splitLongChapter;

  @JsonKey(name: 'read_simulating', defaultValue: false)
  bool readSimulating;

  @JsonKey(name: 'start_date')
  String? startDate; // ISO8601 format

  @JsonKey(name: 'start_chapter')
  int? startChapter;

  @JsonKey(name: 'daily_chapters', defaultValue: 3)
  int dailyChapters;

  /// 本书手动选择的替换规则 ID 列表
  /// （对应原项目 BookConfig.manualReplaceRuleIds；空列表 = 未手动选择）
  @JsonKey(name: 'manual_replace_rule_ids', defaultValue: <int>[])
  List<int> manualReplaceRuleIds;

  /// 段落阅读模式的阅读位置锚点（对应原项目 ReadConfig.paragraphAnchor）
  ///
  /// 不交给 json_serializable 生成，由 [ReadConfig.fromJson]/[toJson] 手动接入，
  /// 避免改动生成文件；旧数据没有该字段时保持 null。
  @JsonKey(includeFromJson: false, includeToJson: false)
  ParagraphAnchor? paragraphAnchor;

  /// 音频跳过片头片尾是否使用全局设置（对应上游 ReadConfig.useGlobalAudioSkip）
  ///
  /// 上游 `ReadConfig(useGlobalAudioSkip = true)`，即默认跟随全局。
  @JsonKey(includeFromJson: false, includeToJson: false)
  bool useGlobalAudioSkip;

  /// 本书自定义的跳过片头秒数（useGlobalAudioSkip 为 false 时生效）
  @JsonKey(includeFromJson: false, includeToJson: false)
  int openCredits;

  /// 本书自定义的跳过片尾秒数
  @JsonKey(includeFromJson: false, includeToJson: false)
  int closeCredits;

  ReadConfig({
    this.reverseToc = false,
    this.reverseTocDisplay = false,
    this.tocExpanded = true,
    this.playMode = 0,
    this.playSpeed = 1.0,
    this.pageAnim,
    this.reSegment = false,
    this.imageStyle,
    this.useReplaceRule,
    this.delTag = 0,
    this.ttsEngine,
    this.splitLongChapter = true,
    this.readSimulating = false,
    this.startDate,
    this.startChapter,
    this.dailyChapters = 3,
    List<int>? manualReplaceRuleIds,
    this.paragraphAnchor,
    this.useGlobalAudioSkip = true,
    this.openCredits = 0,
    this.closeCredits = 0,
  }) : manualReplaceRuleIds = manualReplaceRuleIds ?? <int>[];

  factory ReadConfig.fromJson(Map<String, dynamic> json) {
    final snakeJson = JsonUtils.camelToSnakeKeys(json);
    final config = _$ReadConfigFromJson(snakeJson);
    config.paragraphAnchor = ParagraphAnchor.maybeFromJson(
      snakeJson['paragraph_anchor'] ?? json['paragraphAnchor'],
    );
    // 音频跳片头片尾：上游默认 useGlobalAudioSkip=true、两个秒数为 0
    final useGlobal =
        snakeJson['use_global_audio_skip'] ?? json['useGlobalAudioSkip'];
    config.useGlobalAudioSkip = useGlobal is bool ? useGlobal : true;
    config.openCredits =
        ((snakeJson['open_credits'] ?? json['openCredits']) as num?)
            ?.toInt() ??
        0;
    config.closeCredits =
        ((snakeJson['close_credits'] ?? json['closeCredits']) as num?)
            ?.toInt() ??
        0;
    return config;
  }

  Map<String, dynamic> toJson() {
    final jsonMap = _$ReadConfigToJson(this);
    final anchor = paragraphAnchor;
    if (anchor != null) {
      jsonMap['paragraph_anchor'] = anchor.toJson();
    }
    // 只在非默认值时写出，避免污染旧数据
    if (!useGlobalAudioSkip) {
      jsonMap['use_global_audio_skip'] = useGlobalAudioSkip;
    }
    if (openCredits != 0) jsonMap['open_credits'] = openCredits;
    if (closeCredits != 0) jsonMap['close_credits'] = closeCredits;
    return jsonMap;
  }

  ReadConfig copyWith({
    bool? reverseToc,
    // 上一批补的 4 个字段必须进 copyWith，否则派生配置时会被静默重置
    bool? reverseTocDisplay,
    bool? tocExpanded,
    int? playMode,
    double? playSpeed,
    int? pageAnim,
    bool? reSegment,
    String? imageStyle,
    bool? useReplaceRule,
    int? delTag,
    String? ttsEngine,
    bool? splitLongChapter,
    bool? readSimulating,
    String? startDate,
    int? startChapter,
    int? dailyChapters,
    List<int>? manualReplaceRuleIds,
    ParagraphAnchor? paragraphAnchor,
    bool? useGlobalAudioSkip,
    int? openCredits,
    int? closeCredits,
  }) {
    return ReadConfig(
      reverseToc: reverseToc ?? this.reverseToc,
      reverseTocDisplay: reverseTocDisplay ?? this.reverseTocDisplay,
      tocExpanded: tocExpanded ?? this.tocExpanded,
      playMode: playMode ?? this.playMode,
      playSpeed: playSpeed ?? this.playSpeed,
      pageAnim: pageAnim ?? this.pageAnim,
      reSegment: reSegment ?? this.reSegment,
      imageStyle: imageStyle ?? this.imageStyle,
      useReplaceRule: useReplaceRule ?? this.useReplaceRule,
      delTag: delTag ?? this.delTag,
      ttsEngine: ttsEngine ?? this.ttsEngine,
      splitLongChapter: splitLongChapter ?? this.splitLongChapter,
      readSimulating: readSimulating ?? this.readSimulating,
      startDate: startDate ?? this.startDate,
      startChapter: startChapter ?? this.startChapter,
      dailyChapters: dailyChapters ?? this.dailyChapters,
      manualReplaceRuleIds: manualReplaceRuleIds ?? this.manualReplaceRuleIds,
      paragraphAnchor: paragraphAnchor ?? this.paragraphAnchor,
      useGlobalAudioSkip: useGlobalAudioSkip ?? this.useGlobalAudioSkip,
      openCredits: openCredits ?? this.openCredits,
      closeCredits: closeCredits ?? this.closeCredits,
    );
  }

  /// 实际生效的跳过片头秒数（对应上游 Book.getOpenCredits）
  int get effectiveOpenCredits =>
      useGlobalAudioSkip ? AppConfig.instance.audioSkipOpenCredits : openCredits;

  /// 实际生效的跳过片尾秒数（对应上游 Book.getCloseCredits）
  int get effectiveCloseCredits => useGlobalAudioSkip
      ? AppConfig.instance.audioSkipCloseCredits
      : closeCredits;
}

/// Book 扩展方法
extension BookExtensions on Book {
  /// 检查本地书籍是否被修改（对应原项目 BookExtensions.isLocalModified Line 296-298）
  ///
  /// **返回值**：
  /// - `true`: 本地书籍文件最后修改时间 > latestChapterTime
  /// - `false`: 非本地书籍或文件未修改
  Future<bool> isLocalModified() async {
    if (!isLocal) {
      return false;
    }

    final lastModified = await LocalBookUtils.getLastModified(this);
    if (lastModified == null) {
      return false;
    }

    return lastModified > latestChapterTime;
  }

  /// 模拟总章节数（对应原项目 Book.simulatedTotalChapterNum）
  ///
  /// **原项目逻辑**：
  /// - 如果 totalChapterNum > 0，返回 totalChapterNum
  /// - 否则返回 1（至少有一章）
  ///
  /// **用途**：
  /// 用于计算最新章节标题的索引位置
  int simulatedTotalChapterNum() {
    return totalChapterNum > 0 ? totalChapterNum : 1;
  }

  /// 是否阅读模拟（对应原项目 BookExtensions.readSimulating Line 368-370）
  ///
  /// **返回值**：config.readSimulating
  bool readSimulating() {
    return config.readSimulating;
  }
}

/// 封面同源判定（对应上游 Book.kt:coverSourceOrigin）
///
/// 自定义封面与书源同 baseUrl 时才返回 origin 供 Referer 使用；
/// 无自定义封面、或任一方不是合法 URL 时按上游口径处理。
String? coverSourceOrigin(String origin, String? customCoverUrl) {
  final customUrl = customCoverUrl?.trim();
  if (customUrl == null || customUrl.isEmpty) return origin;
  final sourceBase = NetworkUtils.getBaseUrl(origin);
  final coverBase = NetworkUtils.getBaseUrl(customUrl);
  if (sourceBase == null || coverBase == null) return null;
  return sourceBase.toLowerCase() == coverBase.toLowerCase() ? origin : null;
}