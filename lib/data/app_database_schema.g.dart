// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database_schema.dart';

// ignore_for_file: type=lint
class $BooksTable extends Books with TableInfo<$BooksTable, Book> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BooksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookUrlMeta = const VerificationMeta(
    'bookUrl',
  );
  @override
  late final GeneratedColumn<String> bookUrl = GeneratedColumn<String>(
    'book_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tocUrlMeta = const VerificationMeta('tocUrl');
  @override
  late final GeneratedColumn<String> tocUrl = GeneratedColumn<String>(
    'toc_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('loc_book'),
  );
  static const VerificationMeta _originNameMeta = const VerificationMeta(
    'originName',
  );
  @override
  late final GeneratedColumn<String> originName = GeneratedColumn<String>(
    'origin_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _authorMeta = const VerificationMeta('author');
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
    'author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customTagMeta = const VerificationMeta(
    'customTag',
  );
  @override
  late final GeneratedColumn<String> customTag = GeneratedColumn<String>(
    'custom_tag',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customCoverUrlMeta = const VerificationMeta(
    'customCoverUrl',
  );
  @override
  late final GeneratedColumn<String> customCoverUrl = GeneratedColumn<String>(
    'custom_cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _introMeta = const VerificationMeta('intro');
  @override
  late final GeneratedColumn<String> intro = GeneratedColumn<String>(
    'intro',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customIntroMeta = const VerificationMeta(
    'customIntro',
  );
  @override
  late final GeneratedColumn<String> customIntro = GeneratedColumn<String>(
    'custom_intro',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _charsetMeta = const VerificationMeta(
    'charset',
  );
  @override
  late final GeneratedColumn<String> charset = GeneratedColumn<String>(
    'charset',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<int> type = GeneratedColumn<int>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _groupMeta = const VerificationMeta('group');
  @override
  late final GeneratedColumn<int> group = GeneratedColumn<int>(
    'group',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _latestChapterTitleMeta =
      const VerificationMeta('latestChapterTitle');
  @override
  late final GeneratedColumn<String> latestChapterTitle =
      GeneratedColumn<String>(
        'latest_chapter_title',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _latestChapterTimeMeta = const VerificationMeta(
    'latestChapterTime',
  );
  @override
  late final GeneratedColumn<int> latestChapterTime = GeneratedColumn<int>(
    'latest_chapter_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastCheckTimeMeta = const VerificationMeta(
    'lastCheckTime',
  );
  @override
  late final GeneratedColumn<int> lastCheckTime = GeneratedColumn<int>(
    'last_check_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastCheckCountMeta = const VerificationMeta(
    'lastCheckCount',
  );
  @override
  late final GeneratedColumn<int> lastCheckCount = GeneratedColumn<int>(
    'last_check_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalChapterNumMeta = const VerificationMeta(
    'totalChapterNum',
  );
  @override
  late final GeneratedColumn<int> totalChapterNum = GeneratedColumn<int>(
    'total_chapter_num',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durChapterTitleMeta = const VerificationMeta(
    'durChapterTitle',
  );
  @override
  late final GeneratedColumn<String> durChapterTitle = GeneratedColumn<String>(
    'dur_chapter_title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durChapterIndexMeta = const VerificationMeta(
    'durChapterIndex',
  );
  @override
  late final GeneratedColumn<int> durChapterIndex = GeneratedColumn<int>(
    'dur_chapter_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durChapterPosMeta = const VerificationMeta(
    'durChapterPos',
  );
  @override
  late final GeneratedColumn<int> durChapterPos = GeneratedColumn<int>(
    'dur_chapter_pos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durChapterTimeMeta = const VerificationMeta(
    'durChapterTime',
  );
  @override
  late final GeneratedColumn<int> durChapterTime = GeneratedColumn<int>(
    'dur_chapter_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _wordCountMeta = const VerificationMeta(
    'wordCount',
  );
  @override
  late final GeneratedColumn<String> wordCount = GeneratedColumn<String>(
    'word_count',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _canUpdateMeta = const VerificationMeta(
    'canUpdate',
  );
  @override
  late final GeneratedColumn<int> canUpdate = GeneratedColumn<int>(
    'can_update',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
    'order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _originOrderMeta = const VerificationMeta(
    'originOrder',
  );
  @override
  late final GeneratedColumn<int> originOrder = GeneratedColumn<int>(
    'origin_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _readConfigMeta = const VerificationMeta(
    'readConfig',
  );
  @override
  late final GeneratedColumn<String> readConfig = GeneratedColumn<String>(
    'read_config',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncTimeMeta = const VerificationMeta(
    'syncTime',
  );
  @override
  late final GeneratedColumn<int> syncTime = GeneratedColumn<int>(
    'sync_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _persistedCoverUrlMeta = const VerificationMeta(
    'persistedCoverUrl',
  );
  @override
  late final GeneratedColumn<String> persistedCoverUrl =
      GeneratedColumn<String>(
        'persisted_cover_url',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _durVolumeIndexMeta = const VerificationMeta(
    'durVolumeIndex',
  );
  @override
  late final GeneratedColumn<int> durVolumeIndex = GeneratedColumn<int>(
    'dur_volume_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _chapterInVolumeIndexMeta =
      const VerificationMeta('chapterInVolumeIndex');
  @override
  late final GeneratedColumn<int> chapterInVolumeIndex = GeneratedColumn<int>(
    'chapter_in_volume_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    bookUrl,
    tocUrl,
    origin,
    originName,
    name,
    author,
    kind,
    customTag,
    coverUrl,
    customCoverUrl,
    intro,
    customIntro,
    charset,
    type,
    group,
    latestChapterTitle,
    latestChapterTime,
    lastCheckTime,
    lastCheckCount,
    totalChapterNum,
    durChapterTitle,
    durChapterIndex,
    durChapterPos,
    durChapterTime,
    wordCount,
    canUpdate,
    order,
    originOrder,
    variable,
    readConfig,
    syncTime,
    persistedCoverUrl,
    durVolumeIndex,
    chapterInVolumeIndex,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'books';
  @override
  VerificationContext validateIntegrity(
    Insertable<Book> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_url')) {
      context.handle(
        _bookUrlMeta,
        bookUrl.isAcceptableOrUnknown(data['book_url']!, _bookUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_bookUrlMeta);
    }
    if (data.containsKey('toc_url')) {
      context.handle(
        _tocUrlMeta,
        tocUrl.isAcceptableOrUnknown(data['toc_url']!, _tocUrlMeta),
      );
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    }
    if (data.containsKey('origin_name')) {
      context.handle(
        _originNameMeta,
        originName.isAcceptableOrUnknown(data['origin_name']!, _originNameMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('author')) {
      context.handle(
        _authorMeta,
        author.isAcceptableOrUnknown(data['author']!, _authorMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('custom_tag')) {
      context.handle(
        _customTagMeta,
        customTag.isAcceptableOrUnknown(data['custom_tag']!, _customTagMeta),
      );
    }
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('custom_cover_url')) {
      context.handle(
        _customCoverUrlMeta,
        customCoverUrl.isAcceptableOrUnknown(
          data['custom_cover_url']!,
          _customCoverUrlMeta,
        ),
      );
    }
    if (data.containsKey('intro')) {
      context.handle(
        _introMeta,
        intro.isAcceptableOrUnknown(data['intro']!, _introMeta),
      );
    }
    if (data.containsKey('custom_intro')) {
      context.handle(
        _customIntroMeta,
        customIntro.isAcceptableOrUnknown(
          data['custom_intro']!,
          _customIntroMeta,
        ),
      );
    }
    if (data.containsKey('charset')) {
      context.handle(
        _charsetMeta,
        charset.isAcceptableOrUnknown(data['charset']!, _charsetMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    }
    if (data.containsKey('group')) {
      context.handle(
        _groupMeta,
        group.isAcceptableOrUnknown(data['group']!, _groupMeta),
      );
    }
    if (data.containsKey('latest_chapter_title')) {
      context.handle(
        _latestChapterTitleMeta,
        latestChapterTitle.isAcceptableOrUnknown(
          data['latest_chapter_title']!,
          _latestChapterTitleMeta,
        ),
      );
    }
    if (data.containsKey('latest_chapter_time')) {
      context.handle(
        _latestChapterTimeMeta,
        latestChapterTime.isAcceptableOrUnknown(
          data['latest_chapter_time']!,
          _latestChapterTimeMeta,
        ),
      );
    }
    if (data.containsKey('last_check_time')) {
      context.handle(
        _lastCheckTimeMeta,
        lastCheckTime.isAcceptableOrUnknown(
          data['last_check_time']!,
          _lastCheckTimeMeta,
        ),
      );
    }
    if (data.containsKey('last_check_count')) {
      context.handle(
        _lastCheckCountMeta,
        lastCheckCount.isAcceptableOrUnknown(
          data['last_check_count']!,
          _lastCheckCountMeta,
        ),
      );
    }
    if (data.containsKey('total_chapter_num')) {
      context.handle(
        _totalChapterNumMeta,
        totalChapterNum.isAcceptableOrUnknown(
          data['total_chapter_num']!,
          _totalChapterNumMeta,
        ),
      );
    }
    if (data.containsKey('dur_chapter_title')) {
      context.handle(
        _durChapterTitleMeta,
        durChapterTitle.isAcceptableOrUnknown(
          data['dur_chapter_title']!,
          _durChapterTitleMeta,
        ),
      );
    }
    if (data.containsKey('dur_chapter_index')) {
      context.handle(
        _durChapterIndexMeta,
        durChapterIndex.isAcceptableOrUnknown(
          data['dur_chapter_index']!,
          _durChapterIndexMeta,
        ),
      );
    }
    if (data.containsKey('dur_chapter_pos')) {
      context.handle(
        _durChapterPosMeta,
        durChapterPos.isAcceptableOrUnknown(
          data['dur_chapter_pos']!,
          _durChapterPosMeta,
        ),
      );
    }
    if (data.containsKey('dur_chapter_time')) {
      context.handle(
        _durChapterTimeMeta,
        durChapterTime.isAcceptableOrUnknown(
          data['dur_chapter_time']!,
          _durChapterTimeMeta,
        ),
      );
    }
    if (data.containsKey('word_count')) {
      context.handle(
        _wordCountMeta,
        wordCount.isAcceptableOrUnknown(data['word_count']!, _wordCountMeta),
      );
    }
    if (data.containsKey('can_update')) {
      context.handle(
        _canUpdateMeta,
        canUpdate.isAcceptableOrUnknown(data['can_update']!, _canUpdateMeta),
      );
    }
    if (data.containsKey('order')) {
      context.handle(
        _orderMeta,
        order.isAcceptableOrUnknown(data['order']!, _orderMeta),
      );
    }
    if (data.containsKey('origin_order')) {
      context.handle(
        _originOrderMeta,
        originOrder.isAcceptableOrUnknown(
          data['origin_order']!,
          _originOrderMeta,
        ),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('read_config')) {
      context.handle(
        _readConfigMeta,
        readConfig.isAcceptableOrUnknown(data['read_config']!, _readConfigMeta),
      );
    }
    if (data.containsKey('sync_time')) {
      context.handle(
        _syncTimeMeta,
        syncTime.isAcceptableOrUnknown(data['sync_time']!, _syncTimeMeta),
      );
    }
    if (data.containsKey('persisted_cover_url')) {
      context.handle(
        _persistedCoverUrlMeta,
        persistedCoverUrl.isAcceptableOrUnknown(
          data['persisted_cover_url']!,
          _persistedCoverUrlMeta,
        ),
      );
    }
    if (data.containsKey('dur_volume_index')) {
      context.handle(
        _durVolumeIndexMeta,
        durVolumeIndex.isAcceptableOrUnknown(
          data['dur_volume_index']!,
          _durVolumeIndexMeta,
        ),
      );
    }
    if (data.containsKey('chapter_in_volume_index')) {
      context.handle(
        _chapterInVolumeIndexMeta,
        chapterInVolumeIndex.isAcceptableOrUnknown(
          data['chapter_in_volume_index']!,
          _chapterInVolumeIndexMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookUrl};
  @override
  Book map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Book(
      bookUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url'],
      )!,
      tocUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}toc_url'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      originName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_name'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      author: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      ),
      customTag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_tag'],
      ),
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      customCoverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_cover_url'],
      ),
      intro: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}intro'],
      ),
      customIntro: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_intro'],
      ),
      charset: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}charset'],
      ),
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}type'],
      )!,
      group: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}group'],
      )!,
      latestChapterTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}latest_chapter_title'],
      ),
      latestChapterTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}latest_chapter_time'],
      )!,
      lastCheckTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_check_time'],
      )!,
      lastCheckCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_check_count'],
      )!,
      totalChapterNum: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_chapter_num'],
      )!,
      durChapterTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dur_chapter_title'],
      ),
      durChapterIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dur_chapter_index'],
      )!,
      durChapterPos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dur_chapter_pos'],
      )!,
      durChapterTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dur_chapter_time'],
      )!,
      wordCount: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}word_count'],
      ),
      canUpdate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}can_update'],
      )!,
      order: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order'],
      )!,
      originOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}origin_order'],
      )!,
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      readConfig: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}read_config'],
      ),
      syncTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sync_time'],
      )!,
      persistedCoverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}persisted_cover_url'],
      ),
      durVolumeIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dur_volume_index'],
      )!,
      chapterInVolumeIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter_in_volume_index'],
      )!,
    );
  }

  @override
  $BooksTable createAlias(String alias) {
    return $BooksTable(attachedDatabase, alias);
  }
}

class Book extends DataClass implements Insertable<Book> {
  final String bookUrl;
  final String tocUrl;
  final String origin;
  final String originName;
  final String name;
  final String author;
  final String? kind;
  final String? customTag;
  final String? coverUrl;
  final String? customCoverUrl;
  final String? intro;
  final String? customIntro;
  final String? charset;
  final int type;
  final int group;
  final String? latestChapterTitle;
  final int latestChapterTime;
  final int lastCheckTime;
  final int lastCheckCount;
  final int totalChapterNum;
  final String? durChapterTitle;
  final int durChapterIndex;
  final int durChapterPos;
  final int durChapterTime;
  final String? wordCount;
  final int canUpdate;
  final int order;
  final int originOrder;
  final String? variable;
  final String? readConfig;
  final int syncTime;

  /// 已持久化到本地的封面路径（对应上游 persistedCoverUrl）
  ///
  /// 自定义封面选图后会存到书籍缓存目录，这里记路径；显示时优先用它，
  /// 避免网络封面 URL 过期（番茄系封面带 x-expires）后变空白。
  final String? persistedCoverUrl;

  /// 分卷书籍的当前卷索引（对应上游 durVolumeIndex）
  final int durVolumeIndex;

  /// 当前卷内的章节索引（对应上游 chapterInVolumeIndex）
  final int chapterInVolumeIndex;
  const Book({
    required this.bookUrl,
    required this.tocUrl,
    required this.origin,
    required this.originName,
    required this.name,
    required this.author,
    this.kind,
    this.customTag,
    this.coverUrl,
    this.customCoverUrl,
    this.intro,
    this.customIntro,
    this.charset,
    required this.type,
    required this.group,
    this.latestChapterTitle,
    required this.latestChapterTime,
    required this.lastCheckTime,
    required this.lastCheckCount,
    required this.totalChapterNum,
    this.durChapterTitle,
    required this.durChapterIndex,
    required this.durChapterPos,
    required this.durChapterTime,
    this.wordCount,
    required this.canUpdate,
    required this.order,
    required this.originOrder,
    this.variable,
    this.readConfig,
    required this.syncTime,
    this.persistedCoverUrl,
    required this.durVolumeIndex,
    required this.chapterInVolumeIndex,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_url'] = Variable<String>(bookUrl);
    map['toc_url'] = Variable<String>(tocUrl);
    map['origin'] = Variable<String>(origin);
    map['origin_name'] = Variable<String>(originName);
    map['name'] = Variable<String>(name);
    map['author'] = Variable<String>(author);
    if (!nullToAbsent || kind != null) {
      map['kind'] = Variable<String>(kind);
    }
    if (!nullToAbsent || customTag != null) {
      map['custom_tag'] = Variable<String>(customTag);
    }
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    if (!nullToAbsent || customCoverUrl != null) {
      map['custom_cover_url'] = Variable<String>(customCoverUrl);
    }
    if (!nullToAbsent || intro != null) {
      map['intro'] = Variable<String>(intro);
    }
    if (!nullToAbsent || customIntro != null) {
      map['custom_intro'] = Variable<String>(customIntro);
    }
    if (!nullToAbsent || charset != null) {
      map['charset'] = Variable<String>(charset);
    }
    map['type'] = Variable<int>(type);
    map['group'] = Variable<int>(group);
    if (!nullToAbsent || latestChapterTitle != null) {
      map['latest_chapter_title'] = Variable<String>(latestChapterTitle);
    }
    map['latest_chapter_time'] = Variable<int>(latestChapterTime);
    map['last_check_time'] = Variable<int>(lastCheckTime);
    map['last_check_count'] = Variable<int>(lastCheckCount);
    map['total_chapter_num'] = Variable<int>(totalChapterNum);
    if (!nullToAbsent || durChapterTitle != null) {
      map['dur_chapter_title'] = Variable<String>(durChapterTitle);
    }
    map['dur_chapter_index'] = Variable<int>(durChapterIndex);
    map['dur_chapter_pos'] = Variable<int>(durChapterPos);
    map['dur_chapter_time'] = Variable<int>(durChapterTime);
    if (!nullToAbsent || wordCount != null) {
      map['word_count'] = Variable<String>(wordCount);
    }
    map['can_update'] = Variable<int>(canUpdate);
    map['order'] = Variable<int>(order);
    map['origin_order'] = Variable<int>(originOrder);
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    if (!nullToAbsent || readConfig != null) {
      map['read_config'] = Variable<String>(readConfig);
    }
    map['sync_time'] = Variable<int>(syncTime);
    if (!nullToAbsent || persistedCoverUrl != null) {
      map['persisted_cover_url'] = Variable<String>(persistedCoverUrl);
    }
    map['dur_volume_index'] = Variable<int>(durVolumeIndex);
    map['chapter_in_volume_index'] = Variable<int>(chapterInVolumeIndex);
    return map;
  }

  BooksCompanion toCompanion(bool nullToAbsent) {
    return BooksCompanion(
      bookUrl: Value(bookUrl),
      tocUrl: Value(tocUrl),
      origin: Value(origin),
      originName: Value(originName),
      name: Value(name),
      author: Value(author),
      kind: kind == null && nullToAbsent ? const Value.absent() : Value(kind),
      customTag: customTag == null && nullToAbsent
          ? const Value.absent()
          : Value(customTag),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      customCoverUrl: customCoverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(customCoverUrl),
      intro: intro == null && nullToAbsent
          ? const Value.absent()
          : Value(intro),
      customIntro: customIntro == null && nullToAbsent
          ? const Value.absent()
          : Value(customIntro),
      charset: charset == null && nullToAbsent
          ? const Value.absent()
          : Value(charset),
      type: Value(type),
      group: Value(group),
      latestChapterTitle: latestChapterTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(latestChapterTitle),
      latestChapterTime: Value(latestChapterTime),
      lastCheckTime: Value(lastCheckTime),
      lastCheckCount: Value(lastCheckCount),
      totalChapterNum: Value(totalChapterNum),
      durChapterTitle: durChapterTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(durChapterTitle),
      durChapterIndex: Value(durChapterIndex),
      durChapterPos: Value(durChapterPos),
      durChapterTime: Value(durChapterTime),
      wordCount: wordCount == null && nullToAbsent
          ? const Value.absent()
          : Value(wordCount),
      canUpdate: Value(canUpdate),
      order: Value(order),
      originOrder: Value(originOrder),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      readConfig: readConfig == null && nullToAbsent
          ? const Value.absent()
          : Value(readConfig),
      syncTime: Value(syncTime),
      persistedCoverUrl: persistedCoverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(persistedCoverUrl),
      durVolumeIndex: Value(durVolumeIndex),
      chapterInVolumeIndex: Value(chapterInVolumeIndex),
    );
  }

  factory Book.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Book(
      bookUrl: serializer.fromJson<String>(json['bookUrl']),
      tocUrl: serializer.fromJson<String>(json['tocUrl']),
      origin: serializer.fromJson<String>(json['origin']),
      originName: serializer.fromJson<String>(json['originName']),
      name: serializer.fromJson<String>(json['name']),
      author: serializer.fromJson<String>(json['author']),
      kind: serializer.fromJson<String?>(json['kind']),
      customTag: serializer.fromJson<String?>(json['customTag']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      customCoverUrl: serializer.fromJson<String?>(json['customCoverUrl']),
      intro: serializer.fromJson<String?>(json['intro']),
      customIntro: serializer.fromJson<String?>(json['customIntro']),
      charset: serializer.fromJson<String?>(json['charset']),
      type: serializer.fromJson<int>(json['type']),
      group: serializer.fromJson<int>(json['group']),
      latestChapterTitle: serializer.fromJson<String?>(
        json['latestChapterTitle'],
      ),
      latestChapterTime: serializer.fromJson<int>(json['latestChapterTime']),
      lastCheckTime: serializer.fromJson<int>(json['lastCheckTime']),
      lastCheckCount: serializer.fromJson<int>(json['lastCheckCount']),
      totalChapterNum: serializer.fromJson<int>(json['totalChapterNum']),
      durChapterTitle: serializer.fromJson<String?>(json['durChapterTitle']),
      durChapterIndex: serializer.fromJson<int>(json['durChapterIndex']),
      durChapterPos: serializer.fromJson<int>(json['durChapterPos']),
      durChapterTime: serializer.fromJson<int>(json['durChapterTime']),
      wordCount: serializer.fromJson<String?>(json['wordCount']),
      canUpdate: serializer.fromJson<int>(json['canUpdate']),
      order: serializer.fromJson<int>(json['order']),
      originOrder: serializer.fromJson<int>(json['originOrder']),
      variable: serializer.fromJson<String?>(json['variable']),
      readConfig: serializer.fromJson<String?>(json['readConfig']),
      syncTime: serializer.fromJson<int>(json['syncTime']),
      persistedCoverUrl: serializer.fromJson<String?>(
        json['persistedCoverUrl'],
      ),
      durVolumeIndex: serializer.fromJson<int>(json['durVolumeIndex']),
      chapterInVolumeIndex: serializer.fromJson<int>(
        json['chapterInVolumeIndex'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookUrl': serializer.toJson<String>(bookUrl),
      'tocUrl': serializer.toJson<String>(tocUrl),
      'origin': serializer.toJson<String>(origin),
      'originName': serializer.toJson<String>(originName),
      'name': serializer.toJson<String>(name),
      'author': serializer.toJson<String>(author),
      'kind': serializer.toJson<String?>(kind),
      'customTag': serializer.toJson<String?>(customTag),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'customCoverUrl': serializer.toJson<String?>(customCoverUrl),
      'intro': serializer.toJson<String?>(intro),
      'customIntro': serializer.toJson<String?>(customIntro),
      'charset': serializer.toJson<String?>(charset),
      'type': serializer.toJson<int>(type),
      'group': serializer.toJson<int>(group),
      'latestChapterTitle': serializer.toJson<String?>(latestChapterTitle),
      'latestChapterTime': serializer.toJson<int>(latestChapterTime),
      'lastCheckTime': serializer.toJson<int>(lastCheckTime),
      'lastCheckCount': serializer.toJson<int>(lastCheckCount),
      'totalChapterNum': serializer.toJson<int>(totalChapterNum),
      'durChapterTitle': serializer.toJson<String?>(durChapterTitle),
      'durChapterIndex': serializer.toJson<int>(durChapterIndex),
      'durChapterPos': serializer.toJson<int>(durChapterPos),
      'durChapterTime': serializer.toJson<int>(durChapterTime),
      'wordCount': serializer.toJson<String?>(wordCount),
      'canUpdate': serializer.toJson<int>(canUpdate),
      'order': serializer.toJson<int>(order),
      'originOrder': serializer.toJson<int>(originOrder),
      'variable': serializer.toJson<String?>(variable),
      'readConfig': serializer.toJson<String?>(readConfig),
      'syncTime': serializer.toJson<int>(syncTime),
      'persistedCoverUrl': serializer.toJson<String?>(persistedCoverUrl),
      'durVolumeIndex': serializer.toJson<int>(durVolumeIndex),
      'chapterInVolumeIndex': serializer.toJson<int>(chapterInVolumeIndex),
    };
  }

  Book copyWith({
    String? bookUrl,
    String? tocUrl,
    String? origin,
    String? originName,
    String? name,
    String? author,
    Value<String?> kind = const Value.absent(),
    Value<String?> customTag = const Value.absent(),
    Value<String?> coverUrl = const Value.absent(),
    Value<String?> customCoverUrl = const Value.absent(),
    Value<String?> intro = const Value.absent(),
    Value<String?> customIntro = const Value.absent(),
    Value<String?> charset = const Value.absent(),
    int? type,
    int? group,
    Value<String?> latestChapterTitle = const Value.absent(),
    int? latestChapterTime,
    int? lastCheckTime,
    int? lastCheckCount,
    int? totalChapterNum,
    Value<String?> durChapterTitle = const Value.absent(),
    int? durChapterIndex,
    int? durChapterPos,
    int? durChapterTime,
    Value<String?> wordCount = const Value.absent(),
    int? canUpdate,
    int? order,
    int? originOrder,
    Value<String?> variable = const Value.absent(),
    Value<String?> readConfig = const Value.absent(),
    int? syncTime,
    Value<String?> persistedCoverUrl = const Value.absent(),
    int? durVolumeIndex,
    int? chapterInVolumeIndex,
  }) => Book(
    bookUrl: bookUrl ?? this.bookUrl,
    tocUrl: tocUrl ?? this.tocUrl,
    origin: origin ?? this.origin,
    originName: originName ?? this.originName,
    name: name ?? this.name,
    author: author ?? this.author,
    kind: kind.present ? kind.value : this.kind,
    customTag: customTag.present ? customTag.value : this.customTag,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    customCoverUrl: customCoverUrl.present
        ? customCoverUrl.value
        : this.customCoverUrl,
    intro: intro.present ? intro.value : this.intro,
    customIntro: customIntro.present ? customIntro.value : this.customIntro,
    charset: charset.present ? charset.value : this.charset,
    type: type ?? this.type,
    group: group ?? this.group,
    latestChapterTitle: latestChapterTitle.present
        ? latestChapterTitle.value
        : this.latestChapterTitle,
    latestChapterTime: latestChapterTime ?? this.latestChapterTime,
    lastCheckTime: lastCheckTime ?? this.lastCheckTime,
    lastCheckCount: lastCheckCount ?? this.lastCheckCount,
    totalChapterNum: totalChapterNum ?? this.totalChapterNum,
    durChapterTitle: durChapterTitle.present
        ? durChapterTitle.value
        : this.durChapterTitle,
    durChapterIndex: durChapterIndex ?? this.durChapterIndex,
    durChapterPos: durChapterPos ?? this.durChapterPos,
    durChapterTime: durChapterTime ?? this.durChapterTime,
    wordCount: wordCount.present ? wordCount.value : this.wordCount,
    canUpdate: canUpdate ?? this.canUpdate,
    order: order ?? this.order,
    originOrder: originOrder ?? this.originOrder,
    variable: variable.present ? variable.value : this.variable,
    readConfig: readConfig.present ? readConfig.value : this.readConfig,
    syncTime: syncTime ?? this.syncTime,
    persistedCoverUrl: persistedCoverUrl.present
        ? persistedCoverUrl.value
        : this.persistedCoverUrl,
    durVolumeIndex: durVolumeIndex ?? this.durVolumeIndex,
    chapterInVolumeIndex: chapterInVolumeIndex ?? this.chapterInVolumeIndex,
  );
  Book copyWithCompanion(BooksCompanion data) {
    return Book(
      bookUrl: data.bookUrl.present ? data.bookUrl.value : this.bookUrl,
      tocUrl: data.tocUrl.present ? data.tocUrl.value : this.tocUrl,
      origin: data.origin.present ? data.origin.value : this.origin,
      originName: data.originName.present
          ? data.originName.value
          : this.originName,
      name: data.name.present ? data.name.value : this.name,
      author: data.author.present ? data.author.value : this.author,
      kind: data.kind.present ? data.kind.value : this.kind,
      customTag: data.customTag.present ? data.customTag.value : this.customTag,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      customCoverUrl: data.customCoverUrl.present
          ? data.customCoverUrl.value
          : this.customCoverUrl,
      intro: data.intro.present ? data.intro.value : this.intro,
      customIntro: data.customIntro.present
          ? data.customIntro.value
          : this.customIntro,
      charset: data.charset.present ? data.charset.value : this.charset,
      type: data.type.present ? data.type.value : this.type,
      group: data.group.present ? data.group.value : this.group,
      latestChapterTitle: data.latestChapterTitle.present
          ? data.latestChapterTitle.value
          : this.latestChapterTitle,
      latestChapterTime: data.latestChapterTime.present
          ? data.latestChapterTime.value
          : this.latestChapterTime,
      lastCheckTime: data.lastCheckTime.present
          ? data.lastCheckTime.value
          : this.lastCheckTime,
      lastCheckCount: data.lastCheckCount.present
          ? data.lastCheckCount.value
          : this.lastCheckCount,
      totalChapterNum: data.totalChapterNum.present
          ? data.totalChapterNum.value
          : this.totalChapterNum,
      durChapterTitle: data.durChapterTitle.present
          ? data.durChapterTitle.value
          : this.durChapterTitle,
      durChapterIndex: data.durChapterIndex.present
          ? data.durChapterIndex.value
          : this.durChapterIndex,
      durChapterPos: data.durChapterPos.present
          ? data.durChapterPos.value
          : this.durChapterPos,
      durChapterTime: data.durChapterTime.present
          ? data.durChapterTime.value
          : this.durChapterTime,
      wordCount: data.wordCount.present ? data.wordCount.value : this.wordCount,
      canUpdate: data.canUpdate.present ? data.canUpdate.value : this.canUpdate,
      order: data.order.present ? data.order.value : this.order,
      originOrder: data.originOrder.present
          ? data.originOrder.value
          : this.originOrder,
      variable: data.variable.present ? data.variable.value : this.variable,
      readConfig: data.readConfig.present
          ? data.readConfig.value
          : this.readConfig,
      syncTime: data.syncTime.present ? data.syncTime.value : this.syncTime,
      persistedCoverUrl: data.persistedCoverUrl.present
          ? data.persistedCoverUrl.value
          : this.persistedCoverUrl,
      durVolumeIndex: data.durVolumeIndex.present
          ? data.durVolumeIndex.value
          : this.durVolumeIndex,
      chapterInVolumeIndex: data.chapterInVolumeIndex.present
          ? data.chapterInVolumeIndex.value
          : this.chapterInVolumeIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Book(')
          ..write('bookUrl: $bookUrl, ')
          ..write('tocUrl: $tocUrl, ')
          ..write('origin: $origin, ')
          ..write('originName: $originName, ')
          ..write('name: $name, ')
          ..write('author: $author, ')
          ..write('kind: $kind, ')
          ..write('customTag: $customTag, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('customCoverUrl: $customCoverUrl, ')
          ..write('intro: $intro, ')
          ..write('customIntro: $customIntro, ')
          ..write('charset: $charset, ')
          ..write('type: $type, ')
          ..write('group: $group, ')
          ..write('latestChapterTitle: $latestChapterTitle, ')
          ..write('latestChapterTime: $latestChapterTime, ')
          ..write('lastCheckTime: $lastCheckTime, ')
          ..write('lastCheckCount: $lastCheckCount, ')
          ..write('totalChapterNum: $totalChapterNum, ')
          ..write('durChapterTitle: $durChapterTitle, ')
          ..write('durChapterIndex: $durChapterIndex, ')
          ..write('durChapterPos: $durChapterPos, ')
          ..write('durChapterTime: $durChapterTime, ')
          ..write('wordCount: $wordCount, ')
          ..write('canUpdate: $canUpdate, ')
          ..write('order: $order, ')
          ..write('originOrder: $originOrder, ')
          ..write('variable: $variable, ')
          ..write('readConfig: $readConfig, ')
          ..write('syncTime: $syncTime, ')
          ..write('persistedCoverUrl: $persistedCoverUrl, ')
          ..write('durVolumeIndex: $durVolumeIndex, ')
          ..write('chapterInVolumeIndex: $chapterInVolumeIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    bookUrl,
    tocUrl,
    origin,
    originName,
    name,
    author,
    kind,
    customTag,
    coverUrl,
    customCoverUrl,
    intro,
    customIntro,
    charset,
    type,
    group,
    latestChapterTitle,
    latestChapterTime,
    lastCheckTime,
    lastCheckCount,
    totalChapterNum,
    durChapterTitle,
    durChapterIndex,
    durChapterPos,
    durChapterTime,
    wordCount,
    canUpdate,
    order,
    originOrder,
    variable,
    readConfig,
    syncTime,
    persistedCoverUrl,
    durVolumeIndex,
    chapterInVolumeIndex,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Book &&
          other.bookUrl == this.bookUrl &&
          other.tocUrl == this.tocUrl &&
          other.origin == this.origin &&
          other.originName == this.originName &&
          other.name == this.name &&
          other.author == this.author &&
          other.kind == this.kind &&
          other.customTag == this.customTag &&
          other.coverUrl == this.coverUrl &&
          other.customCoverUrl == this.customCoverUrl &&
          other.intro == this.intro &&
          other.customIntro == this.customIntro &&
          other.charset == this.charset &&
          other.type == this.type &&
          other.group == this.group &&
          other.latestChapterTitle == this.latestChapterTitle &&
          other.latestChapterTime == this.latestChapterTime &&
          other.lastCheckTime == this.lastCheckTime &&
          other.lastCheckCount == this.lastCheckCount &&
          other.totalChapterNum == this.totalChapterNum &&
          other.durChapterTitle == this.durChapterTitle &&
          other.durChapterIndex == this.durChapterIndex &&
          other.durChapterPos == this.durChapterPos &&
          other.durChapterTime == this.durChapterTime &&
          other.wordCount == this.wordCount &&
          other.canUpdate == this.canUpdate &&
          other.order == this.order &&
          other.originOrder == this.originOrder &&
          other.variable == this.variable &&
          other.readConfig == this.readConfig &&
          other.syncTime == this.syncTime &&
          other.persistedCoverUrl == this.persistedCoverUrl &&
          other.durVolumeIndex == this.durVolumeIndex &&
          other.chapterInVolumeIndex == this.chapterInVolumeIndex);
}

class BooksCompanion extends UpdateCompanion<Book> {
  final Value<String> bookUrl;
  final Value<String> tocUrl;
  final Value<String> origin;
  final Value<String> originName;
  final Value<String> name;
  final Value<String> author;
  final Value<String?> kind;
  final Value<String?> customTag;
  final Value<String?> coverUrl;
  final Value<String?> customCoverUrl;
  final Value<String?> intro;
  final Value<String?> customIntro;
  final Value<String?> charset;
  final Value<int> type;
  final Value<int> group;
  final Value<String?> latestChapterTitle;
  final Value<int> latestChapterTime;
  final Value<int> lastCheckTime;
  final Value<int> lastCheckCount;
  final Value<int> totalChapterNum;
  final Value<String?> durChapterTitle;
  final Value<int> durChapterIndex;
  final Value<int> durChapterPos;
  final Value<int> durChapterTime;
  final Value<String?> wordCount;
  final Value<int> canUpdate;
  final Value<int> order;
  final Value<int> originOrder;
  final Value<String?> variable;
  final Value<String?> readConfig;
  final Value<int> syncTime;
  final Value<String?> persistedCoverUrl;
  final Value<int> durVolumeIndex;
  final Value<int> chapterInVolumeIndex;
  final Value<int> rowid;
  const BooksCompanion({
    this.bookUrl = const Value.absent(),
    this.tocUrl = const Value.absent(),
    this.origin = const Value.absent(),
    this.originName = const Value.absent(),
    this.name = const Value.absent(),
    this.author = const Value.absent(),
    this.kind = const Value.absent(),
    this.customTag = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.customCoverUrl = const Value.absent(),
    this.intro = const Value.absent(),
    this.customIntro = const Value.absent(),
    this.charset = const Value.absent(),
    this.type = const Value.absent(),
    this.group = const Value.absent(),
    this.latestChapterTitle = const Value.absent(),
    this.latestChapterTime = const Value.absent(),
    this.lastCheckTime = const Value.absent(),
    this.lastCheckCount = const Value.absent(),
    this.totalChapterNum = const Value.absent(),
    this.durChapterTitle = const Value.absent(),
    this.durChapterIndex = const Value.absent(),
    this.durChapterPos = const Value.absent(),
    this.durChapterTime = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.canUpdate = const Value.absent(),
    this.order = const Value.absent(),
    this.originOrder = const Value.absent(),
    this.variable = const Value.absent(),
    this.readConfig = const Value.absent(),
    this.syncTime = const Value.absent(),
    this.persistedCoverUrl = const Value.absent(),
    this.durVolumeIndex = const Value.absent(),
    this.chapterInVolumeIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BooksCompanion.insert({
    required String bookUrl,
    this.tocUrl = const Value.absent(),
    this.origin = const Value.absent(),
    this.originName = const Value.absent(),
    this.name = const Value.absent(),
    this.author = const Value.absent(),
    this.kind = const Value.absent(),
    this.customTag = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.customCoverUrl = const Value.absent(),
    this.intro = const Value.absent(),
    this.customIntro = const Value.absent(),
    this.charset = const Value.absent(),
    this.type = const Value.absent(),
    this.group = const Value.absent(),
    this.latestChapterTitle = const Value.absent(),
    this.latestChapterTime = const Value.absent(),
    this.lastCheckTime = const Value.absent(),
    this.lastCheckCount = const Value.absent(),
    this.totalChapterNum = const Value.absent(),
    this.durChapterTitle = const Value.absent(),
    this.durChapterIndex = const Value.absent(),
    this.durChapterPos = const Value.absent(),
    this.durChapterTime = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.canUpdate = const Value.absent(),
    this.order = const Value.absent(),
    this.originOrder = const Value.absent(),
    this.variable = const Value.absent(),
    this.readConfig = const Value.absent(),
    this.syncTime = const Value.absent(),
    this.persistedCoverUrl = const Value.absent(),
    this.durVolumeIndex = const Value.absent(),
    this.chapterInVolumeIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : bookUrl = Value(bookUrl);
  static Insertable<Book> custom({
    Expression<String>? bookUrl,
    Expression<String>? tocUrl,
    Expression<String>? origin,
    Expression<String>? originName,
    Expression<String>? name,
    Expression<String>? author,
    Expression<String>? kind,
    Expression<String>? customTag,
    Expression<String>? coverUrl,
    Expression<String>? customCoverUrl,
    Expression<String>? intro,
    Expression<String>? customIntro,
    Expression<String>? charset,
    Expression<int>? type,
    Expression<int>? group,
    Expression<String>? latestChapterTitle,
    Expression<int>? latestChapterTime,
    Expression<int>? lastCheckTime,
    Expression<int>? lastCheckCount,
    Expression<int>? totalChapterNum,
    Expression<String>? durChapterTitle,
    Expression<int>? durChapterIndex,
    Expression<int>? durChapterPos,
    Expression<int>? durChapterTime,
    Expression<String>? wordCount,
    Expression<int>? canUpdate,
    Expression<int>? order,
    Expression<int>? originOrder,
    Expression<String>? variable,
    Expression<String>? readConfig,
    Expression<int>? syncTime,
    Expression<String>? persistedCoverUrl,
    Expression<int>? durVolumeIndex,
    Expression<int>? chapterInVolumeIndex,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookUrl != null) 'book_url': bookUrl,
      if (tocUrl != null) 'toc_url': tocUrl,
      if (origin != null) 'origin': origin,
      if (originName != null) 'origin_name': originName,
      if (name != null) 'name': name,
      if (author != null) 'author': author,
      if (kind != null) 'kind': kind,
      if (customTag != null) 'custom_tag': customTag,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (customCoverUrl != null) 'custom_cover_url': customCoverUrl,
      if (intro != null) 'intro': intro,
      if (customIntro != null) 'custom_intro': customIntro,
      if (charset != null) 'charset': charset,
      if (type != null) 'type': type,
      if (group != null) 'group': group,
      if (latestChapterTitle != null)
        'latest_chapter_title': latestChapterTitle,
      if (latestChapterTime != null) 'latest_chapter_time': latestChapterTime,
      if (lastCheckTime != null) 'last_check_time': lastCheckTime,
      if (lastCheckCount != null) 'last_check_count': lastCheckCount,
      if (totalChapterNum != null) 'total_chapter_num': totalChapterNum,
      if (durChapterTitle != null) 'dur_chapter_title': durChapterTitle,
      if (durChapterIndex != null) 'dur_chapter_index': durChapterIndex,
      if (durChapterPos != null) 'dur_chapter_pos': durChapterPos,
      if (durChapterTime != null) 'dur_chapter_time': durChapterTime,
      if (wordCount != null) 'word_count': wordCount,
      if (canUpdate != null) 'can_update': canUpdate,
      if (order != null) 'order': order,
      if (originOrder != null) 'origin_order': originOrder,
      if (variable != null) 'variable': variable,
      if (readConfig != null) 'read_config': readConfig,
      if (syncTime != null) 'sync_time': syncTime,
      if (persistedCoverUrl != null) 'persisted_cover_url': persistedCoverUrl,
      if (durVolumeIndex != null) 'dur_volume_index': durVolumeIndex,
      if (chapterInVolumeIndex != null)
        'chapter_in_volume_index': chapterInVolumeIndex,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BooksCompanion copyWith({
    Value<String>? bookUrl,
    Value<String>? tocUrl,
    Value<String>? origin,
    Value<String>? originName,
    Value<String>? name,
    Value<String>? author,
    Value<String?>? kind,
    Value<String?>? customTag,
    Value<String?>? coverUrl,
    Value<String?>? customCoverUrl,
    Value<String?>? intro,
    Value<String?>? customIntro,
    Value<String?>? charset,
    Value<int>? type,
    Value<int>? group,
    Value<String?>? latestChapterTitle,
    Value<int>? latestChapterTime,
    Value<int>? lastCheckTime,
    Value<int>? lastCheckCount,
    Value<int>? totalChapterNum,
    Value<String?>? durChapterTitle,
    Value<int>? durChapterIndex,
    Value<int>? durChapterPos,
    Value<int>? durChapterTime,
    Value<String?>? wordCount,
    Value<int>? canUpdate,
    Value<int>? order,
    Value<int>? originOrder,
    Value<String?>? variable,
    Value<String?>? readConfig,
    Value<int>? syncTime,
    Value<String?>? persistedCoverUrl,
    Value<int>? durVolumeIndex,
    Value<int>? chapterInVolumeIndex,
    Value<int>? rowid,
  }) {
    return BooksCompanion(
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
      chapterInVolumeIndex: chapterInVolumeIndex ?? this.chapterInVolumeIndex,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookUrl.present) {
      map['book_url'] = Variable<String>(bookUrl.value);
    }
    if (tocUrl.present) {
      map['toc_url'] = Variable<String>(tocUrl.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (originName.present) {
      map['origin_name'] = Variable<String>(originName.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (customTag.present) {
      map['custom_tag'] = Variable<String>(customTag.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (customCoverUrl.present) {
      map['custom_cover_url'] = Variable<String>(customCoverUrl.value);
    }
    if (intro.present) {
      map['intro'] = Variable<String>(intro.value);
    }
    if (customIntro.present) {
      map['custom_intro'] = Variable<String>(customIntro.value);
    }
    if (charset.present) {
      map['charset'] = Variable<String>(charset.value);
    }
    if (type.present) {
      map['type'] = Variable<int>(type.value);
    }
    if (group.present) {
      map['group'] = Variable<int>(group.value);
    }
    if (latestChapterTitle.present) {
      map['latest_chapter_title'] = Variable<String>(latestChapterTitle.value);
    }
    if (latestChapterTime.present) {
      map['latest_chapter_time'] = Variable<int>(latestChapterTime.value);
    }
    if (lastCheckTime.present) {
      map['last_check_time'] = Variable<int>(lastCheckTime.value);
    }
    if (lastCheckCount.present) {
      map['last_check_count'] = Variable<int>(lastCheckCount.value);
    }
    if (totalChapterNum.present) {
      map['total_chapter_num'] = Variable<int>(totalChapterNum.value);
    }
    if (durChapterTitle.present) {
      map['dur_chapter_title'] = Variable<String>(durChapterTitle.value);
    }
    if (durChapterIndex.present) {
      map['dur_chapter_index'] = Variable<int>(durChapterIndex.value);
    }
    if (durChapterPos.present) {
      map['dur_chapter_pos'] = Variable<int>(durChapterPos.value);
    }
    if (durChapterTime.present) {
      map['dur_chapter_time'] = Variable<int>(durChapterTime.value);
    }
    if (wordCount.present) {
      map['word_count'] = Variable<String>(wordCount.value);
    }
    if (canUpdate.present) {
      map['can_update'] = Variable<int>(canUpdate.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (originOrder.present) {
      map['origin_order'] = Variable<int>(originOrder.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (readConfig.present) {
      map['read_config'] = Variable<String>(readConfig.value);
    }
    if (syncTime.present) {
      map['sync_time'] = Variable<int>(syncTime.value);
    }
    if (persistedCoverUrl.present) {
      map['persisted_cover_url'] = Variable<String>(persistedCoverUrl.value);
    }
    if (durVolumeIndex.present) {
      map['dur_volume_index'] = Variable<int>(durVolumeIndex.value);
    }
    if (chapterInVolumeIndex.present) {
      map['chapter_in_volume_index'] = Variable<int>(
        chapterInVolumeIndex.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BooksCompanion(')
          ..write('bookUrl: $bookUrl, ')
          ..write('tocUrl: $tocUrl, ')
          ..write('origin: $origin, ')
          ..write('originName: $originName, ')
          ..write('name: $name, ')
          ..write('author: $author, ')
          ..write('kind: $kind, ')
          ..write('customTag: $customTag, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('customCoverUrl: $customCoverUrl, ')
          ..write('intro: $intro, ')
          ..write('customIntro: $customIntro, ')
          ..write('charset: $charset, ')
          ..write('type: $type, ')
          ..write('group: $group, ')
          ..write('latestChapterTitle: $latestChapterTitle, ')
          ..write('latestChapterTime: $latestChapterTime, ')
          ..write('lastCheckTime: $lastCheckTime, ')
          ..write('lastCheckCount: $lastCheckCount, ')
          ..write('totalChapterNum: $totalChapterNum, ')
          ..write('durChapterTitle: $durChapterTitle, ')
          ..write('durChapterIndex: $durChapterIndex, ')
          ..write('durChapterPos: $durChapterPos, ')
          ..write('durChapterTime: $durChapterTime, ')
          ..write('wordCount: $wordCount, ')
          ..write('canUpdate: $canUpdate, ')
          ..write('order: $order, ')
          ..write('originOrder: $originOrder, ')
          ..write('variable: $variable, ')
          ..write('readConfig: $readConfig, ')
          ..write('syncTime: $syncTime, ')
          ..write('persistedCoverUrl: $persistedCoverUrl, ')
          ..write('durVolumeIndex: $durVolumeIndex, ')
          ..write('chapterInVolumeIndex: $chapterInVolumeIndex, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BookGroupsTable extends BookGroups
    with TableInfo<$BookGroupsTable, BookGroup> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookGroupsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _groupIdMeta = const VerificationMeta(
    'groupId',
  );
  @override
  late final GeneratedColumn<int> groupId = GeneratedColumn<int>(
    'group_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _groupNameMeta = const VerificationMeta(
    'groupName',
  );
  @override
  late final GeneratedColumn<String> groupName = GeneratedColumn<String>(
    'group_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coverMeta = const VerificationMeta('cover');
  @override
  late final GeneratedColumn<String> cover = GeneratedColumn<String>(
    'cover',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
    'order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enableRefreshMeta = const VerificationMeta(
    'enableRefresh',
  );
  @override
  late final GeneratedColumn<int> enableRefresh = GeneratedColumn<int>(
    'enable_refresh',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _showMeta = const VerificationMeta('show');
  @override
  late final GeneratedColumn<int> show = GeneratedColumn<int>(
    'show',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _bookSortMeta = const VerificationMeta(
    'bookSort',
  );
  @override
  late final GeneratedColumn<int> bookSort = GeneratedColumn<int>(
    'book_sort',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(-1),
  );
  static const VerificationMeta _onlyUpdateReadMeta = const VerificationMeta(
    'onlyUpdateRead',
  );
  @override
  late final GeneratedColumn<int> onlyUpdateRead = GeneratedColumn<int>(
    'only_update_read',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    groupId,
    groupName,
    cover,
    order,
    enableRefresh,
    show,
    bookSort,
    onlyUpdateRead,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'book_groups';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookGroup> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('group_id')) {
      context.handle(
        _groupIdMeta,
        groupId.isAcceptableOrUnknown(data['group_id']!, _groupIdMeta),
      );
    }
    if (data.containsKey('group_name')) {
      context.handle(
        _groupNameMeta,
        groupName.isAcceptableOrUnknown(data['group_name']!, _groupNameMeta),
      );
    } else if (isInserting) {
      context.missing(_groupNameMeta);
    }
    if (data.containsKey('cover')) {
      context.handle(
        _coverMeta,
        cover.isAcceptableOrUnknown(data['cover']!, _coverMeta),
      );
    }
    if (data.containsKey('order')) {
      context.handle(
        _orderMeta,
        order.isAcceptableOrUnknown(data['order']!, _orderMeta),
      );
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('enable_refresh')) {
      context.handle(
        _enableRefreshMeta,
        enableRefresh.isAcceptableOrUnknown(
          data['enable_refresh']!,
          _enableRefreshMeta,
        ),
      );
    }
    if (data.containsKey('show')) {
      context.handle(
        _showMeta,
        show.isAcceptableOrUnknown(data['show']!, _showMeta),
      );
    }
    if (data.containsKey('book_sort')) {
      context.handle(
        _bookSortMeta,
        bookSort.isAcceptableOrUnknown(data['book_sort']!, _bookSortMeta),
      );
    }
    if (data.containsKey('only_update_read')) {
      context.handle(
        _onlyUpdateReadMeta,
        onlyUpdateRead.isAcceptableOrUnknown(
          data['only_update_read']!,
          _onlyUpdateReadMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {groupId};
  @override
  BookGroup map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookGroup(
      groupId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}group_id'],
      )!,
      groupName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group_name'],
      )!,
      cover: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover'],
      ),
      order: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order'],
      )!,
      enableRefresh: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enable_refresh'],
      )!,
      show: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}show'],
      )!,
      bookSort: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_sort'],
      )!,
      onlyUpdateRead: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}only_update_read'],
      )!,
    );
  }

  @override
  $BookGroupsTable createAlias(String alias) {
    return $BookGroupsTable(attachedDatabase, alias);
  }
}

class BookGroup extends DataClass implements Insertable<BookGroup> {
  final int groupId;
  final String groupName;
  final String? cover;
  final int order;
  final int enableRefresh;
  final int show;
  final int bookSort;

  /// 只更新已读（对应上游 onlyUpdateRead；上游仅存储，更新逻辑用全局开关）
  final int onlyUpdateRead;
  const BookGroup({
    required this.groupId,
    required this.groupName,
    this.cover,
    required this.order,
    required this.enableRefresh,
    required this.show,
    required this.bookSort,
    required this.onlyUpdateRead,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['group_id'] = Variable<int>(groupId);
    map['group_name'] = Variable<String>(groupName);
    if (!nullToAbsent || cover != null) {
      map['cover'] = Variable<String>(cover);
    }
    map['order'] = Variable<int>(order);
    map['enable_refresh'] = Variable<int>(enableRefresh);
    map['show'] = Variable<int>(show);
    map['book_sort'] = Variable<int>(bookSort);
    map['only_update_read'] = Variable<int>(onlyUpdateRead);
    return map;
  }

  BookGroupsCompanion toCompanion(bool nullToAbsent) {
    return BookGroupsCompanion(
      groupId: Value(groupId),
      groupName: Value(groupName),
      cover: cover == null && nullToAbsent
          ? const Value.absent()
          : Value(cover),
      order: Value(order),
      enableRefresh: Value(enableRefresh),
      show: Value(show),
      bookSort: Value(bookSort),
      onlyUpdateRead: Value(onlyUpdateRead),
    );
  }

  factory BookGroup.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookGroup(
      groupId: serializer.fromJson<int>(json['groupId']),
      groupName: serializer.fromJson<String>(json['groupName']),
      cover: serializer.fromJson<String?>(json['cover']),
      order: serializer.fromJson<int>(json['order']),
      enableRefresh: serializer.fromJson<int>(json['enableRefresh']),
      show: serializer.fromJson<int>(json['show']),
      bookSort: serializer.fromJson<int>(json['bookSort']),
      onlyUpdateRead: serializer.fromJson<int>(json['onlyUpdateRead']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'groupId': serializer.toJson<int>(groupId),
      'groupName': serializer.toJson<String>(groupName),
      'cover': serializer.toJson<String?>(cover),
      'order': serializer.toJson<int>(order),
      'enableRefresh': serializer.toJson<int>(enableRefresh),
      'show': serializer.toJson<int>(show),
      'bookSort': serializer.toJson<int>(bookSort),
      'onlyUpdateRead': serializer.toJson<int>(onlyUpdateRead),
    };
  }

  BookGroup copyWith({
    int? groupId,
    String? groupName,
    Value<String?> cover = const Value.absent(),
    int? order,
    int? enableRefresh,
    int? show,
    int? bookSort,
    int? onlyUpdateRead,
  }) => BookGroup(
    groupId: groupId ?? this.groupId,
    groupName: groupName ?? this.groupName,
    cover: cover.present ? cover.value : this.cover,
    order: order ?? this.order,
    enableRefresh: enableRefresh ?? this.enableRefresh,
    show: show ?? this.show,
    bookSort: bookSort ?? this.bookSort,
    onlyUpdateRead: onlyUpdateRead ?? this.onlyUpdateRead,
  );
  BookGroup copyWithCompanion(BookGroupsCompanion data) {
    return BookGroup(
      groupId: data.groupId.present ? data.groupId.value : this.groupId,
      groupName: data.groupName.present ? data.groupName.value : this.groupName,
      cover: data.cover.present ? data.cover.value : this.cover,
      order: data.order.present ? data.order.value : this.order,
      enableRefresh: data.enableRefresh.present
          ? data.enableRefresh.value
          : this.enableRefresh,
      show: data.show.present ? data.show.value : this.show,
      bookSort: data.bookSort.present ? data.bookSort.value : this.bookSort,
      onlyUpdateRead: data.onlyUpdateRead.present
          ? data.onlyUpdateRead.value
          : this.onlyUpdateRead,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookGroup(')
          ..write('groupId: $groupId, ')
          ..write('groupName: $groupName, ')
          ..write('cover: $cover, ')
          ..write('order: $order, ')
          ..write('enableRefresh: $enableRefresh, ')
          ..write('show: $show, ')
          ..write('bookSort: $bookSort, ')
          ..write('onlyUpdateRead: $onlyUpdateRead')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    groupId,
    groupName,
    cover,
    order,
    enableRefresh,
    show,
    bookSort,
    onlyUpdateRead,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookGroup &&
          other.groupId == this.groupId &&
          other.groupName == this.groupName &&
          other.cover == this.cover &&
          other.order == this.order &&
          other.enableRefresh == this.enableRefresh &&
          other.show == this.show &&
          other.bookSort == this.bookSort &&
          other.onlyUpdateRead == this.onlyUpdateRead);
}

class BookGroupsCompanion extends UpdateCompanion<BookGroup> {
  final Value<int> groupId;
  final Value<String> groupName;
  final Value<String?> cover;
  final Value<int> order;
  final Value<int> enableRefresh;
  final Value<int> show;
  final Value<int> bookSort;
  final Value<int> onlyUpdateRead;
  const BookGroupsCompanion({
    this.groupId = const Value.absent(),
    this.groupName = const Value.absent(),
    this.cover = const Value.absent(),
    this.order = const Value.absent(),
    this.enableRefresh = const Value.absent(),
    this.show = const Value.absent(),
    this.bookSort = const Value.absent(),
    this.onlyUpdateRead = const Value.absent(),
  });
  BookGroupsCompanion.insert({
    this.groupId = const Value.absent(),
    required String groupName,
    this.cover = const Value.absent(),
    required int order,
    this.enableRefresh = const Value.absent(),
    this.show = const Value.absent(),
    this.bookSort = const Value.absent(),
    this.onlyUpdateRead = const Value.absent(),
  }) : groupName = Value(groupName),
       order = Value(order);
  static Insertable<BookGroup> custom({
    Expression<int>? groupId,
    Expression<String>? groupName,
    Expression<String>? cover,
    Expression<int>? order,
    Expression<int>? enableRefresh,
    Expression<int>? show,
    Expression<int>? bookSort,
    Expression<int>? onlyUpdateRead,
  }) {
    return RawValuesInsertable({
      if (groupId != null) 'group_id': groupId,
      if (groupName != null) 'group_name': groupName,
      if (cover != null) 'cover': cover,
      if (order != null) 'order': order,
      if (enableRefresh != null) 'enable_refresh': enableRefresh,
      if (show != null) 'show': show,
      if (bookSort != null) 'book_sort': bookSort,
      if (onlyUpdateRead != null) 'only_update_read': onlyUpdateRead,
    });
  }

  BookGroupsCompanion copyWith({
    Value<int>? groupId,
    Value<String>? groupName,
    Value<String?>? cover,
    Value<int>? order,
    Value<int>? enableRefresh,
    Value<int>? show,
    Value<int>? bookSort,
    Value<int>? onlyUpdateRead,
  }) {
    return BookGroupsCompanion(
      groupId: groupId ?? this.groupId,
      groupName: groupName ?? this.groupName,
      cover: cover ?? this.cover,
      order: order ?? this.order,
      enableRefresh: enableRefresh ?? this.enableRefresh,
      show: show ?? this.show,
      bookSort: bookSort ?? this.bookSort,
      onlyUpdateRead: onlyUpdateRead ?? this.onlyUpdateRead,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (groupId.present) {
      map['group_id'] = Variable<int>(groupId.value);
    }
    if (groupName.present) {
      map['group_name'] = Variable<String>(groupName.value);
    }
    if (cover.present) {
      map['cover'] = Variable<String>(cover.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (enableRefresh.present) {
      map['enable_refresh'] = Variable<int>(enableRefresh.value);
    }
    if (show.present) {
      map['show'] = Variable<int>(show.value);
    }
    if (bookSort.present) {
      map['book_sort'] = Variable<int>(bookSort.value);
    }
    if (onlyUpdateRead.present) {
      map['only_update_read'] = Variable<int>(onlyUpdateRead.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookGroupsCompanion(')
          ..write('groupId: $groupId, ')
          ..write('groupName: $groupName, ')
          ..write('cover: $cover, ')
          ..write('order: $order, ')
          ..write('enableRefresh: $enableRefresh, ')
          ..write('show: $show, ')
          ..write('bookSort: $bookSort, ')
          ..write('onlyUpdateRead: $onlyUpdateRead')
          ..write(')'))
        .toString();
  }
}

class $BookSourcesTable extends BookSources
    with TableInfo<$BookSourcesTable, BookSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookSourceUrlMeta = const VerificationMeta(
    'bookSourceUrl',
  );
  @override
  late final GeneratedColumn<String> bookSourceUrl = GeneratedColumn<String>(
    'book_source_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookSourceNameMeta = const VerificationMeta(
    'bookSourceName',
  );
  @override
  late final GeneratedColumn<String> bookSourceName = GeneratedColumn<String>(
    'book_source_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookSourceGroupMeta = const VerificationMeta(
    'bookSourceGroup',
  );
  @override
  late final GeneratedColumn<String> bookSourceGroup = GeneratedColumn<String>(
    'book_source_group',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bookSourceTypeMeta = const VerificationMeta(
    'bookSourceType',
  );
  @override
  late final GeneratedColumn<int> bookSourceType = GeneratedColumn<int>(
    'book_source_type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookUrlPatternMeta = const VerificationMeta(
    'bookUrlPattern',
  );
  @override
  late final GeneratedColumn<String> bookUrlPattern = GeneratedColumn<String>(
    'book_url_pattern',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customOrderMeta = const VerificationMeta(
    'customOrder',
  );
  @override
  late final GeneratedColumn<int> customOrder = GeneratedColumn<int>(
    'custom_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<int> enabled = GeneratedColumn<int>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _enabledExploreMeta = const VerificationMeta(
    'enabledExplore',
  );
  @override
  late final GeneratedColumn<int> enabledExplore = GeneratedColumn<int>(
    'enabled_explore',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _jsLibMeta = const VerificationMeta('jsLib');
  @override
  late final GeneratedColumn<String> jsLib = GeneratedColumn<String>(
    'js_lib',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledCookieJarMeta = const VerificationMeta(
    'enabledCookieJar',
  );
  @override
  late final GeneratedColumn<int> enabledCookieJar = GeneratedColumn<int>(
    'enabled_cookie_jar',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _concurrentRateMeta = const VerificationMeta(
    'concurrentRate',
  );
  @override
  late final GeneratedColumn<String> concurrentRate = GeneratedColumn<String>(
    'concurrent_rate',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _headerMeta = const VerificationMeta('header');
  @override
  late final GeneratedColumn<String> header = GeneratedColumn<String>(
    'header',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginUrlMeta = const VerificationMeta(
    'loginUrl',
  );
  @override
  late final GeneratedColumn<String> loginUrl = GeneratedColumn<String>(
    'login_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginUiMeta = const VerificationMeta(
    'loginUi',
  );
  @override
  late final GeneratedColumn<String> loginUi = GeneratedColumn<String>(
    'login_ui',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginCheckJsMeta = const VerificationMeta(
    'loginCheckJs',
  );
  @override
  late final GeneratedColumn<String> loginCheckJs = GeneratedColumn<String>(
    'login_check_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverDecodeJsMeta = const VerificationMeta(
    'coverDecodeJs',
  );
  @override
  late final GeneratedColumn<String> coverDecodeJs = GeneratedColumn<String>(
    'cover_decode_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bookSourceCommentMeta = const VerificationMeta(
    'bookSourceComment',
  );
  @override
  late final GeneratedColumn<String> bookSourceComment =
      GeneratedColumn<String>(
        'book_source_comment',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _variableCommentMeta = const VerificationMeta(
    'variableComment',
  );
  @override
  late final GeneratedColumn<String> variableComment = GeneratedColumn<String>(
    'variable_comment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastUpdateTimeMeta = const VerificationMeta(
    'lastUpdateTime',
  );
  @override
  late final GeneratedColumn<int> lastUpdateTime = GeneratedColumn<int>(
    'last_update_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _respondTimeMeta = const VerificationMeta(
    'respondTime',
  );
  @override
  late final GeneratedColumn<int> respondTime = GeneratedColumn<int>(
    'respond_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weightMeta = const VerificationMeta('weight');
  @override
  late final GeneratedColumn<int> weight = GeneratedColumn<int>(
    'weight',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exploreUrlMeta = const VerificationMeta(
    'exploreUrl',
  );
  @override
  late final GeneratedColumn<String> exploreUrl = GeneratedColumn<String>(
    'explore_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _exploreScreenMeta = const VerificationMeta(
    'exploreScreen',
  );
  @override
  late final GeneratedColumn<String> exploreScreen = GeneratedColumn<String>(
    'explore_screen',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleExploreMeta = const VerificationMeta(
    'ruleExplore',
  );
  @override
  late final GeneratedColumn<String> ruleExplore = GeneratedColumn<String>(
    'rule_explore',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _searchUrlMeta = const VerificationMeta(
    'searchUrl',
  );
  @override
  late final GeneratedColumn<String> searchUrl = GeneratedColumn<String>(
    'search_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleSearchMeta = const VerificationMeta(
    'ruleSearch',
  );
  @override
  late final GeneratedColumn<String> ruleSearch = GeneratedColumn<String>(
    'rule_search',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleBookInfoMeta = const VerificationMeta(
    'ruleBookInfo',
  );
  @override
  late final GeneratedColumn<String> ruleBookInfo = GeneratedColumn<String>(
    'rule_book_info',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleTocMeta = const VerificationMeta(
    'ruleToc',
  );
  @override
  late final GeneratedColumn<String> ruleToc = GeneratedColumn<String>(
    'rule_toc',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleContentMeta = const VerificationMeta(
    'ruleContent',
  );
  @override
  late final GeneratedColumn<String> ruleContent = GeneratedColumn<String>(
    'rule_content',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleReviewMeta = const VerificationMeta(
    'ruleReview',
  );
  @override
  late final GeneratedColumn<String> ruleReview = GeneratedColumn<String>(
    'rule_review',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mainJsMeta = const VerificationMeta('mainJs');
  @override
  late final GeneratedColumn<String> mainJs = GeneratedColumn<String>(
    'main_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _eventListenerMeta = const VerificationMeta(
    'eventListener',
  );
  @override
  late final GeneratedColumn<int> eventListener = GeneratedColumn<int>(
    'event_listener',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _customButtonMeta = const VerificationMeta(
    'customButton',
  );
  @override
  late final GeneratedColumn<int> customButton = GeneratedColumn<int>(
    'custom_button',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    bookSourceUrl,
    bookSourceName,
    bookSourceGroup,
    bookSourceType,
    bookUrlPattern,
    customOrder,
    enabled,
    enabledExplore,
    jsLib,
    enabledCookieJar,
    concurrentRate,
    header,
    loginUrl,
    loginUi,
    loginCheckJs,
    coverDecodeJs,
    bookSourceComment,
    variableComment,
    lastUpdateTime,
    respondTime,
    weight,
    exploreUrl,
    exploreScreen,
    ruleExplore,
    searchUrl,
    ruleSearch,
    ruleBookInfo,
    ruleToc,
    ruleContent,
    ruleReview,
    mainJs,
    eventListener,
    customButton,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'book_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_source_url')) {
      context.handle(
        _bookSourceUrlMeta,
        bookSourceUrl.isAcceptableOrUnknown(
          data['book_source_url']!,
          _bookSourceUrlMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_bookSourceUrlMeta);
    }
    if (data.containsKey('book_source_name')) {
      context.handle(
        _bookSourceNameMeta,
        bookSourceName.isAcceptableOrUnknown(
          data['book_source_name']!,
          _bookSourceNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_bookSourceNameMeta);
    }
    if (data.containsKey('book_source_group')) {
      context.handle(
        _bookSourceGroupMeta,
        bookSourceGroup.isAcceptableOrUnknown(
          data['book_source_group']!,
          _bookSourceGroupMeta,
        ),
      );
    }
    if (data.containsKey('book_source_type')) {
      context.handle(
        _bookSourceTypeMeta,
        bookSourceType.isAcceptableOrUnknown(
          data['book_source_type']!,
          _bookSourceTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_bookSourceTypeMeta);
    }
    if (data.containsKey('book_url_pattern')) {
      context.handle(
        _bookUrlPatternMeta,
        bookUrlPattern.isAcceptableOrUnknown(
          data['book_url_pattern']!,
          _bookUrlPatternMeta,
        ),
      );
    }
    if (data.containsKey('custom_order')) {
      context.handle(
        _customOrderMeta,
        customOrder.isAcceptableOrUnknown(
          data['custom_order']!,
          _customOrderMeta,
        ),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('enabled_explore')) {
      context.handle(
        _enabledExploreMeta,
        enabledExplore.isAcceptableOrUnknown(
          data['enabled_explore']!,
          _enabledExploreMeta,
        ),
      );
    }
    if (data.containsKey('js_lib')) {
      context.handle(
        _jsLibMeta,
        jsLib.isAcceptableOrUnknown(data['js_lib']!, _jsLibMeta),
      );
    }
    if (data.containsKey('enabled_cookie_jar')) {
      context.handle(
        _enabledCookieJarMeta,
        enabledCookieJar.isAcceptableOrUnknown(
          data['enabled_cookie_jar']!,
          _enabledCookieJarMeta,
        ),
      );
    }
    if (data.containsKey('concurrent_rate')) {
      context.handle(
        _concurrentRateMeta,
        concurrentRate.isAcceptableOrUnknown(
          data['concurrent_rate']!,
          _concurrentRateMeta,
        ),
      );
    }
    if (data.containsKey('header')) {
      context.handle(
        _headerMeta,
        header.isAcceptableOrUnknown(data['header']!, _headerMeta),
      );
    }
    if (data.containsKey('login_url')) {
      context.handle(
        _loginUrlMeta,
        loginUrl.isAcceptableOrUnknown(data['login_url']!, _loginUrlMeta),
      );
    }
    if (data.containsKey('login_ui')) {
      context.handle(
        _loginUiMeta,
        loginUi.isAcceptableOrUnknown(data['login_ui']!, _loginUiMeta),
      );
    }
    if (data.containsKey('login_check_js')) {
      context.handle(
        _loginCheckJsMeta,
        loginCheckJs.isAcceptableOrUnknown(
          data['login_check_js']!,
          _loginCheckJsMeta,
        ),
      );
    }
    if (data.containsKey('cover_decode_js')) {
      context.handle(
        _coverDecodeJsMeta,
        coverDecodeJs.isAcceptableOrUnknown(
          data['cover_decode_js']!,
          _coverDecodeJsMeta,
        ),
      );
    }
    if (data.containsKey('book_source_comment')) {
      context.handle(
        _bookSourceCommentMeta,
        bookSourceComment.isAcceptableOrUnknown(
          data['book_source_comment']!,
          _bookSourceCommentMeta,
        ),
      );
    }
    if (data.containsKey('variable_comment')) {
      context.handle(
        _variableCommentMeta,
        variableComment.isAcceptableOrUnknown(
          data['variable_comment']!,
          _variableCommentMeta,
        ),
      );
    }
    if (data.containsKey('last_update_time')) {
      context.handle(
        _lastUpdateTimeMeta,
        lastUpdateTime.isAcceptableOrUnknown(
          data['last_update_time']!,
          _lastUpdateTimeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastUpdateTimeMeta);
    }
    if (data.containsKey('respond_time')) {
      context.handle(
        _respondTimeMeta,
        respondTime.isAcceptableOrUnknown(
          data['respond_time']!,
          _respondTimeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_respondTimeMeta);
    }
    if (data.containsKey('weight')) {
      context.handle(
        _weightMeta,
        weight.isAcceptableOrUnknown(data['weight']!, _weightMeta),
      );
    } else if (isInserting) {
      context.missing(_weightMeta);
    }
    if (data.containsKey('explore_url')) {
      context.handle(
        _exploreUrlMeta,
        exploreUrl.isAcceptableOrUnknown(data['explore_url']!, _exploreUrlMeta),
      );
    }
    if (data.containsKey('explore_screen')) {
      context.handle(
        _exploreScreenMeta,
        exploreScreen.isAcceptableOrUnknown(
          data['explore_screen']!,
          _exploreScreenMeta,
        ),
      );
    }
    if (data.containsKey('rule_explore')) {
      context.handle(
        _ruleExploreMeta,
        ruleExplore.isAcceptableOrUnknown(
          data['rule_explore']!,
          _ruleExploreMeta,
        ),
      );
    }
    if (data.containsKey('search_url')) {
      context.handle(
        _searchUrlMeta,
        searchUrl.isAcceptableOrUnknown(data['search_url']!, _searchUrlMeta),
      );
    }
    if (data.containsKey('rule_search')) {
      context.handle(
        _ruleSearchMeta,
        ruleSearch.isAcceptableOrUnknown(data['rule_search']!, _ruleSearchMeta),
      );
    }
    if (data.containsKey('rule_book_info')) {
      context.handle(
        _ruleBookInfoMeta,
        ruleBookInfo.isAcceptableOrUnknown(
          data['rule_book_info']!,
          _ruleBookInfoMeta,
        ),
      );
    }
    if (data.containsKey('rule_toc')) {
      context.handle(
        _ruleTocMeta,
        ruleToc.isAcceptableOrUnknown(data['rule_toc']!, _ruleTocMeta),
      );
    }
    if (data.containsKey('rule_content')) {
      context.handle(
        _ruleContentMeta,
        ruleContent.isAcceptableOrUnknown(
          data['rule_content']!,
          _ruleContentMeta,
        ),
      );
    }
    if (data.containsKey('rule_review')) {
      context.handle(
        _ruleReviewMeta,
        ruleReview.isAcceptableOrUnknown(data['rule_review']!, _ruleReviewMeta),
      );
    }
    if (data.containsKey('main_js')) {
      context.handle(
        _mainJsMeta,
        mainJs.isAcceptableOrUnknown(data['main_js']!, _mainJsMeta),
      );
    }
    if (data.containsKey('event_listener')) {
      context.handle(
        _eventListenerMeta,
        eventListener.isAcceptableOrUnknown(
          data['event_listener']!,
          _eventListenerMeta,
        ),
      );
    }
    if (data.containsKey('custom_button')) {
      context.handle(
        _customButtonMeta,
        customButton.isAcceptableOrUnknown(
          data['custom_button']!,
          _customButtonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookSourceUrl};
  @override
  BookSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookSource(
      bookSourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_source_url'],
      )!,
      bookSourceName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_source_name'],
      )!,
      bookSourceGroup: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_source_group'],
      ),
      bookSourceType: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_source_type'],
      )!,
      bookUrlPattern: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url_pattern'],
      ),
      customOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_order'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enabled'],
      )!,
      enabledExplore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enabled_explore'],
      )!,
      jsLib: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}js_lib'],
      ),
      enabledCookieJar: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enabled_cookie_jar'],
      ),
      concurrentRate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}concurrent_rate'],
      ),
      header: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}header'],
      ),
      loginUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_url'],
      ),
      loginUi: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_ui'],
      ),
      loginCheckJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_check_js'],
      ),
      coverDecodeJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_decode_js'],
      ),
      bookSourceComment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_source_comment'],
      ),
      variableComment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable_comment'],
      ),
      lastUpdateTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_update_time'],
      )!,
      respondTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}respond_time'],
      )!,
      weight: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weight'],
      )!,
      exploreUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}explore_url'],
      ),
      exploreScreen: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}explore_screen'],
      ),
      ruleExplore: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_explore'],
      ),
      searchUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}search_url'],
      ),
      ruleSearch: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_search'],
      ),
      ruleBookInfo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_book_info'],
      ),
      ruleToc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_toc'],
      ),
      ruleContent: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_content'],
      ),
      ruleReview: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_review'],
      ),
      mainJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}main_js'],
      ),
      eventListener: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}event_listener'],
      )!,
      customButton: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_button'],
      )!,
    );
  }

  @override
  $BookSourcesTable createAlias(String alias) {
    return $BookSourcesTable(attachedDatabase, alias);
  }
}

class BookSource extends DataClass implements Insertable<BookSource> {
  final String bookSourceUrl;
  final String bookSourceName;
  final String? bookSourceGroup;
  final int bookSourceType;
  final String? bookUrlPattern;
  final int customOrder;
  final int enabled;
  final int enabledExplore;
  final String? jsLib;
  final int? enabledCookieJar;
  final String? concurrentRate;
  final String? header;
  final String? loginUrl;
  final String? loginUi;
  final String? loginCheckJs;
  final String? coverDecodeJs;
  final String? bookSourceComment;
  final String? variableComment;
  final int lastUpdateTime;
  final int respondTime;
  final int weight;
  final String? exploreUrl;
  final String? exploreScreen;
  final String? ruleExplore;
  final String? searchUrl;
  final String? ruleSearch;
  final String? ruleBookInfo;
  final String? ruleToc;
  final String? ruleContent;
  final String? ruleReview;
  final String? mainJs;
  final int eventListener;
  final int customButton;
  const BookSource({
    required this.bookSourceUrl,
    required this.bookSourceName,
    this.bookSourceGroup,
    required this.bookSourceType,
    this.bookUrlPattern,
    required this.customOrder,
    required this.enabled,
    required this.enabledExplore,
    this.jsLib,
    this.enabledCookieJar,
    this.concurrentRate,
    this.header,
    this.loginUrl,
    this.loginUi,
    this.loginCheckJs,
    this.coverDecodeJs,
    this.bookSourceComment,
    this.variableComment,
    required this.lastUpdateTime,
    required this.respondTime,
    required this.weight,
    this.exploreUrl,
    this.exploreScreen,
    this.ruleExplore,
    this.searchUrl,
    this.ruleSearch,
    this.ruleBookInfo,
    this.ruleToc,
    this.ruleContent,
    this.ruleReview,
    this.mainJs,
    required this.eventListener,
    required this.customButton,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_source_url'] = Variable<String>(bookSourceUrl);
    map['book_source_name'] = Variable<String>(bookSourceName);
    if (!nullToAbsent || bookSourceGroup != null) {
      map['book_source_group'] = Variable<String>(bookSourceGroup);
    }
    map['book_source_type'] = Variable<int>(bookSourceType);
    if (!nullToAbsent || bookUrlPattern != null) {
      map['book_url_pattern'] = Variable<String>(bookUrlPattern);
    }
    map['custom_order'] = Variable<int>(customOrder);
    map['enabled'] = Variable<int>(enabled);
    map['enabled_explore'] = Variable<int>(enabledExplore);
    if (!nullToAbsent || jsLib != null) {
      map['js_lib'] = Variable<String>(jsLib);
    }
    if (!nullToAbsent || enabledCookieJar != null) {
      map['enabled_cookie_jar'] = Variable<int>(enabledCookieJar);
    }
    if (!nullToAbsent || concurrentRate != null) {
      map['concurrent_rate'] = Variable<String>(concurrentRate);
    }
    if (!nullToAbsent || header != null) {
      map['header'] = Variable<String>(header);
    }
    if (!nullToAbsent || loginUrl != null) {
      map['login_url'] = Variable<String>(loginUrl);
    }
    if (!nullToAbsent || loginUi != null) {
      map['login_ui'] = Variable<String>(loginUi);
    }
    if (!nullToAbsent || loginCheckJs != null) {
      map['login_check_js'] = Variable<String>(loginCheckJs);
    }
    if (!nullToAbsent || coverDecodeJs != null) {
      map['cover_decode_js'] = Variable<String>(coverDecodeJs);
    }
    if (!nullToAbsent || bookSourceComment != null) {
      map['book_source_comment'] = Variable<String>(bookSourceComment);
    }
    if (!nullToAbsent || variableComment != null) {
      map['variable_comment'] = Variable<String>(variableComment);
    }
    map['last_update_time'] = Variable<int>(lastUpdateTime);
    map['respond_time'] = Variable<int>(respondTime);
    map['weight'] = Variable<int>(weight);
    if (!nullToAbsent || exploreUrl != null) {
      map['explore_url'] = Variable<String>(exploreUrl);
    }
    if (!nullToAbsent || exploreScreen != null) {
      map['explore_screen'] = Variable<String>(exploreScreen);
    }
    if (!nullToAbsent || ruleExplore != null) {
      map['rule_explore'] = Variable<String>(ruleExplore);
    }
    if (!nullToAbsent || searchUrl != null) {
      map['search_url'] = Variable<String>(searchUrl);
    }
    if (!nullToAbsent || ruleSearch != null) {
      map['rule_search'] = Variable<String>(ruleSearch);
    }
    if (!nullToAbsent || ruleBookInfo != null) {
      map['rule_book_info'] = Variable<String>(ruleBookInfo);
    }
    if (!nullToAbsent || ruleToc != null) {
      map['rule_toc'] = Variable<String>(ruleToc);
    }
    if (!nullToAbsent || ruleContent != null) {
      map['rule_content'] = Variable<String>(ruleContent);
    }
    if (!nullToAbsent || ruleReview != null) {
      map['rule_review'] = Variable<String>(ruleReview);
    }
    if (!nullToAbsent || mainJs != null) {
      map['main_js'] = Variable<String>(mainJs);
    }
    map['event_listener'] = Variable<int>(eventListener);
    map['custom_button'] = Variable<int>(customButton);
    return map;
  }

  BookSourcesCompanion toCompanion(bool nullToAbsent) {
    return BookSourcesCompanion(
      bookSourceUrl: Value(bookSourceUrl),
      bookSourceName: Value(bookSourceName),
      bookSourceGroup: bookSourceGroup == null && nullToAbsent
          ? const Value.absent()
          : Value(bookSourceGroup),
      bookSourceType: Value(bookSourceType),
      bookUrlPattern: bookUrlPattern == null && nullToAbsent
          ? const Value.absent()
          : Value(bookUrlPattern),
      customOrder: Value(customOrder),
      enabled: Value(enabled),
      enabledExplore: Value(enabledExplore),
      jsLib: jsLib == null && nullToAbsent
          ? const Value.absent()
          : Value(jsLib),
      enabledCookieJar: enabledCookieJar == null && nullToAbsent
          ? const Value.absent()
          : Value(enabledCookieJar),
      concurrentRate: concurrentRate == null && nullToAbsent
          ? const Value.absent()
          : Value(concurrentRate),
      header: header == null && nullToAbsent
          ? const Value.absent()
          : Value(header),
      loginUrl: loginUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUrl),
      loginUi: loginUi == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUi),
      loginCheckJs: loginCheckJs == null && nullToAbsent
          ? const Value.absent()
          : Value(loginCheckJs),
      coverDecodeJs: coverDecodeJs == null && nullToAbsent
          ? const Value.absent()
          : Value(coverDecodeJs),
      bookSourceComment: bookSourceComment == null && nullToAbsent
          ? const Value.absent()
          : Value(bookSourceComment),
      variableComment: variableComment == null && nullToAbsent
          ? const Value.absent()
          : Value(variableComment),
      lastUpdateTime: Value(lastUpdateTime),
      respondTime: Value(respondTime),
      weight: Value(weight),
      exploreUrl: exploreUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(exploreUrl),
      exploreScreen: exploreScreen == null && nullToAbsent
          ? const Value.absent()
          : Value(exploreScreen),
      ruleExplore: ruleExplore == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleExplore),
      searchUrl: searchUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(searchUrl),
      ruleSearch: ruleSearch == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleSearch),
      ruleBookInfo: ruleBookInfo == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleBookInfo),
      ruleToc: ruleToc == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleToc),
      ruleContent: ruleContent == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleContent),
      ruleReview: ruleReview == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleReview),
      mainJs: mainJs == null && nullToAbsent
          ? const Value.absent()
          : Value(mainJs),
      eventListener: Value(eventListener),
      customButton: Value(customButton),
    );
  }

  factory BookSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookSource(
      bookSourceUrl: serializer.fromJson<String>(json['bookSourceUrl']),
      bookSourceName: serializer.fromJson<String>(json['bookSourceName']),
      bookSourceGroup: serializer.fromJson<String?>(json['bookSourceGroup']),
      bookSourceType: serializer.fromJson<int>(json['bookSourceType']),
      bookUrlPattern: serializer.fromJson<String?>(json['bookUrlPattern']),
      customOrder: serializer.fromJson<int>(json['customOrder']),
      enabled: serializer.fromJson<int>(json['enabled']),
      enabledExplore: serializer.fromJson<int>(json['enabledExplore']),
      jsLib: serializer.fromJson<String?>(json['jsLib']),
      enabledCookieJar: serializer.fromJson<int?>(json['enabledCookieJar']),
      concurrentRate: serializer.fromJson<String?>(json['concurrentRate']),
      header: serializer.fromJson<String?>(json['header']),
      loginUrl: serializer.fromJson<String?>(json['loginUrl']),
      loginUi: serializer.fromJson<String?>(json['loginUi']),
      loginCheckJs: serializer.fromJson<String?>(json['loginCheckJs']),
      coverDecodeJs: serializer.fromJson<String?>(json['coverDecodeJs']),
      bookSourceComment: serializer.fromJson<String?>(
        json['bookSourceComment'],
      ),
      variableComment: serializer.fromJson<String?>(json['variableComment']),
      lastUpdateTime: serializer.fromJson<int>(json['lastUpdateTime']),
      respondTime: serializer.fromJson<int>(json['respondTime']),
      weight: serializer.fromJson<int>(json['weight']),
      exploreUrl: serializer.fromJson<String?>(json['exploreUrl']),
      exploreScreen: serializer.fromJson<String?>(json['exploreScreen']),
      ruleExplore: serializer.fromJson<String?>(json['ruleExplore']),
      searchUrl: serializer.fromJson<String?>(json['searchUrl']),
      ruleSearch: serializer.fromJson<String?>(json['ruleSearch']),
      ruleBookInfo: serializer.fromJson<String?>(json['ruleBookInfo']),
      ruleToc: serializer.fromJson<String?>(json['ruleToc']),
      ruleContent: serializer.fromJson<String?>(json['ruleContent']),
      ruleReview: serializer.fromJson<String?>(json['ruleReview']),
      mainJs: serializer.fromJson<String?>(json['mainJs']),
      eventListener: serializer.fromJson<int>(json['eventListener']),
      customButton: serializer.fromJson<int>(json['customButton']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookSourceUrl': serializer.toJson<String>(bookSourceUrl),
      'bookSourceName': serializer.toJson<String>(bookSourceName),
      'bookSourceGroup': serializer.toJson<String?>(bookSourceGroup),
      'bookSourceType': serializer.toJson<int>(bookSourceType),
      'bookUrlPattern': serializer.toJson<String?>(bookUrlPattern),
      'customOrder': serializer.toJson<int>(customOrder),
      'enabled': serializer.toJson<int>(enabled),
      'enabledExplore': serializer.toJson<int>(enabledExplore),
      'jsLib': serializer.toJson<String?>(jsLib),
      'enabledCookieJar': serializer.toJson<int?>(enabledCookieJar),
      'concurrentRate': serializer.toJson<String?>(concurrentRate),
      'header': serializer.toJson<String?>(header),
      'loginUrl': serializer.toJson<String?>(loginUrl),
      'loginUi': serializer.toJson<String?>(loginUi),
      'loginCheckJs': serializer.toJson<String?>(loginCheckJs),
      'coverDecodeJs': serializer.toJson<String?>(coverDecodeJs),
      'bookSourceComment': serializer.toJson<String?>(bookSourceComment),
      'variableComment': serializer.toJson<String?>(variableComment),
      'lastUpdateTime': serializer.toJson<int>(lastUpdateTime),
      'respondTime': serializer.toJson<int>(respondTime),
      'weight': serializer.toJson<int>(weight),
      'exploreUrl': serializer.toJson<String?>(exploreUrl),
      'exploreScreen': serializer.toJson<String?>(exploreScreen),
      'ruleExplore': serializer.toJson<String?>(ruleExplore),
      'searchUrl': serializer.toJson<String?>(searchUrl),
      'ruleSearch': serializer.toJson<String?>(ruleSearch),
      'ruleBookInfo': serializer.toJson<String?>(ruleBookInfo),
      'ruleToc': serializer.toJson<String?>(ruleToc),
      'ruleContent': serializer.toJson<String?>(ruleContent),
      'ruleReview': serializer.toJson<String?>(ruleReview),
      'mainJs': serializer.toJson<String?>(mainJs),
      'eventListener': serializer.toJson<int>(eventListener),
      'customButton': serializer.toJson<int>(customButton),
    };
  }

  BookSource copyWith({
    String? bookSourceUrl,
    String? bookSourceName,
    Value<String?> bookSourceGroup = const Value.absent(),
    int? bookSourceType,
    Value<String?> bookUrlPattern = const Value.absent(),
    int? customOrder,
    int? enabled,
    int? enabledExplore,
    Value<String?> jsLib = const Value.absent(),
    Value<int?> enabledCookieJar = const Value.absent(),
    Value<String?> concurrentRate = const Value.absent(),
    Value<String?> header = const Value.absent(),
    Value<String?> loginUrl = const Value.absent(),
    Value<String?> loginUi = const Value.absent(),
    Value<String?> loginCheckJs = const Value.absent(),
    Value<String?> coverDecodeJs = const Value.absent(),
    Value<String?> bookSourceComment = const Value.absent(),
    Value<String?> variableComment = const Value.absent(),
    int? lastUpdateTime,
    int? respondTime,
    int? weight,
    Value<String?> exploreUrl = const Value.absent(),
    Value<String?> exploreScreen = const Value.absent(),
    Value<String?> ruleExplore = const Value.absent(),
    Value<String?> searchUrl = const Value.absent(),
    Value<String?> ruleSearch = const Value.absent(),
    Value<String?> ruleBookInfo = const Value.absent(),
    Value<String?> ruleToc = const Value.absent(),
    Value<String?> ruleContent = const Value.absent(),
    Value<String?> ruleReview = const Value.absent(),
    Value<String?> mainJs = const Value.absent(),
    int? eventListener,
    int? customButton,
  }) => BookSource(
    bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
    bookSourceName: bookSourceName ?? this.bookSourceName,
    bookSourceGroup: bookSourceGroup.present
        ? bookSourceGroup.value
        : this.bookSourceGroup,
    bookSourceType: bookSourceType ?? this.bookSourceType,
    bookUrlPattern: bookUrlPattern.present
        ? bookUrlPattern.value
        : this.bookUrlPattern,
    customOrder: customOrder ?? this.customOrder,
    enabled: enabled ?? this.enabled,
    enabledExplore: enabledExplore ?? this.enabledExplore,
    jsLib: jsLib.present ? jsLib.value : this.jsLib,
    enabledCookieJar: enabledCookieJar.present
        ? enabledCookieJar.value
        : this.enabledCookieJar,
    concurrentRate: concurrentRate.present
        ? concurrentRate.value
        : this.concurrentRate,
    header: header.present ? header.value : this.header,
    loginUrl: loginUrl.present ? loginUrl.value : this.loginUrl,
    loginUi: loginUi.present ? loginUi.value : this.loginUi,
    loginCheckJs: loginCheckJs.present ? loginCheckJs.value : this.loginCheckJs,
    coverDecodeJs: coverDecodeJs.present
        ? coverDecodeJs.value
        : this.coverDecodeJs,
    bookSourceComment: bookSourceComment.present
        ? bookSourceComment.value
        : this.bookSourceComment,
    variableComment: variableComment.present
        ? variableComment.value
        : this.variableComment,
    lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
    respondTime: respondTime ?? this.respondTime,
    weight: weight ?? this.weight,
    exploreUrl: exploreUrl.present ? exploreUrl.value : this.exploreUrl,
    exploreScreen: exploreScreen.present
        ? exploreScreen.value
        : this.exploreScreen,
    ruleExplore: ruleExplore.present ? ruleExplore.value : this.ruleExplore,
    searchUrl: searchUrl.present ? searchUrl.value : this.searchUrl,
    ruleSearch: ruleSearch.present ? ruleSearch.value : this.ruleSearch,
    ruleBookInfo: ruleBookInfo.present ? ruleBookInfo.value : this.ruleBookInfo,
    ruleToc: ruleToc.present ? ruleToc.value : this.ruleToc,
    ruleContent: ruleContent.present ? ruleContent.value : this.ruleContent,
    ruleReview: ruleReview.present ? ruleReview.value : this.ruleReview,
    mainJs: mainJs.present ? mainJs.value : this.mainJs,
    eventListener: eventListener ?? this.eventListener,
    customButton: customButton ?? this.customButton,
  );
  BookSource copyWithCompanion(BookSourcesCompanion data) {
    return BookSource(
      bookSourceUrl: data.bookSourceUrl.present
          ? data.bookSourceUrl.value
          : this.bookSourceUrl,
      bookSourceName: data.bookSourceName.present
          ? data.bookSourceName.value
          : this.bookSourceName,
      bookSourceGroup: data.bookSourceGroup.present
          ? data.bookSourceGroup.value
          : this.bookSourceGroup,
      bookSourceType: data.bookSourceType.present
          ? data.bookSourceType.value
          : this.bookSourceType,
      bookUrlPattern: data.bookUrlPattern.present
          ? data.bookUrlPattern.value
          : this.bookUrlPattern,
      customOrder: data.customOrder.present
          ? data.customOrder.value
          : this.customOrder,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      enabledExplore: data.enabledExplore.present
          ? data.enabledExplore.value
          : this.enabledExplore,
      jsLib: data.jsLib.present ? data.jsLib.value : this.jsLib,
      enabledCookieJar: data.enabledCookieJar.present
          ? data.enabledCookieJar.value
          : this.enabledCookieJar,
      concurrentRate: data.concurrentRate.present
          ? data.concurrentRate.value
          : this.concurrentRate,
      header: data.header.present ? data.header.value : this.header,
      loginUrl: data.loginUrl.present ? data.loginUrl.value : this.loginUrl,
      loginUi: data.loginUi.present ? data.loginUi.value : this.loginUi,
      loginCheckJs: data.loginCheckJs.present
          ? data.loginCheckJs.value
          : this.loginCheckJs,
      coverDecodeJs: data.coverDecodeJs.present
          ? data.coverDecodeJs.value
          : this.coverDecodeJs,
      bookSourceComment: data.bookSourceComment.present
          ? data.bookSourceComment.value
          : this.bookSourceComment,
      variableComment: data.variableComment.present
          ? data.variableComment.value
          : this.variableComment,
      lastUpdateTime: data.lastUpdateTime.present
          ? data.lastUpdateTime.value
          : this.lastUpdateTime,
      respondTime: data.respondTime.present
          ? data.respondTime.value
          : this.respondTime,
      weight: data.weight.present ? data.weight.value : this.weight,
      exploreUrl: data.exploreUrl.present
          ? data.exploreUrl.value
          : this.exploreUrl,
      exploreScreen: data.exploreScreen.present
          ? data.exploreScreen.value
          : this.exploreScreen,
      ruleExplore: data.ruleExplore.present
          ? data.ruleExplore.value
          : this.ruleExplore,
      searchUrl: data.searchUrl.present ? data.searchUrl.value : this.searchUrl,
      ruleSearch: data.ruleSearch.present
          ? data.ruleSearch.value
          : this.ruleSearch,
      ruleBookInfo: data.ruleBookInfo.present
          ? data.ruleBookInfo.value
          : this.ruleBookInfo,
      ruleToc: data.ruleToc.present ? data.ruleToc.value : this.ruleToc,
      ruleContent: data.ruleContent.present
          ? data.ruleContent.value
          : this.ruleContent,
      ruleReview: data.ruleReview.present
          ? data.ruleReview.value
          : this.ruleReview,
      mainJs: data.mainJs.present ? data.mainJs.value : this.mainJs,
      eventListener: data.eventListener.present
          ? data.eventListener.value
          : this.eventListener,
      customButton: data.customButton.present
          ? data.customButton.value
          : this.customButton,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookSource(')
          ..write('bookSourceUrl: $bookSourceUrl, ')
          ..write('bookSourceName: $bookSourceName, ')
          ..write('bookSourceGroup: $bookSourceGroup, ')
          ..write('bookSourceType: $bookSourceType, ')
          ..write('bookUrlPattern: $bookUrlPattern, ')
          ..write('customOrder: $customOrder, ')
          ..write('enabled: $enabled, ')
          ..write('enabledExplore: $enabledExplore, ')
          ..write('jsLib: $jsLib, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('header: $header, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('loginUi: $loginUi, ')
          ..write('loginCheckJs: $loginCheckJs, ')
          ..write('coverDecodeJs: $coverDecodeJs, ')
          ..write('bookSourceComment: $bookSourceComment, ')
          ..write('variableComment: $variableComment, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('respondTime: $respondTime, ')
          ..write('weight: $weight, ')
          ..write('exploreUrl: $exploreUrl, ')
          ..write('exploreScreen: $exploreScreen, ')
          ..write('ruleExplore: $ruleExplore, ')
          ..write('searchUrl: $searchUrl, ')
          ..write('ruleSearch: $ruleSearch, ')
          ..write('ruleBookInfo: $ruleBookInfo, ')
          ..write('ruleToc: $ruleToc, ')
          ..write('ruleContent: $ruleContent, ')
          ..write('ruleReview: $ruleReview, ')
          ..write('mainJs: $mainJs, ')
          ..write('eventListener: $eventListener, ')
          ..write('customButton: $customButton')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    bookSourceUrl,
    bookSourceName,
    bookSourceGroup,
    bookSourceType,
    bookUrlPattern,
    customOrder,
    enabled,
    enabledExplore,
    jsLib,
    enabledCookieJar,
    concurrentRate,
    header,
    loginUrl,
    loginUi,
    loginCheckJs,
    coverDecodeJs,
    bookSourceComment,
    variableComment,
    lastUpdateTime,
    respondTime,
    weight,
    exploreUrl,
    exploreScreen,
    ruleExplore,
    searchUrl,
    ruleSearch,
    ruleBookInfo,
    ruleToc,
    ruleContent,
    ruleReview,
    mainJs,
    eventListener,
    customButton,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookSource &&
          other.bookSourceUrl == this.bookSourceUrl &&
          other.bookSourceName == this.bookSourceName &&
          other.bookSourceGroup == this.bookSourceGroup &&
          other.bookSourceType == this.bookSourceType &&
          other.bookUrlPattern == this.bookUrlPattern &&
          other.customOrder == this.customOrder &&
          other.enabled == this.enabled &&
          other.enabledExplore == this.enabledExplore &&
          other.jsLib == this.jsLib &&
          other.enabledCookieJar == this.enabledCookieJar &&
          other.concurrentRate == this.concurrentRate &&
          other.header == this.header &&
          other.loginUrl == this.loginUrl &&
          other.loginUi == this.loginUi &&
          other.loginCheckJs == this.loginCheckJs &&
          other.coverDecodeJs == this.coverDecodeJs &&
          other.bookSourceComment == this.bookSourceComment &&
          other.variableComment == this.variableComment &&
          other.lastUpdateTime == this.lastUpdateTime &&
          other.respondTime == this.respondTime &&
          other.weight == this.weight &&
          other.exploreUrl == this.exploreUrl &&
          other.exploreScreen == this.exploreScreen &&
          other.ruleExplore == this.ruleExplore &&
          other.searchUrl == this.searchUrl &&
          other.ruleSearch == this.ruleSearch &&
          other.ruleBookInfo == this.ruleBookInfo &&
          other.ruleToc == this.ruleToc &&
          other.ruleContent == this.ruleContent &&
          other.ruleReview == this.ruleReview &&
          other.mainJs == this.mainJs &&
          other.eventListener == this.eventListener &&
          other.customButton == this.customButton);
}

class BookSourcesCompanion extends UpdateCompanion<BookSource> {
  final Value<String> bookSourceUrl;
  final Value<String> bookSourceName;
  final Value<String?> bookSourceGroup;
  final Value<int> bookSourceType;
  final Value<String?> bookUrlPattern;
  final Value<int> customOrder;
  final Value<int> enabled;
  final Value<int> enabledExplore;
  final Value<String?> jsLib;
  final Value<int?> enabledCookieJar;
  final Value<String?> concurrentRate;
  final Value<String?> header;
  final Value<String?> loginUrl;
  final Value<String?> loginUi;
  final Value<String?> loginCheckJs;
  final Value<String?> coverDecodeJs;
  final Value<String?> bookSourceComment;
  final Value<String?> variableComment;
  final Value<int> lastUpdateTime;
  final Value<int> respondTime;
  final Value<int> weight;
  final Value<String?> exploreUrl;
  final Value<String?> exploreScreen;
  final Value<String?> ruleExplore;
  final Value<String?> searchUrl;
  final Value<String?> ruleSearch;
  final Value<String?> ruleBookInfo;
  final Value<String?> ruleToc;
  final Value<String?> ruleContent;
  final Value<String?> ruleReview;
  final Value<String?> mainJs;
  final Value<int> eventListener;
  final Value<int> customButton;
  final Value<int> rowid;
  const BookSourcesCompanion({
    this.bookSourceUrl = const Value.absent(),
    this.bookSourceName = const Value.absent(),
    this.bookSourceGroup = const Value.absent(),
    this.bookSourceType = const Value.absent(),
    this.bookUrlPattern = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.enabled = const Value.absent(),
    this.enabledExplore = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.header = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.loginUi = const Value.absent(),
    this.loginCheckJs = const Value.absent(),
    this.coverDecodeJs = const Value.absent(),
    this.bookSourceComment = const Value.absent(),
    this.variableComment = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.respondTime = const Value.absent(),
    this.weight = const Value.absent(),
    this.exploreUrl = const Value.absent(),
    this.exploreScreen = const Value.absent(),
    this.ruleExplore = const Value.absent(),
    this.searchUrl = const Value.absent(),
    this.ruleSearch = const Value.absent(),
    this.ruleBookInfo = const Value.absent(),
    this.ruleToc = const Value.absent(),
    this.ruleContent = const Value.absent(),
    this.ruleReview = const Value.absent(),
    this.mainJs = const Value.absent(),
    this.eventListener = const Value.absent(),
    this.customButton = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookSourcesCompanion.insert({
    required String bookSourceUrl,
    required String bookSourceName,
    this.bookSourceGroup = const Value.absent(),
    required int bookSourceType,
    this.bookUrlPattern = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.enabled = const Value.absent(),
    this.enabledExplore = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.header = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.loginUi = const Value.absent(),
    this.loginCheckJs = const Value.absent(),
    this.coverDecodeJs = const Value.absent(),
    this.bookSourceComment = const Value.absent(),
    this.variableComment = const Value.absent(),
    required int lastUpdateTime,
    required int respondTime,
    required int weight,
    this.exploreUrl = const Value.absent(),
    this.exploreScreen = const Value.absent(),
    this.ruleExplore = const Value.absent(),
    this.searchUrl = const Value.absent(),
    this.ruleSearch = const Value.absent(),
    this.ruleBookInfo = const Value.absent(),
    this.ruleToc = const Value.absent(),
    this.ruleContent = const Value.absent(),
    this.ruleReview = const Value.absent(),
    this.mainJs = const Value.absent(),
    this.eventListener = const Value.absent(),
    this.customButton = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : bookSourceUrl = Value(bookSourceUrl),
       bookSourceName = Value(bookSourceName),
       bookSourceType = Value(bookSourceType),
       lastUpdateTime = Value(lastUpdateTime),
       respondTime = Value(respondTime),
       weight = Value(weight);
  static Insertable<BookSource> custom({
    Expression<String>? bookSourceUrl,
    Expression<String>? bookSourceName,
    Expression<String>? bookSourceGroup,
    Expression<int>? bookSourceType,
    Expression<String>? bookUrlPattern,
    Expression<int>? customOrder,
    Expression<int>? enabled,
    Expression<int>? enabledExplore,
    Expression<String>? jsLib,
    Expression<int>? enabledCookieJar,
    Expression<String>? concurrentRate,
    Expression<String>? header,
    Expression<String>? loginUrl,
    Expression<String>? loginUi,
    Expression<String>? loginCheckJs,
    Expression<String>? coverDecodeJs,
    Expression<String>? bookSourceComment,
    Expression<String>? variableComment,
    Expression<int>? lastUpdateTime,
    Expression<int>? respondTime,
    Expression<int>? weight,
    Expression<String>? exploreUrl,
    Expression<String>? exploreScreen,
    Expression<String>? ruleExplore,
    Expression<String>? searchUrl,
    Expression<String>? ruleSearch,
    Expression<String>? ruleBookInfo,
    Expression<String>? ruleToc,
    Expression<String>? ruleContent,
    Expression<String>? ruleReview,
    Expression<String>? mainJs,
    Expression<int>? eventListener,
    Expression<int>? customButton,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookSourceUrl != null) 'book_source_url': bookSourceUrl,
      if (bookSourceName != null) 'book_source_name': bookSourceName,
      if (bookSourceGroup != null) 'book_source_group': bookSourceGroup,
      if (bookSourceType != null) 'book_source_type': bookSourceType,
      if (bookUrlPattern != null) 'book_url_pattern': bookUrlPattern,
      if (customOrder != null) 'custom_order': customOrder,
      if (enabled != null) 'enabled': enabled,
      if (enabledExplore != null) 'enabled_explore': enabledExplore,
      if (jsLib != null) 'js_lib': jsLib,
      if (enabledCookieJar != null) 'enabled_cookie_jar': enabledCookieJar,
      if (concurrentRate != null) 'concurrent_rate': concurrentRate,
      if (header != null) 'header': header,
      if (loginUrl != null) 'login_url': loginUrl,
      if (loginUi != null) 'login_ui': loginUi,
      if (loginCheckJs != null) 'login_check_js': loginCheckJs,
      if (coverDecodeJs != null) 'cover_decode_js': coverDecodeJs,
      if (bookSourceComment != null) 'book_source_comment': bookSourceComment,
      if (variableComment != null) 'variable_comment': variableComment,
      if (lastUpdateTime != null) 'last_update_time': lastUpdateTime,
      if (respondTime != null) 'respond_time': respondTime,
      if (weight != null) 'weight': weight,
      if (exploreUrl != null) 'explore_url': exploreUrl,
      if (exploreScreen != null) 'explore_screen': exploreScreen,
      if (ruleExplore != null) 'rule_explore': ruleExplore,
      if (searchUrl != null) 'search_url': searchUrl,
      if (ruleSearch != null) 'rule_search': ruleSearch,
      if (ruleBookInfo != null) 'rule_book_info': ruleBookInfo,
      if (ruleToc != null) 'rule_toc': ruleToc,
      if (ruleContent != null) 'rule_content': ruleContent,
      if (ruleReview != null) 'rule_review': ruleReview,
      if (mainJs != null) 'main_js': mainJs,
      if (eventListener != null) 'event_listener': eventListener,
      if (customButton != null) 'custom_button': customButton,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookSourcesCompanion copyWith({
    Value<String>? bookSourceUrl,
    Value<String>? bookSourceName,
    Value<String?>? bookSourceGroup,
    Value<int>? bookSourceType,
    Value<String?>? bookUrlPattern,
    Value<int>? customOrder,
    Value<int>? enabled,
    Value<int>? enabledExplore,
    Value<String?>? jsLib,
    Value<int?>? enabledCookieJar,
    Value<String?>? concurrentRate,
    Value<String?>? header,
    Value<String?>? loginUrl,
    Value<String?>? loginUi,
    Value<String?>? loginCheckJs,
    Value<String?>? coverDecodeJs,
    Value<String?>? bookSourceComment,
    Value<String?>? variableComment,
    Value<int>? lastUpdateTime,
    Value<int>? respondTime,
    Value<int>? weight,
    Value<String?>? exploreUrl,
    Value<String?>? exploreScreen,
    Value<String?>? ruleExplore,
    Value<String?>? searchUrl,
    Value<String?>? ruleSearch,
    Value<String?>? ruleBookInfo,
    Value<String?>? ruleToc,
    Value<String?>? ruleContent,
    Value<String?>? ruleReview,
    Value<String?>? mainJs,
    Value<int>? eventListener,
    Value<int>? customButton,
    Value<int>? rowid,
  }) {
    return BookSourcesCompanion(
      bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
      bookSourceName: bookSourceName ?? this.bookSourceName,
      bookSourceGroup: bookSourceGroup ?? this.bookSourceGroup,
      bookSourceType: bookSourceType ?? this.bookSourceType,
      bookUrlPattern: bookUrlPattern ?? this.bookUrlPattern,
      customOrder: customOrder ?? this.customOrder,
      enabled: enabled ?? this.enabled,
      enabledExplore: enabledExplore ?? this.enabledExplore,
      jsLib: jsLib ?? this.jsLib,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      header: header ?? this.header,
      loginUrl: loginUrl ?? this.loginUrl,
      loginUi: loginUi ?? this.loginUi,
      loginCheckJs: loginCheckJs ?? this.loginCheckJs,
      coverDecodeJs: coverDecodeJs ?? this.coverDecodeJs,
      bookSourceComment: bookSourceComment ?? this.bookSourceComment,
      variableComment: variableComment ?? this.variableComment,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      respondTime: respondTime ?? this.respondTime,
      weight: weight ?? this.weight,
      exploreUrl: exploreUrl ?? this.exploreUrl,
      exploreScreen: exploreScreen ?? this.exploreScreen,
      ruleExplore: ruleExplore ?? this.ruleExplore,
      searchUrl: searchUrl ?? this.searchUrl,
      ruleSearch: ruleSearch ?? this.ruleSearch,
      ruleBookInfo: ruleBookInfo ?? this.ruleBookInfo,
      ruleToc: ruleToc ?? this.ruleToc,
      ruleContent: ruleContent ?? this.ruleContent,
      ruleReview: ruleReview ?? this.ruleReview,
      mainJs: mainJs ?? this.mainJs,
      eventListener: eventListener ?? this.eventListener,
      customButton: customButton ?? this.customButton,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookSourceUrl.present) {
      map['book_source_url'] = Variable<String>(bookSourceUrl.value);
    }
    if (bookSourceName.present) {
      map['book_source_name'] = Variable<String>(bookSourceName.value);
    }
    if (bookSourceGroup.present) {
      map['book_source_group'] = Variable<String>(bookSourceGroup.value);
    }
    if (bookSourceType.present) {
      map['book_source_type'] = Variable<int>(bookSourceType.value);
    }
    if (bookUrlPattern.present) {
      map['book_url_pattern'] = Variable<String>(bookUrlPattern.value);
    }
    if (customOrder.present) {
      map['custom_order'] = Variable<int>(customOrder.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<int>(enabled.value);
    }
    if (enabledExplore.present) {
      map['enabled_explore'] = Variable<int>(enabledExplore.value);
    }
    if (jsLib.present) {
      map['js_lib'] = Variable<String>(jsLib.value);
    }
    if (enabledCookieJar.present) {
      map['enabled_cookie_jar'] = Variable<int>(enabledCookieJar.value);
    }
    if (concurrentRate.present) {
      map['concurrent_rate'] = Variable<String>(concurrentRate.value);
    }
    if (header.present) {
      map['header'] = Variable<String>(header.value);
    }
    if (loginUrl.present) {
      map['login_url'] = Variable<String>(loginUrl.value);
    }
    if (loginUi.present) {
      map['login_ui'] = Variable<String>(loginUi.value);
    }
    if (loginCheckJs.present) {
      map['login_check_js'] = Variable<String>(loginCheckJs.value);
    }
    if (coverDecodeJs.present) {
      map['cover_decode_js'] = Variable<String>(coverDecodeJs.value);
    }
    if (bookSourceComment.present) {
      map['book_source_comment'] = Variable<String>(bookSourceComment.value);
    }
    if (variableComment.present) {
      map['variable_comment'] = Variable<String>(variableComment.value);
    }
    if (lastUpdateTime.present) {
      map['last_update_time'] = Variable<int>(lastUpdateTime.value);
    }
    if (respondTime.present) {
      map['respond_time'] = Variable<int>(respondTime.value);
    }
    if (weight.present) {
      map['weight'] = Variable<int>(weight.value);
    }
    if (exploreUrl.present) {
      map['explore_url'] = Variable<String>(exploreUrl.value);
    }
    if (exploreScreen.present) {
      map['explore_screen'] = Variable<String>(exploreScreen.value);
    }
    if (ruleExplore.present) {
      map['rule_explore'] = Variable<String>(ruleExplore.value);
    }
    if (searchUrl.present) {
      map['search_url'] = Variable<String>(searchUrl.value);
    }
    if (ruleSearch.present) {
      map['rule_search'] = Variable<String>(ruleSearch.value);
    }
    if (ruleBookInfo.present) {
      map['rule_book_info'] = Variable<String>(ruleBookInfo.value);
    }
    if (ruleToc.present) {
      map['rule_toc'] = Variable<String>(ruleToc.value);
    }
    if (ruleContent.present) {
      map['rule_content'] = Variable<String>(ruleContent.value);
    }
    if (ruleReview.present) {
      map['rule_review'] = Variable<String>(ruleReview.value);
    }
    if (mainJs.present) {
      map['main_js'] = Variable<String>(mainJs.value);
    }
    if (eventListener.present) {
      map['event_listener'] = Variable<int>(eventListener.value);
    }
    if (customButton.present) {
      map['custom_button'] = Variable<int>(customButton.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookSourcesCompanion(')
          ..write('bookSourceUrl: $bookSourceUrl, ')
          ..write('bookSourceName: $bookSourceName, ')
          ..write('bookSourceGroup: $bookSourceGroup, ')
          ..write('bookSourceType: $bookSourceType, ')
          ..write('bookUrlPattern: $bookUrlPattern, ')
          ..write('customOrder: $customOrder, ')
          ..write('enabled: $enabled, ')
          ..write('enabledExplore: $enabledExplore, ')
          ..write('jsLib: $jsLib, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('header: $header, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('loginUi: $loginUi, ')
          ..write('loginCheckJs: $loginCheckJs, ')
          ..write('coverDecodeJs: $coverDecodeJs, ')
          ..write('bookSourceComment: $bookSourceComment, ')
          ..write('variableComment: $variableComment, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('respondTime: $respondTime, ')
          ..write('weight: $weight, ')
          ..write('exploreUrl: $exploreUrl, ')
          ..write('exploreScreen: $exploreScreen, ')
          ..write('ruleExplore: $ruleExplore, ')
          ..write('searchUrl: $searchUrl, ')
          ..write('ruleSearch: $ruleSearch, ')
          ..write('ruleBookInfo: $ruleBookInfo, ')
          ..write('ruleToc: $ruleToc, ')
          ..write('ruleContent: $ruleContent, ')
          ..write('ruleReview: $ruleReview, ')
          ..write('mainJs: $mainJs, ')
          ..write('eventListener: $eventListener, ')
          ..write('customButton: $customButton, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChaptersTable extends Chapters with TableInfo<$ChaptersTable, Chapter> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChaptersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isVolumeMeta = const VerificationMeta(
    'isVolume',
  );
  @override
  late final GeneratedColumn<int> isVolume = GeneratedColumn<int>(
    'is_volume',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _baseUrlMeta = const VerificationMeta(
    'baseUrl',
  );
  @override
  late final GeneratedColumn<String> baseUrl = GeneratedColumn<String>(
    'base_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookUrlMeta = const VerificationMeta(
    'bookUrl',
  );
  @override
  late final GeneratedColumn<String> bookUrl = GeneratedColumn<String>(
    'book_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _indexMeta = const VerificationMeta('index');
  @override
  late final GeneratedColumn<int> index = GeneratedColumn<int>(
    'index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isVipMeta = const VerificationMeta('isVip');
  @override
  late final GeneratedColumn<int> isVip = GeneratedColumn<int>(
    'is_vip',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isPayMeta = const VerificationMeta('isPay');
  @override
  late final GeneratedColumn<int> isPay = GeneratedColumn<int>(
    'is_pay',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resourceUrlMeta = const VerificationMeta(
    'resourceUrl',
  );
  @override
  late final GeneratedColumn<String> resourceUrl = GeneratedColumn<String>(
    'resource_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tagMeta = const VerificationMeta('tag');
  @override
  late final GeneratedColumn<String> tag = GeneratedColumn<String>(
    'tag',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _wordCountMeta = const VerificationMeta(
    'wordCount',
  );
  @override
  late final GeneratedColumn<String> wordCount = GeneratedColumn<String>(
    'word_count',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startMeta = const VerificationMeta('start');
  @override
  late final GeneratedColumn<int> start = GeneratedColumn<int>(
    'start',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _endMeta = const VerificationMeta('end');
  @override
  late final GeneratedColumn<int> end = GeneratedColumn<int>(
    'end',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startFragmentIdMeta = const VerificationMeta(
    'startFragmentId',
  );
  @override
  late final GeneratedColumn<String> startFragmentId = GeneratedColumn<String>(
    'start_fragment_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _endFragmentIdMeta = const VerificationMeta(
    'endFragmentId',
  );
  @override
  late final GeneratedColumn<String> endFragmentId = GeneratedColumn<String>(
    'end_fragment_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _imgUrlMeta = const VerificationMeta('imgUrl');
  @override
  late final GeneratedColumn<String> imgUrl = GeneratedColumn<String>(
    'img_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    url,
    title,
    isVolume,
    baseUrl,
    bookUrl,
    index,
    isVip,
    isPay,
    resourceUrl,
    tag,
    wordCount,
    start,
    end,
    startFragmentId,
    endFragmentId,
    variable,
    imgUrl,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chapters';
  @override
  VerificationContext validateIntegrity(
    Insertable<Chapter> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('is_volume')) {
      context.handle(
        _isVolumeMeta,
        isVolume.isAcceptableOrUnknown(data['is_volume']!, _isVolumeMeta),
      );
    } else if (isInserting) {
      context.missing(_isVolumeMeta);
    }
    if (data.containsKey('base_url')) {
      context.handle(
        _baseUrlMeta,
        baseUrl.isAcceptableOrUnknown(data['base_url']!, _baseUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_baseUrlMeta);
    }
    if (data.containsKey('book_url')) {
      context.handle(
        _bookUrlMeta,
        bookUrl.isAcceptableOrUnknown(data['book_url']!, _bookUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_bookUrlMeta);
    }
    if (data.containsKey('index')) {
      context.handle(
        _indexMeta,
        index.isAcceptableOrUnknown(data['index']!, _indexMeta),
      );
    } else if (isInserting) {
      context.missing(_indexMeta);
    }
    if (data.containsKey('is_vip')) {
      context.handle(
        _isVipMeta,
        isVip.isAcceptableOrUnknown(data['is_vip']!, _isVipMeta),
      );
    } else if (isInserting) {
      context.missing(_isVipMeta);
    }
    if (data.containsKey('is_pay')) {
      context.handle(
        _isPayMeta,
        isPay.isAcceptableOrUnknown(data['is_pay']!, _isPayMeta),
      );
    } else if (isInserting) {
      context.missing(_isPayMeta);
    }
    if (data.containsKey('resource_url')) {
      context.handle(
        _resourceUrlMeta,
        resourceUrl.isAcceptableOrUnknown(
          data['resource_url']!,
          _resourceUrlMeta,
        ),
      );
    }
    if (data.containsKey('tag')) {
      context.handle(
        _tagMeta,
        tag.isAcceptableOrUnknown(data['tag']!, _tagMeta),
      );
    }
    if (data.containsKey('word_count')) {
      context.handle(
        _wordCountMeta,
        wordCount.isAcceptableOrUnknown(data['word_count']!, _wordCountMeta),
      );
    }
    if (data.containsKey('start')) {
      context.handle(
        _startMeta,
        start.isAcceptableOrUnknown(data['start']!, _startMeta),
      );
    }
    if (data.containsKey('end')) {
      context.handle(
        _endMeta,
        end.isAcceptableOrUnknown(data['end']!, _endMeta),
      );
    }
    if (data.containsKey('start_fragment_id')) {
      context.handle(
        _startFragmentIdMeta,
        startFragmentId.isAcceptableOrUnknown(
          data['start_fragment_id']!,
          _startFragmentIdMeta,
        ),
      );
    }
    if (data.containsKey('end_fragment_id')) {
      context.handle(
        _endFragmentIdMeta,
        endFragmentId.isAcceptableOrUnknown(
          data['end_fragment_id']!,
          _endFragmentIdMeta,
        ),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('img_url')) {
      context.handle(
        _imgUrlMeta,
        imgUrl.isAcceptableOrUnknown(data['img_url']!, _imgUrlMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {url, bookUrl};
  @override
  Chapter map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Chapter(
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      isVolume: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}is_volume'],
      )!,
      baseUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base_url'],
      )!,
      bookUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url'],
      )!,
      index: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}index'],
      )!,
      isVip: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}is_vip'],
      )!,
      isPay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}is_pay'],
      )!,
      resourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resource_url'],
      ),
      tag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tag'],
      ),
      wordCount: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}word_count'],
      ),
      start: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start'],
      ),
      end: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end'],
      ),
      startFragmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_fragment_id'],
      ),
      endFragmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_fragment_id'],
      ),
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      imgUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}img_url'],
      ),
    );
  }

  @override
  $ChaptersTable createAlias(String alias) {
    return $ChaptersTable(attachedDatabase, alias);
  }
}

class Chapter extends DataClass implements Insertable<Chapter> {
  final String url;
  final String title;
  final int isVolume;
  final String baseUrl;
  final String bookUrl;
  final int index;
  final int isVip;
  final int isPay;
  final String? resourceUrl;
  final String? tag;
  final String? wordCount;
  final int? start;
  final int? end;
  final String? startFragmentId;
  final String? endFragmentId;
  final String? variable;

  /// 章节配图（对应上游 imgUrl：标题段评图 / 视频封面）
  final String? imgUrl;
  const Chapter({
    required this.url,
    required this.title,
    required this.isVolume,
    required this.baseUrl,
    required this.bookUrl,
    required this.index,
    required this.isVip,
    required this.isPay,
    this.resourceUrl,
    this.tag,
    this.wordCount,
    this.start,
    this.end,
    this.startFragmentId,
    this.endFragmentId,
    this.variable,
    this.imgUrl,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['url'] = Variable<String>(url);
    map['title'] = Variable<String>(title);
    map['is_volume'] = Variable<int>(isVolume);
    map['base_url'] = Variable<String>(baseUrl);
    map['book_url'] = Variable<String>(bookUrl);
    map['index'] = Variable<int>(index);
    map['is_vip'] = Variable<int>(isVip);
    map['is_pay'] = Variable<int>(isPay);
    if (!nullToAbsent || resourceUrl != null) {
      map['resource_url'] = Variable<String>(resourceUrl);
    }
    if (!nullToAbsent || tag != null) {
      map['tag'] = Variable<String>(tag);
    }
    if (!nullToAbsent || wordCount != null) {
      map['word_count'] = Variable<String>(wordCount);
    }
    if (!nullToAbsent || start != null) {
      map['start'] = Variable<int>(start);
    }
    if (!nullToAbsent || end != null) {
      map['end'] = Variable<int>(end);
    }
    if (!nullToAbsent || startFragmentId != null) {
      map['start_fragment_id'] = Variable<String>(startFragmentId);
    }
    if (!nullToAbsent || endFragmentId != null) {
      map['end_fragment_id'] = Variable<String>(endFragmentId);
    }
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    if (!nullToAbsent || imgUrl != null) {
      map['img_url'] = Variable<String>(imgUrl);
    }
    return map;
  }

  ChaptersCompanion toCompanion(bool nullToAbsent) {
    return ChaptersCompanion(
      url: Value(url),
      title: Value(title),
      isVolume: Value(isVolume),
      baseUrl: Value(baseUrl),
      bookUrl: Value(bookUrl),
      index: Value(index),
      isVip: Value(isVip),
      isPay: Value(isPay),
      resourceUrl: resourceUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(resourceUrl),
      tag: tag == null && nullToAbsent ? const Value.absent() : Value(tag),
      wordCount: wordCount == null && nullToAbsent
          ? const Value.absent()
          : Value(wordCount),
      start: start == null && nullToAbsent
          ? const Value.absent()
          : Value(start),
      end: end == null && nullToAbsent ? const Value.absent() : Value(end),
      startFragmentId: startFragmentId == null && nullToAbsent
          ? const Value.absent()
          : Value(startFragmentId),
      endFragmentId: endFragmentId == null && nullToAbsent
          ? const Value.absent()
          : Value(endFragmentId),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      imgUrl: imgUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(imgUrl),
    );
  }

  factory Chapter.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Chapter(
      url: serializer.fromJson<String>(json['url']),
      title: serializer.fromJson<String>(json['title']),
      isVolume: serializer.fromJson<int>(json['isVolume']),
      baseUrl: serializer.fromJson<String>(json['baseUrl']),
      bookUrl: serializer.fromJson<String>(json['bookUrl']),
      index: serializer.fromJson<int>(json['index']),
      isVip: serializer.fromJson<int>(json['isVip']),
      isPay: serializer.fromJson<int>(json['isPay']),
      resourceUrl: serializer.fromJson<String?>(json['resourceUrl']),
      tag: serializer.fromJson<String?>(json['tag']),
      wordCount: serializer.fromJson<String?>(json['wordCount']),
      start: serializer.fromJson<int?>(json['start']),
      end: serializer.fromJson<int?>(json['end']),
      startFragmentId: serializer.fromJson<String?>(json['startFragmentId']),
      endFragmentId: serializer.fromJson<String?>(json['endFragmentId']),
      variable: serializer.fromJson<String?>(json['variable']),
      imgUrl: serializer.fromJson<String?>(json['imgUrl']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'url': serializer.toJson<String>(url),
      'title': serializer.toJson<String>(title),
      'isVolume': serializer.toJson<int>(isVolume),
      'baseUrl': serializer.toJson<String>(baseUrl),
      'bookUrl': serializer.toJson<String>(bookUrl),
      'index': serializer.toJson<int>(index),
      'isVip': serializer.toJson<int>(isVip),
      'isPay': serializer.toJson<int>(isPay),
      'resourceUrl': serializer.toJson<String?>(resourceUrl),
      'tag': serializer.toJson<String?>(tag),
      'wordCount': serializer.toJson<String?>(wordCount),
      'start': serializer.toJson<int?>(start),
      'end': serializer.toJson<int?>(end),
      'startFragmentId': serializer.toJson<String?>(startFragmentId),
      'endFragmentId': serializer.toJson<String?>(endFragmentId),
      'variable': serializer.toJson<String?>(variable),
      'imgUrl': serializer.toJson<String?>(imgUrl),
    };
  }

  Chapter copyWith({
    String? url,
    String? title,
    int? isVolume,
    String? baseUrl,
    String? bookUrl,
    int? index,
    int? isVip,
    int? isPay,
    Value<String?> resourceUrl = const Value.absent(),
    Value<String?> tag = const Value.absent(),
    Value<String?> wordCount = const Value.absent(),
    Value<int?> start = const Value.absent(),
    Value<int?> end = const Value.absent(),
    Value<String?> startFragmentId = const Value.absent(),
    Value<String?> endFragmentId = const Value.absent(),
    Value<String?> variable = const Value.absent(),
    Value<String?> imgUrl = const Value.absent(),
  }) => Chapter(
    url: url ?? this.url,
    title: title ?? this.title,
    isVolume: isVolume ?? this.isVolume,
    baseUrl: baseUrl ?? this.baseUrl,
    bookUrl: bookUrl ?? this.bookUrl,
    index: index ?? this.index,
    isVip: isVip ?? this.isVip,
    isPay: isPay ?? this.isPay,
    resourceUrl: resourceUrl.present ? resourceUrl.value : this.resourceUrl,
    tag: tag.present ? tag.value : this.tag,
    wordCount: wordCount.present ? wordCount.value : this.wordCount,
    start: start.present ? start.value : this.start,
    end: end.present ? end.value : this.end,
    startFragmentId: startFragmentId.present
        ? startFragmentId.value
        : this.startFragmentId,
    endFragmentId: endFragmentId.present
        ? endFragmentId.value
        : this.endFragmentId,
    variable: variable.present ? variable.value : this.variable,
    imgUrl: imgUrl.present ? imgUrl.value : this.imgUrl,
  );
  Chapter copyWithCompanion(ChaptersCompanion data) {
    return Chapter(
      url: data.url.present ? data.url.value : this.url,
      title: data.title.present ? data.title.value : this.title,
      isVolume: data.isVolume.present ? data.isVolume.value : this.isVolume,
      baseUrl: data.baseUrl.present ? data.baseUrl.value : this.baseUrl,
      bookUrl: data.bookUrl.present ? data.bookUrl.value : this.bookUrl,
      index: data.index.present ? data.index.value : this.index,
      isVip: data.isVip.present ? data.isVip.value : this.isVip,
      isPay: data.isPay.present ? data.isPay.value : this.isPay,
      resourceUrl: data.resourceUrl.present
          ? data.resourceUrl.value
          : this.resourceUrl,
      tag: data.tag.present ? data.tag.value : this.tag,
      wordCount: data.wordCount.present ? data.wordCount.value : this.wordCount,
      start: data.start.present ? data.start.value : this.start,
      end: data.end.present ? data.end.value : this.end,
      startFragmentId: data.startFragmentId.present
          ? data.startFragmentId.value
          : this.startFragmentId,
      endFragmentId: data.endFragmentId.present
          ? data.endFragmentId.value
          : this.endFragmentId,
      variable: data.variable.present ? data.variable.value : this.variable,
      imgUrl: data.imgUrl.present ? data.imgUrl.value : this.imgUrl,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Chapter(')
          ..write('url: $url, ')
          ..write('title: $title, ')
          ..write('isVolume: $isVolume, ')
          ..write('baseUrl: $baseUrl, ')
          ..write('bookUrl: $bookUrl, ')
          ..write('index: $index, ')
          ..write('isVip: $isVip, ')
          ..write('isPay: $isPay, ')
          ..write('resourceUrl: $resourceUrl, ')
          ..write('tag: $tag, ')
          ..write('wordCount: $wordCount, ')
          ..write('start: $start, ')
          ..write('end: $end, ')
          ..write('startFragmentId: $startFragmentId, ')
          ..write('endFragmentId: $endFragmentId, ')
          ..write('variable: $variable, ')
          ..write('imgUrl: $imgUrl')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    url,
    title,
    isVolume,
    baseUrl,
    bookUrl,
    index,
    isVip,
    isPay,
    resourceUrl,
    tag,
    wordCount,
    start,
    end,
    startFragmentId,
    endFragmentId,
    variable,
    imgUrl,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Chapter &&
          other.url == this.url &&
          other.title == this.title &&
          other.isVolume == this.isVolume &&
          other.baseUrl == this.baseUrl &&
          other.bookUrl == this.bookUrl &&
          other.index == this.index &&
          other.isVip == this.isVip &&
          other.isPay == this.isPay &&
          other.resourceUrl == this.resourceUrl &&
          other.tag == this.tag &&
          other.wordCount == this.wordCount &&
          other.start == this.start &&
          other.end == this.end &&
          other.startFragmentId == this.startFragmentId &&
          other.endFragmentId == this.endFragmentId &&
          other.variable == this.variable &&
          other.imgUrl == this.imgUrl);
}

class ChaptersCompanion extends UpdateCompanion<Chapter> {
  final Value<String> url;
  final Value<String> title;
  final Value<int> isVolume;
  final Value<String> baseUrl;
  final Value<String> bookUrl;
  final Value<int> index;
  final Value<int> isVip;
  final Value<int> isPay;
  final Value<String?> resourceUrl;
  final Value<String?> tag;
  final Value<String?> wordCount;
  final Value<int?> start;
  final Value<int?> end;
  final Value<String?> startFragmentId;
  final Value<String?> endFragmentId;
  final Value<String?> variable;
  final Value<String?> imgUrl;
  final Value<int> rowid;
  const ChaptersCompanion({
    this.url = const Value.absent(),
    this.title = const Value.absent(),
    this.isVolume = const Value.absent(),
    this.baseUrl = const Value.absent(),
    this.bookUrl = const Value.absent(),
    this.index = const Value.absent(),
    this.isVip = const Value.absent(),
    this.isPay = const Value.absent(),
    this.resourceUrl = const Value.absent(),
    this.tag = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.start = const Value.absent(),
    this.end = const Value.absent(),
    this.startFragmentId = const Value.absent(),
    this.endFragmentId = const Value.absent(),
    this.variable = const Value.absent(),
    this.imgUrl = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChaptersCompanion.insert({
    required String url,
    required String title,
    required int isVolume,
    required String baseUrl,
    required String bookUrl,
    required int index,
    required int isVip,
    required int isPay,
    this.resourceUrl = const Value.absent(),
    this.tag = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.start = const Value.absent(),
    this.end = const Value.absent(),
    this.startFragmentId = const Value.absent(),
    this.endFragmentId = const Value.absent(),
    this.variable = const Value.absent(),
    this.imgUrl = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : url = Value(url),
       title = Value(title),
       isVolume = Value(isVolume),
       baseUrl = Value(baseUrl),
       bookUrl = Value(bookUrl),
       index = Value(index),
       isVip = Value(isVip),
       isPay = Value(isPay);
  static Insertable<Chapter> custom({
    Expression<String>? url,
    Expression<String>? title,
    Expression<int>? isVolume,
    Expression<String>? baseUrl,
    Expression<String>? bookUrl,
    Expression<int>? index,
    Expression<int>? isVip,
    Expression<int>? isPay,
    Expression<String>? resourceUrl,
    Expression<String>? tag,
    Expression<String>? wordCount,
    Expression<int>? start,
    Expression<int>? end,
    Expression<String>? startFragmentId,
    Expression<String>? endFragmentId,
    Expression<String>? variable,
    Expression<String>? imgUrl,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (url != null) 'url': url,
      if (title != null) 'title': title,
      if (isVolume != null) 'is_volume': isVolume,
      if (baseUrl != null) 'base_url': baseUrl,
      if (bookUrl != null) 'book_url': bookUrl,
      if (index != null) 'index': index,
      if (isVip != null) 'is_vip': isVip,
      if (isPay != null) 'is_pay': isPay,
      if (resourceUrl != null) 'resource_url': resourceUrl,
      if (tag != null) 'tag': tag,
      if (wordCount != null) 'word_count': wordCount,
      if (start != null) 'start': start,
      if (end != null) 'end': end,
      if (startFragmentId != null) 'start_fragment_id': startFragmentId,
      if (endFragmentId != null) 'end_fragment_id': endFragmentId,
      if (variable != null) 'variable': variable,
      if (imgUrl != null) 'img_url': imgUrl,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChaptersCompanion copyWith({
    Value<String>? url,
    Value<String>? title,
    Value<int>? isVolume,
    Value<String>? baseUrl,
    Value<String>? bookUrl,
    Value<int>? index,
    Value<int>? isVip,
    Value<int>? isPay,
    Value<String?>? resourceUrl,
    Value<String?>? tag,
    Value<String?>? wordCount,
    Value<int?>? start,
    Value<int?>? end,
    Value<String?>? startFragmentId,
    Value<String?>? endFragmentId,
    Value<String?>? variable,
    Value<String?>? imgUrl,
    Value<int>? rowid,
  }) {
    return ChaptersCompanion(
      url: url ?? this.url,
      title: title ?? this.title,
      isVolume: isVolume ?? this.isVolume,
      baseUrl: baseUrl ?? this.baseUrl,
      bookUrl: bookUrl ?? this.bookUrl,
      index: index ?? this.index,
      isVip: isVip ?? this.isVip,
      isPay: isPay ?? this.isPay,
      resourceUrl: resourceUrl ?? this.resourceUrl,
      tag: tag ?? this.tag,
      wordCount: wordCount ?? this.wordCount,
      start: start ?? this.start,
      end: end ?? this.end,
      startFragmentId: startFragmentId ?? this.startFragmentId,
      endFragmentId: endFragmentId ?? this.endFragmentId,
      variable: variable ?? this.variable,
      imgUrl: imgUrl ?? this.imgUrl,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (isVolume.present) {
      map['is_volume'] = Variable<int>(isVolume.value);
    }
    if (baseUrl.present) {
      map['base_url'] = Variable<String>(baseUrl.value);
    }
    if (bookUrl.present) {
      map['book_url'] = Variable<String>(bookUrl.value);
    }
    if (index.present) {
      map['index'] = Variable<int>(index.value);
    }
    if (isVip.present) {
      map['is_vip'] = Variable<int>(isVip.value);
    }
    if (isPay.present) {
      map['is_pay'] = Variable<int>(isPay.value);
    }
    if (resourceUrl.present) {
      map['resource_url'] = Variable<String>(resourceUrl.value);
    }
    if (tag.present) {
      map['tag'] = Variable<String>(tag.value);
    }
    if (wordCount.present) {
      map['word_count'] = Variable<String>(wordCount.value);
    }
    if (start.present) {
      map['start'] = Variable<int>(start.value);
    }
    if (end.present) {
      map['end'] = Variable<int>(end.value);
    }
    if (startFragmentId.present) {
      map['start_fragment_id'] = Variable<String>(startFragmentId.value);
    }
    if (endFragmentId.present) {
      map['end_fragment_id'] = Variable<String>(endFragmentId.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (imgUrl.present) {
      map['img_url'] = Variable<String>(imgUrl.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChaptersCompanion(')
          ..write('url: $url, ')
          ..write('title: $title, ')
          ..write('isVolume: $isVolume, ')
          ..write('baseUrl: $baseUrl, ')
          ..write('bookUrl: $bookUrl, ')
          ..write('index: $index, ')
          ..write('isVip: $isVip, ')
          ..write('isPay: $isPay, ')
          ..write('resourceUrl: $resourceUrl, ')
          ..write('tag: $tag, ')
          ..write('wordCount: $wordCount, ')
          ..write('start: $start, ')
          ..write('end: $end, ')
          ..write('startFragmentId: $startFragmentId, ')
          ..write('endFragmentId: $endFragmentId, ')
          ..write('variable: $variable, ')
          ..write('imgUrl: $imgUrl, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReplaceRulesTable extends ReplaceRules
    with TableInfo<$ReplaceRulesTable, ReplaceRule> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReplaceRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _groupMeta = const VerificationMeta('group');
  @override
  late final GeneratedColumn<String> group = GeneratedColumn<String>(
    'group',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _patternMeta = const VerificationMeta(
    'pattern',
  );
  @override
  late final GeneratedColumn<String> pattern = GeneratedColumn<String>(
    'pattern',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _replacementMeta = const VerificationMeta(
    'replacement',
  );
  @override
  late final GeneratedColumn<String> replacement = GeneratedColumn<String>(
    'replacement',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scopeTitleMeta = const VerificationMeta(
    'scopeTitle',
  );
  @override
  late final GeneratedColumn<int> scopeTitle = GeneratedColumn<int>(
    'scope_title',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _scopeContentMeta = const VerificationMeta(
    'scopeContent',
  );
  @override
  late final GeneratedColumn<int> scopeContent = GeneratedColumn<int>(
    'scope_content',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _scopeSourceMeta = const VerificationMeta(
    'scopeSource',
  );
  @override
  late final GeneratedColumn<int> scopeSource = GeneratedColumn<int>(
    'scope_source',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _excludeScopeMeta = const VerificationMeta(
    'excludeScope',
  );
  @override
  late final GeneratedColumn<String> excludeScope = GeneratedColumn<String>(
    'exclude_scope',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isEnabledMeta = const VerificationMeta(
    'isEnabled',
  );
  @override
  late final GeneratedColumn<int> isEnabled = GeneratedColumn<int>(
    'is_enabled',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isRegexMeta = const VerificationMeta(
    'isRegex',
  );
  @override
  late final GeneratedColumn<int> isRegex = GeneratedColumn<int>(
    'is_regex',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _timeoutMillisecondMeta =
      const VerificationMeta('timeoutMillisecond');
  @override
  late final GeneratedColumn<int> timeoutMillisecond = GeneratedColumn<int>(
    'timeout_millisecond',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(3000),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    group,
    pattern,
    replacement,
    scope,
    scopeTitle,
    scopeContent,
    scopeSource,
    excludeScope,
    isEnabled,
    isRegex,
    timeoutMillisecond,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'replace_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReplaceRule> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('group')) {
      context.handle(
        _groupMeta,
        group.isAcceptableOrUnknown(data['group']!, _groupMeta),
      );
    }
    if (data.containsKey('pattern')) {
      context.handle(
        _patternMeta,
        pattern.isAcceptableOrUnknown(data['pattern']!, _patternMeta),
      );
    }
    if (data.containsKey('replacement')) {
      context.handle(
        _replacementMeta,
        replacement.isAcceptableOrUnknown(
          data['replacement']!,
          _replacementMeta,
        ),
      );
    }
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    }
    if (data.containsKey('scope_title')) {
      context.handle(
        _scopeTitleMeta,
        scopeTitle.isAcceptableOrUnknown(data['scope_title']!, _scopeTitleMeta),
      );
    }
    if (data.containsKey('scope_content')) {
      context.handle(
        _scopeContentMeta,
        scopeContent.isAcceptableOrUnknown(
          data['scope_content']!,
          _scopeContentMeta,
        ),
      );
    }
    if (data.containsKey('scope_source')) {
      context.handle(
        _scopeSourceMeta,
        scopeSource.isAcceptableOrUnknown(
          data['scope_source']!,
          _scopeSourceMeta,
        ),
      );
    }
    if (data.containsKey('exclude_scope')) {
      context.handle(
        _excludeScopeMeta,
        excludeScope.isAcceptableOrUnknown(
          data['exclude_scope']!,
          _excludeScopeMeta,
        ),
      );
    }
    if (data.containsKey('is_enabled')) {
      context.handle(
        _isEnabledMeta,
        isEnabled.isAcceptableOrUnknown(data['is_enabled']!, _isEnabledMeta),
      );
    }
    if (data.containsKey('is_regex')) {
      context.handle(
        _isRegexMeta,
        isRegex.isAcceptableOrUnknown(data['is_regex']!, _isRegexMeta),
      );
    }
    if (data.containsKey('timeout_millisecond')) {
      context.handle(
        _timeoutMillisecondMeta,
        timeoutMillisecond.isAcceptableOrUnknown(
          data['timeout_millisecond']!,
          _timeoutMillisecondMeta,
        ),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReplaceRule map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReplaceRule(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      group: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group'],
      ),
      pattern: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pattern'],
      )!,
      replacement: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}replacement'],
      )!,
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      ),
      scopeTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}scope_title'],
      )!,
      scopeContent: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}scope_content'],
      )!,
      scopeSource: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}scope_source'],
      )!,
      excludeScope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exclude_scope'],
      ),
      isEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}is_enabled'],
      )!,
      isRegex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}is_regex'],
      )!,
      timeoutMillisecond: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timeout_millisecond'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $ReplaceRulesTable createAlias(String alias) {
    return $ReplaceRulesTable(attachedDatabase, alias);
  }
}

class ReplaceRule extends DataClass implements Insertable<ReplaceRule> {
  final int id;
  final String name;
  final String? group;
  final String pattern;
  final String replacement;
  final String? scope;
  final int scopeTitle;
  final int scopeContent;
  final int scopeSource;
  final String? excludeScope;
  final int isEnabled;
  final int isRegex;
  final int timeoutMillisecond;
  final int sortOrder;
  const ReplaceRule({
    required this.id,
    required this.name,
    this.group,
    required this.pattern,
    required this.replacement,
    this.scope,
    required this.scopeTitle,
    required this.scopeContent,
    required this.scopeSource,
    this.excludeScope,
    required this.isEnabled,
    required this.isRegex,
    required this.timeoutMillisecond,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || group != null) {
      map['group'] = Variable<String>(group);
    }
    map['pattern'] = Variable<String>(pattern);
    map['replacement'] = Variable<String>(replacement);
    if (!nullToAbsent || scope != null) {
      map['scope'] = Variable<String>(scope);
    }
    map['scope_title'] = Variable<int>(scopeTitle);
    map['scope_content'] = Variable<int>(scopeContent);
    map['scope_source'] = Variable<int>(scopeSource);
    if (!nullToAbsent || excludeScope != null) {
      map['exclude_scope'] = Variable<String>(excludeScope);
    }
    map['is_enabled'] = Variable<int>(isEnabled);
    map['is_regex'] = Variable<int>(isRegex);
    map['timeout_millisecond'] = Variable<int>(timeoutMillisecond);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  ReplaceRulesCompanion toCompanion(bool nullToAbsent) {
    return ReplaceRulesCompanion(
      id: Value(id),
      name: Value(name),
      group: group == null && nullToAbsent
          ? const Value.absent()
          : Value(group),
      pattern: Value(pattern),
      replacement: Value(replacement),
      scope: scope == null && nullToAbsent
          ? const Value.absent()
          : Value(scope),
      scopeTitle: Value(scopeTitle),
      scopeContent: Value(scopeContent),
      scopeSource: Value(scopeSource),
      excludeScope: excludeScope == null && nullToAbsent
          ? const Value.absent()
          : Value(excludeScope),
      isEnabled: Value(isEnabled),
      isRegex: Value(isRegex),
      timeoutMillisecond: Value(timeoutMillisecond),
      sortOrder: Value(sortOrder),
    );
  }

  factory ReplaceRule.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReplaceRule(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      group: serializer.fromJson<String?>(json['group']),
      pattern: serializer.fromJson<String>(json['pattern']),
      replacement: serializer.fromJson<String>(json['replacement']),
      scope: serializer.fromJson<String?>(json['scope']),
      scopeTitle: serializer.fromJson<int>(json['scopeTitle']),
      scopeContent: serializer.fromJson<int>(json['scopeContent']),
      scopeSource: serializer.fromJson<int>(json['scopeSource']),
      excludeScope: serializer.fromJson<String?>(json['excludeScope']),
      isEnabled: serializer.fromJson<int>(json['isEnabled']),
      isRegex: serializer.fromJson<int>(json['isRegex']),
      timeoutMillisecond: serializer.fromJson<int>(json['timeoutMillisecond']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'group': serializer.toJson<String?>(group),
      'pattern': serializer.toJson<String>(pattern),
      'replacement': serializer.toJson<String>(replacement),
      'scope': serializer.toJson<String?>(scope),
      'scopeTitle': serializer.toJson<int>(scopeTitle),
      'scopeContent': serializer.toJson<int>(scopeContent),
      'scopeSource': serializer.toJson<int>(scopeSource),
      'excludeScope': serializer.toJson<String?>(excludeScope),
      'isEnabled': serializer.toJson<int>(isEnabled),
      'isRegex': serializer.toJson<int>(isRegex),
      'timeoutMillisecond': serializer.toJson<int>(timeoutMillisecond),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  ReplaceRule copyWith({
    int? id,
    String? name,
    Value<String?> group = const Value.absent(),
    String? pattern,
    String? replacement,
    Value<String?> scope = const Value.absent(),
    int? scopeTitle,
    int? scopeContent,
    int? scopeSource,
    Value<String?> excludeScope = const Value.absent(),
    int? isEnabled,
    int? isRegex,
    int? timeoutMillisecond,
    int? sortOrder,
  }) => ReplaceRule(
    id: id ?? this.id,
    name: name ?? this.name,
    group: group.present ? group.value : this.group,
    pattern: pattern ?? this.pattern,
    replacement: replacement ?? this.replacement,
    scope: scope.present ? scope.value : this.scope,
    scopeTitle: scopeTitle ?? this.scopeTitle,
    scopeContent: scopeContent ?? this.scopeContent,
    scopeSource: scopeSource ?? this.scopeSource,
    excludeScope: excludeScope.present ? excludeScope.value : this.excludeScope,
    isEnabled: isEnabled ?? this.isEnabled,
    isRegex: isRegex ?? this.isRegex,
    timeoutMillisecond: timeoutMillisecond ?? this.timeoutMillisecond,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  ReplaceRule copyWithCompanion(ReplaceRulesCompanion data) {
    return ReplaceRule(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      group: data.group.present ? data.group.value : this.group,
      pattern: data.pattern.present ? data.pattern.value : this.pattern,
      replacement: data.replacement.present
          ? data.replacement.value
          : this.replacement,
      scope: data.scope.present ? data.scope.value : this.scope,
      scopeTitle: data.scopeTitle.present
          ? data.scopeTitle.value
          : this.scopeTitle,
      scopeContent: data.scopeContent.present
          ? data.scopeContent.value
          : this.scopeContent,
      scopeSource: data.scopeSource.present
          ? data.scopeSource.value
          : this.scopeSource,
      excludeScope: data.excludeScope.present
          ? data.excludeScope.value
          : this.excludeScope,
      isEnabled: data.isEnabled.present ? data.isEnabled.value : this.isEnabled,
      isRegex: data.isRegex.present ? data.isRegex.value : this.isRegex,
      timeoutMillisecond: data.timeoutMillisecond.present
          ? data.timeoutMillisecond.value
          : this.timeoutMillisecond,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReplaceRule(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('group: $group, ')
          ..write('pattern: $pattern, ')
          ..write('replacement: $replacement, ')
          ..write('scope: $scope, ')
          ..write('scopeTitle: $scopeTitle, ')
          ..write('scopeContent: $scopeContent, ')
          ..write('scopeSource: $scopeSource, ')
          ..write('excludeScope: $excludeScope, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('isRegex: $isRegex, ')
          ..write('timeoutMillisecond: $timeoutMillisecond, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    group,
    pattern,
    replacement,
    scope,
    scopeTitle,
    scopeContent,
    scopeSource,
    excludeScope,
    isEnabled,
    isRegex,
    timeoutMillisecond,
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReplaceRule &&
          other.id == this.id &&
          other.name == this.name &&
          other.group == this.group &&
          other.pattern == this.pattern &&
          other.replacement == this.replacement &&
          other.scope == this.scope &&
          other.scopeTitle == this.scopeTitle &&
          other.scopeContent == this.scopeContent &&
          other.scopeSource == this.scopeSource &&
          other.excludeScope == this.excludeScope &&
          other.isEnabled == this.isEnabled &&
          other.isRegex == this.isRegex &&
          other.timeoutMillisecond == this.timeoutMillisecond &&
          other.sortOrder == this.sortOrder);
}

class ReplaceRulesCompanion extends UpdateCompanion<ReplaceRule> {
  final Value<int> id;
  final Value<String> name;
  final Value<String?> group;
  final Value<String> pattern;
  final Value<String> replacement;
  final Value<String?> scope;
  final Value<int> scopeTitle;
  final Value<int> scopeContent;
  final Value<int> scopeSource;
  final Value<String?> excludeScope;
  final Value<int> isEnabled;
  final Value<int> isRegex;
  final Value<int> timeoutMillisecond;
  final Value<int> sortOrder;
  const ReplaceRulesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.group = const Value.absent(),
    this.pattern = const Value.absent(),
    this.replacement = const Value.absent(),
    this.scope = const Value.absent(),
    this.scopeTitle = const Value.absent(),
    this.scopeContent = const Value.absent(),
    this.scopeSource = const Value.absent(),
    this.excludeScope = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.isRegex = const Value.absent(),
    this.timeoutMillisecond = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  ReplaceRulesCompanion.insert({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.group = const Value.absent(),
    this.pattern = const Value.absent(),
    this.replacement = const Value.absent(),
    this.scope = const Value.absent(),
    this.scopeTitle = const Value.absent(),
    this.scopeContent = const Value.absent(),
    this.scopeSource = const Value.absent(),
    this.excludeScope = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.isRegex = const Value.absent(),
    this.timeoutMillisecond = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  static Insertable<ReplaceRule> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? group,
    Expression<String>? pattern,
    Expression<String>? replacement,
    Expression<String>? scope,
    Expression<int>? scopeTitle,
    Expression<int>? scopeContent,
    Expression<int>? scopeSource,
    Expression<String>? excludeScope,
    Expression<int>? isEnabled,
    Expression<int>? isRegex,
    Expression<int>? timeoutMillisecond,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (group != null) 'group': group,
      if (pattern != null) 'pattern': pattern,
      if (replacement != null) 'replacement': replacement,
      if (scope != null) 'scope': scope,
      if (scopeTitle != null) 'scope_title': scopeTitle,
      if (scopeContent != null) 'scope_content': scopeContent,
      if (scopeSource != null) 'scope_source': scopeSource,
      if (excludeScope != null) 'exclude_scope': excludeScope,
      if (isEnabled != null) 'is_enabled': isEnabled,
      if (isRegex != null) 'is_regex': isRegex,
      if (timeoutMillisecond != null) 'timeout_millisecond': timeoutMillisecond,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  ReplaceRulesCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String?>? group,
    Value<String>? pattern,
    Value<String>? replacement,
    Value<String?>? scope,
    Value<int>? scopeTitle,
    Value<int>? scopeContent,
    Value<int>? scopeSource,
    Value<String?>? excludeScope,
    Value<int>? isEnabled,
    Value<int>? isRegex,
    Value<int>? timeoutMillisecond,
    Value<int>? sortOrder,
  }) {
    return ReplaceRulesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      group: group ?? this.group,
      pattern: pattern ?? this.pattern,
      replacement: replacement ?? this.replacement,
      scope: scope ?? this.scope,
      scopeTitle: scopeTitle ?? this.scopeTitle,
      scopeContent: scopeContent ?? this.scopeContent,
      scopeSource: scopeSource ?? this.scopeSource,
      excludeScope: excludeScope ?? this.excludeScope,
      isEnabled: isEnabled ?? this.isEnabled,
      isRegex: isRegex ?? this.isRegex,
      timeoutMillisecond: timeoutMillisecond ?? this.timeoutMillisecond,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (group.present) {
      map['group'] = Variable<String>(group.value);
    }
    if (pattern.present) {
      map['pattern'] = Variable<String>(pattern.value);
    }
    if (replacement.present) {
      map['replacement'] = Variable<String>(replacement.value);
    }
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (scopeTitle.present) {
      map['scope_title'] = Variable<int>(scopeTitle.value);
    }
    if (scopeContent.present) {
      map['scope_content'] = Variable<int>(scopeContent.value);
    }
    if (scopeSource.present) {
      map['scope_source'] = Variable<int>(scopeSource.value);
    }
    if (excludeScope.present) {
      map['exclude_scope'] = Variable<String>(excludeScope.value);
    }
    if (isEnabled.present) {
      map['is_enabled'] = Variable<int>(isEnabled.value);
    }
    if (isRegex.present) {
      map['is_regex'] = Variable<int>(isRegex.value);
    }
    if (timeoutMillisecond.present) {
      map['timeout_millisecond'] = Variable<int>(timeoutMillisecond.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReplaceRulesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('group: $group, ')
          ..write('pattern: $pattern, ')
          ..write('replacement: $replacement, ')
          ..write('scope: $scope, ')
          ..write('scopeTitle: $scopeTitle, ')
          ..write('scopeContent: $scopeContent, ')
          ..write('scopeSource: $scopeSource, ')
          ..write('excludeScope: $excludeScope, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('isRegex: $isRegex, ')
          ..write('timeoutMillisecond: $timeoutMillisecond, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $SearchBooksTable extends SearchBooks
    with TableInfo<$SearchBooksTable, SearchBook> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SearchBooksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookUrlMeta = const VerificationMeta(
    'bookUrl',
  );
  @override
  late final GeneratedColumn<String> bookUrl = GeneratedColumn<String>(
    'book_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originNameMeta = const VerificationMeta(
    'originName',
  );
  @override
  late final GeneratedColumn<String> originName = GeneratedColumn<String>(
    'origin_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<int> type = GeneratedColumn<int>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authorMeta = const VerificationMeta('author');
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
    'author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _introMeta = const VerificationMeta('intro');
  @override
  late final GeneratedColumn<String> intro = GeneratedColumn<String>(
    'intro',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _wordCountMeta = const VerificationMeta(
    'wordCount',
  );
  @override
  late final GeneratedColumn<String> wordCount = GeneratedColumn<String>(
    'word_count',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _latestChapterTitleMeta =
      const VerificationMeta('latestChapterTitle');
  @override
  late final GeneratedColumn<String> latestChapterTitle =
      GeneratedColumn<String>(
        'latest_chapter_title',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _tocUrlMeta = const VerificationMeta('tocUrl');
  @override
  late final GeneratedColumn<String> tocUrl = GeneratedColumn<String>(
    'toc_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timeMeta = const VerificationMeta('time');
  @override
  late final GeneratedColumn<int> time = GeneratedColumn<int>(
    'time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _originOrderMeta = const VerificationMeta(
    'originOrder',
  );
  @override
  late final GeneratedColumn<int> originOrder = GeneratedColumn<int>(
    'origin_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chapterWordCountTextMeta =
      const VerificationMeta('chapterWordCountText');
  @override
  late final GeneratedColumn<String> chapterWordCountText =
      GeneratedColumn<String>(
        'chapter_word_count_text',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _chapterWordCountMeta = const VerificationMeta(
    'chapterWordCount',
  );
  @override
  late final GeneratedColumn<int> chapterWordCount = GeneratedColumn<int>(
    'chapter_word_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(-1),
  );
  static const VerificationMeta _respondTimeMeta = const VerificationMeta(
    'respondTime',
  );
  @override
  late final GeneratedColumn<int> respondTime = GeneratedColumn<int>(
    'respond_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(-1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    bookUrl,
    origin,
    originName,
    type,
    name,
    author,
    kind,
    coverUrl,
    intro,
    wordCount,
    latestChapterTitle,
    tocUrl,
    time,
    variable,
    originOrder,
    chapterWordCountText,
    chapterWordCount,
    respondTime,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'search_books';
  @override
  VerificationContext validateIntegrity(
    Insertable<SearchBook> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_url')) {
      context.handle(
        _bookUrlMeta,
        bookUrl.isAcceptableOrUnknown(data['book_url']!, _bookUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_bookUrlMeta);
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('origin_name')) {
      context.handle(
        _originNameMeta,
        originName.isAcceptableOrUnknown(data['origin_name']!, _originNameMeta),
      );
    } else if (isInserting) {
      context.missing(_originNameMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('author')) {
      context.handle(
        _authorMeta,
        author.isAcceptableOrUnknown(data['author']!, _authorMeta),
      );
    } else if (isInserting) {
      context.missing(_authorMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('intro')) {
      context.handle(
        _introMeta,
        intro.isAcceptableOrUnknown(data['intro']!, _introMeta),
      );
    }
    if (data.containsKey('word_count')) {
      context.handle(
        _wordCountMeta,
        wordCount.isAcceptableOrUnknown(data['word_count']!, _wordCountMeta),
      );
    }
    if (data.containsKey('latest_chapter_title')) {
      context.handle(
        _latestChapterTitleMeta,
        latestChapterTitle.isAcceptableOrUnknown(
          data['latest_chapter_title']!,
          _latestChapterTitleMeta,
        ),
      );
    }
    if (data.containsKey('toc_url')) {
      context.handle(
        _tocUrlMeta,
        tocUrl.isAcceptableOrUnknown(data['toc_url']!, _tocUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_tocUrlMeta);
    }
    if (data.containsKey('time')) {
      context.handle(
        _timeMeta,
        time.isAcceptableOrUnknown(data['time']!, _timeMeta),
      );
    } else if (isInserting) {
      context.missing(_timeMeta);
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('origin_order')) {
      context.handle(
        _originOrderMeta,
        originOrder.isAcceptableOrUnknown(
          data['origin_order']!,
          _originOrderMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originOrderMeta);
    }
    if (data.containsKey('chapter_word_count_text')) {
      context.handle(
        _chapterWordCountTextMeta,
        chapterWordCountText.isAcceptableOrUnknown(
          data['chapter_word_count_text']!,
          _chapterWordCountTextMeta,
        ),
      );
    }
    if (data.containsKey('chapter_word_count')) {
      context.handle(
        _chapterWordCountMeta,
        chapterWordCount.isAcceptableOrUnknown(
          data['chapter_word_count']!,
          _chapterWordCountMeta,
        ),
      );
    }
    if (data.containsKey('respond_time')) {
      context.handle(
        _respondTimeMeta,
        respondTime.isAcceptableOrUnknown(
          data['respond_time']!,
          _respondTimeMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookUrl};
  @override
  SearchBook map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SearchBook(
      bookUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      originName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_name'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}type'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      author: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      ),
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      intro: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}intro'],
      ),
      wordCount: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}word_count'],
      ),
      latestChapterTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}latest_chapter_title'],
      ),
      tocUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}toc_url'],
      )!,
      time: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time'],
      )!,
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      originOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}origin_order'],
      )!,
      chapterWordCountText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_word_count_text'],
      ),
      chapterWordCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter_word_count'],
      )!,
      respondTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}respond_time'],
      )!,
    );
  }

  @override
  $SearchBooksTable createAlias(String alias) {
    return $SearchBooksTable(attachedDatabase, alias);
  }
}

class SearchBook extends DataClass implements Insertable<SearchBook> {
  final String bookUrl;
  final String origin;
  final String originName;
  final int type;
  final String name;
  final String author;
  final String? kind;
  final String? coverUrl;
  final String? intro;
  final String? wordCount;
  final String? latestChapterTitle;
  final String tocUrl;
  final int time;
  final String? variable;
  final int originOrder;
  final String? chapterWordCountText;
  final int chapterWordCount;
  final int respondTime;
  const SearchBook({
    required this.bookUrl,
    required this.origin,
    required this.originName,
    required this.type,
    required this.name,
    required this.author,
    this.kind,
    this.coverUrl,
    this.intro,
    this.wordCount,
    this.latestChapterTitle,
    required this.tocUrl,
    required this.time,
    this.variable,
    required this.originOrder,
    this.chapterWordCountText,
    required this.chapterWordCount,
    required this.respondTime,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_url'] = Variable<String>(bookUrl);
    map['origin'] = Variable<String>(origin);
    map['origin_name'] = Variable<String>(originName);
    map['type'] = Variable<int>(type);
    map['name'] = Variable<String>(name);
    map['author'] = Variable<String>(author);
    if (!nullToAbsent || kind != null) {
      map['kind'] = Variable<String>(kind);
    }
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    if (!nullToAbsent || intro != null) {
      map['intro'] = Variable<String>(intro);
    }
    if (!nullToAbsent || wordCount != null) {
      map['word_count'] = Variable<String>(wordCount);
    }
    if (!nullToAbsent || latestChapterTitle != null) {
      map['latest_chapter_title'] = Variable<String>(latestChapterTitle);
    }
    map['toc_url'] = Variable<String>(tocUrl);
    map['time'] = Variable<int>(time);
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    map['origin_order'] = Variable<int>(originOrder);
    if (!nullToAbsent || chapterWordCountText != null) {
      map['chapter_word_count_text'] = Variable<String>(chapterWordCountText);
    }
    map['chapter_word_count'] = Variable<int>(chapterWordCount);
    map['respond_time'] = Variable<int>(respondTime);
    return map;
  }

  SearchBooksCompanion toCompanion(bool nullToAbsent) {
    return SearchBooksCompanion(
      bookUrl: Value(bookUrl),
      origin: Value(origin),
      originName: Value(originName),
      type: Value(type),
      name: Value(name),
      author: Value(author),
      kind: kind == null && nullToAbsent ? const Value.absent() : Value(kind),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      intro: intro == null && nullToAbsent
          ? const Value.absent()
          : Value(intro),
      wordCount: wordCount == null && nullToAbsent
          ? const Value.absent()
          : Value(wordCount),
      latestChapterTitle: latestChapterTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(latestChapterTitle),
      tocUrl: Value(tocUrl),
      time: Value(time),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      originOrder: Value(originOrder),
      chapterWordCountText: chapterWordCountText == null && nullToAbsent
          ? const Value.absent()
          : Value(chapterWordCountText),
      chapterWordCount: Value(chapterWordCount),
      respondTime: Value(respondTime),
    );
  }

  factory SearchBook.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SearchBook(
      bookUrl: serializer.fromJson<String>(json['bookUrl']),
      origin: serializer.fromJson<String>(json['origin']),
      originName: serializer.fromJson<String>(json['originName']),
      type: serializer.fromJson<int>(json['type']),
      name: serializer.fromJson<String>(json['name']),
      author: serializer.fromJson<String>(json['author']),
      kind: serializer.fromJson<String?>(json['kind']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      intro: serializer.fromJson<String?>(json['intro']),
      wordCount: serializer.fromJson<String?>(json['wordCount']),
      latestChapterTitle: serializer.fromJson<String?>(
        json['latestChapterTitle'],
      ),
      tocUrl: serializer.fromJson<String>(json['tocUrl']),
      time: serializer.fromJson<int>(json['time']),
      variable: serializer.fromJson<String?>(json['variable']),
      originOrder: serializer.fromJson<int>(json['originOrder']),
      chapterWordCountText: serializer.fromJson<String?>(
        json['chapterWordCountText'],
      ),
      chapterWordCount: serializer.fromJson<int>(json['chapterWordCount']),
      respondTime: serializer.fromJson<int>(json['respondTime']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookUrl': serializer.toJson<String>(bookUrl),
      'origin': serializer.toJson<String>(origin),
      'originName': serializer.toJson<String>(originName),
      'type': serializer.toJson<int>(type),
      'name': serializer.toJson<String>(name),
      'author': serializer.toJson<String>(author),
      'kind': serializer.toJson<String?>(kind),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'intro': serializer.toJson<String?>(intro),
      'wordCount': serializer.toJson<String?>(wordCount),
      'latestChapterTitle': serializer.toJson<String?>(latestChapterTitle),
      'tocUrl': serializer.toJson<String>(tocUrl),
      'time': serializer.toJson<int>(time),
      'variable': serializer.toJson<String?>(variable),
      'originOrder': serializer.toJson<int>(originOrder),
      'chapterWordCountText': serializer.toJson<String?>(chapterWordCountText),
      'chapterWordCount': serializer.toJson<int>(chapterWordCount),
      'respondTime': serializer.toJson<int>(respondTime),
    };
  }

  SearchBook copyWith({
    String? bookUrl,
    String? origin,
    String? originName,
    int? type,
    String? name,
    String? author,
    Value<String?> kind = const Value.absent(),
    Value<String?> coverUrl = const Value.absent(),
    Value<String?> intro = const Value.absent(),
    Value<String?> wordCount = const Value.absent(),
    Value<String?> latestChapterTitle = const Value.absent(),
    String? tocUrl,
    int? time,
    Value<String?> variable = const Value.absent(),
    int? originOrder,
    Value<String?> chapterWordCountText = const Value.absent(),
    int? chapterWordCount,
    int? respondTime,
  }) => SearchBook(
    bookUrl: bookUrl ?? this.bookUrl,
    origin: origin ?? this.origin,
    originName: originName ?? this.originName,
    type: type ?? this.type,
    name: name ?? this.name,
    author: author ?? this.author,
    kind: kind.present ? kind.value : this.kind,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    intro: intro.present ? intro.value : this.intro,
    wordCount: wordCount.present ? wordCount.value : this.wordCount,
    latestChapterTitle: latestChapterTitle.present
        ? latestChapterTitle.value
        : this.latestChapterTitle,
    tocUrl: tocUrl ?? this.tocUrl,
    time: time ?? this.time,
    variable: variable.present ? variable.value : this.variable,
    originOrder: originOrder ?? this.originOrder,
    chapterWordCountText: chapterWordCountText.present
        ? chapterWordCountText.value
        : this.chapterWordCountText,
    chapterWordCount: chapterWordCount ?? this.chapterWordCount,
    respondTime: respondTime ?? this.respondTime,
  );
  SearchBook copyWithCompanion(SearchBooksCompanion data) {
    return SearchBook(
      bookUrl: data.bookUrl.present ? data.bookUrl.value : this.bookUrl,
      origin: data.origin.present ? data.origin.value : this.origin,
      originName: data.originName.present
          ? data.originName.value
          : this.originName,
      type: data.type.present ? data.type.value : this.type,
      name: data.name.present ? data.name.value : this.name,
      author: data.author.present ? data.author.value : this.author,
      kind: data.kind.present ? data.kind.value : this.kind,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      intro: data.intro.present ? data.intro.value : this.intro,
      wordCount: data.wordCount.present ? data.wordCount.value : this.wordCount,
      latestChapterTitle: data.latestChapterTitle.present
          ? data.latestChapterTitle.value
          : this.latestChapterTitle,
      tocUrl: data.tocUrl.present ? data.tocUrl.value : this.tocUrl,
      time: data.time.present ? data.time.value : this.time,
      variable: data.variable.present ? data.variable.value : this.variable,
      originOrder: data.originOrder.present
          ? data.originOrder.value
          : this.originOrder,
      chapterWordCountText: data.chapterWordCountText.present
          ? data.chapterWordCountText.value
          : this.chapterWordCountText,
      chapterWordCount: data.chapterWordCount.present
          ? data.chapterWordCount.value
          : this.chapterWordCount,
      respondTime: data.respondTime.present
          ? data.respondTime.value
          : this.respondTime,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SearchBook(')
          ..write('bookUrl: $bookUrl, ')
          ..write('origin: $origin, ')
          ..write('originName: $originName, ')
          ..write('type: $type, ')
          ..write('name: $name, ')
          ..write('author: $author, ')
          ..write('kind: $kind, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('intro: $intro, ')
          ..write('wordCount: $wordCount, ')
          ..write('latestChapterTitle: $latestChapterTitle, ')
          ..write('tocUrl: $tocUrl, ')
          ..write('time: $time, ')
          ..write('variable: $variable, ')
          ..write('originOrder: $originOrder, ')
          ..write('chapterWordCountText: $chapterWordCountText, ')
          ..write('chapterWordCount: $chapterWordCount, ')
          ..write('respondTime: $respondTime')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    bookUrl,
    origin,
    originName,
    type,
    name,
    author,
    kind,
    coverUrl,
    intro,
    wordCount,
    latestChapterTitle,
    tocUrl,
    time,
    variable,
    originOrder,
    chapterWordCountText,
    chapterWordCount,
    respondTime,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SearchBook &&
          other.bookUrl == this.bookUrl &&
          other.origin == this.origin &&
          other.originName == this.originName &&
          other.type == this.type &&
          other.name == this.name &&
          other.author == this.author &&
          other.kind == this.kind &&
          other.coverUrl == this.coverUrl &&
          other.intro == this.intro &&
          other.wordCount == this.wordCount &&
          other.latestChapterTitle == this.latestChapterTitle &&
          other.tocUrl == this.tocUrl &&
          other.time == this.time &&
          other.variable == this.variable &&
          other.originOrder == this.originOrder &&
          other.chapterWordCountText == this.chapterWordCountText &&
          other.chapterWordCount == this.chapterWordCount &&
          other.respondTime == this.respondTime);
}

class SearchBooksCompanion extends UpdateCompanion<SearchBook> {
  final Value<String> bookUrl;
  final Value<String> origin;
  final Value<String> originName;
  final Value<int> type;
  final Value<String> name;
  final Value<String> author;
  final Value<String?> kind;
  final Value<String?> coverUrl;
  final Value<String?> intro;
  final Value<String?> wordCount;
  final Value<String?> latestChapterTitle;
  final Value<String> tocUrl;
  final Value<int> time;
  final Value<String?> variable;
  final Value<int> originOrder;
  final Value<String?> chapterWordCountText;
  final Value<int> chapterWordCount;
  final Value<int> respondTime;
  final Value<int> rowid;
  const SearchBooksCompanion({
    this.bookUrl = const Value.absent(),
    this.origin = const Value.absent(),
    this.originName = const Value.absent(),
    this.type = const Value.absent(),
    this.name = const Value.absent(),
    this.author = const Value.absent(),
    this.kind = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.intro = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.latestChapterTitle = const Value.absent(),
    this.tocUrl = const Value.absent(),
    this.time = const Value.absent(),
    this.variable = const Value.absent(),
    this.originOrder = const Value.absent(),
    this.chapterWordCountText = const Value.absent(),
    this.chapterWordCount = const Value.absent(),
    this.respondTime = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SearchBooksCompanion.insert({
    required String bookUrl,
    required String origin,
    required String originName,
    required int type,
    required String name,
    required String author,
    this.kind = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.intro = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.latestChapterTitle = const Value.absent(),
    required String tocUrl,
    required int time,
    this.variable = const Value.absent(),
    required int originOrder,
    this.chapterWordCountText = const Value.absent(),
    this.chapterWordCount = const Value.absent(),
    this.respondTime = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : bookUrl = Value(bookUrl),
       origin = Value(origin),
       originName = Value(originName),
       type = Value(type),
       name = Value(name),
       author = Value(author),
       tocUrl = Value(tocUrl),
       time = Value(time),
       originOrder = Value(originOrder);
  static Insertable<SearchBook> custom({
    Expression<String>? bookUrl,
    Expression<String>? origin,
    Expression<String>? originName,
    Expression<int>? type,
    Expression<String>? name,
    Expression<String>? author,
    Expression<String>? kind,
    Expression<String>? coverUrl,
    Expression<String>? intro,
    Expression<String>? wordCount,
    Expression<String>? latestChapterTitle,
    Expression<String>? tocUrl,
    Expression<int>? time,
    Expression<String>? variable,
    Expression<int>? originOrder,
    Expression<String>? chapterWordCountText,
    Expression<int>? chapterWordCount,
    Expression<int>? respondTime,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookUrl != null) 'book_url': bookUrl,
      if (origin != null) 'origin': origin,
      if (originName != null) 'origin_name': originName,
      if (type != null) 'type': type,
      if (name != null) 'name': name,
      if (author != null) 'author': author,
      if (kind != null) 'kind': kind,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (intro != null) 'intro': intro,
      if (wordCount != null) 'word_count': wordCount,
      if (latestChapterTitle != null)
        'latest_chapter_title': latestChapterTitle,
      if (tocUrl != null) 'toc_url': tocUrl,
      if (time != null) 'time': time,
      if (variable != null) 'variable': variable,
      if (originOrder != null) 'origin_order': originOrder,
      if (chapterWordCountText != null)
        'chapter_word_count_text': chapterWordCountText,
      if (chapterWordCount != null) 'chapter_word_count': chapterWordCount,
      if (respondTime != null) 'respond_time': respondTime,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SearchBooksCompanion copyWith({
    Value<String>? bookUrl,
    Value<String>? origin,
    Value<String>? originName,
    Value<int>? type,
    Value<String>? name,
    Value<String>? author,
    Value<String?>? kind,
    Value<String?>? coverUrl,
    Value<String?>? intro,
    Value<String?>? wordCount,
    Value<String?>? latestChapterTitle,
    Value<String>? tocUrl,
    Value<int>? time,
    Value<String?>? variable,
    Value<int>? originOrder,
    Value<String?>? chapterWordCountText,
    Value<int>? chapterWordCount,
    Value<int>? respondTime,
    Value<int>? rowid,
  }) {
    return SearchBooksCompanion(
      bookUrl: bookUrl ?? this.bookUrl,
      origin: origin ?? this.origin,
      originName: originName ?? this.originName,
      type: type ?? this.type,
      name: name ?? this.name,
      author: author ?? this.author,
      kind: kind ?? this.kind,
      coverUrl: coverUrl ?? this.coverUrl,
      intro: intro ?? this.intro,
      wordCount: wordCount ?? this.wordCount,
      latestChapterTitle: latestChapterTitle ?? this.latestChapterTitle,
      tocUrl: tocUrl ?? this.tocUrl,
      time: time ?? this.time,
      variable: variable ?? this.variable,
      originOrder: originOrder ?? this.originOrder,
      chapterWordCountText: chapterWordCountText ?? this.chapterWordCountText,
      chapterWordCount: chapterWordCount ?? this.chapterWordCount,
      respondTime: respondTime ?? this.respondTime,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookUrl.present) {
      map['book_url'] = Variable<String>(bookUrl.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (originName.present) {
      map['origin_name'] = Variable<String>(originName.value);
    }
    if (type.present) {
      map['type'] = Variable<int>(type.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (intro.present) {
      map['intro'] = Variable<String>(intro.value);
    }
    if (wordCount.present) {
      map['word_count'] = Variable<String>(wordCount.value);
    }
    if (latestChapterTitle.present) {
      map['latest_chapter_title'] = Variable<String>(latestChapterTitle.value);
    }
    if (tocUrl.present) {
      map['toc_url'] = Variable<String>(tocUrl.value);
    }
    if (time.present) {
      map['time'] = Variable<int>(time.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (originOrder.present) {
      map['origin_order'] = Variable<int>(originOrder.value);
    }
    if (chapterWordCountText.present) {
      map['chapter_word_count_text'] = Variable<String>(
        chapterWordCountText.value,
      );
    }
    if (chapterWordCount.present) {
      map['chapter_word_count'] = Variable<int>(chapterWordCount.value);
    }
    if (respondTime.present) {
      map['respond_time'] = Variable<int>(respondTime.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SearchBooksCompanion(')
          ..write('bookUrl: $bookUrl, ')
          ..write('origin: $origin, ')
          ..write('originName: $originName, ')
          ..write('type: $type, ')
          ..write('name: $name, ')
          ..write('author: $author, ')
          ..write('kind: $kind, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('intro: $intro, ')
          ..write('wordCount: $wordCount, ')
          ..write('latestChapterTitle: $latestChapterTitle, ')
          ..write('tocUrl: $tocUrl, ')
          ..write('time: $time, ')
          ..write('variable: $variable, ')
          ..write('originOrder: $originOrder, ')
          ..write('chapterWordCountText: $chapterWordCountText, ')
          ..write('chapterWordCount: $chapterWordCount, ')
          ..write('respondTime: $respondTime, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SearchKeywordsTable extends SearchKeywords
    with TableInfo<$SearchKeywordsTable, SearchKeyword> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SearchKeywordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _wordMeta = const VerificationMeta('word');
  @override
  late final GeneratedColumn<String> word = GeneratedColumn<String>(
    'word',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _usageMeta = const VerificationMeta('usage');
  @override
  late final GeneratedColumn<int> usage = GeneratedColumn<int>(
    'usage',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastUseTimeMeta = const VerificationMeta(
    'lastUseTime',
  );
  @override
  late final GeneratedColumn<int> lastUseTime = GeneratedColumn<int>(
    'last_use_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [word, usage, lastUseTime];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'search_keywords';
  @override
  VerificationContext validateIntegrity(
    Insertable<SearchKeyword> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('word')) {
      context.handle(
        _wordMeta,
        word.isAcceptableOrUnknown(data['word']!, _wordMeta),
      );
    } else if (isInserting) {
      context.missing(_wordMeta);
    }
    if (data.containsKey('usage')) {
      context.handle(
        _usageMeta,
        usage.isAcceptableOrUnknown(data['usage']!, _usageMeta),
      );
    } else if (isInserting) {
      context.missing(_usageMeta);
    }
    if (data.containsKey('last_use_time')) {
      context.handle(
        _lastUseTimeMeta,
        lastUseTime.isAcceptableOrUnknown(
          data['last_use_time']!,
          _lastUseTimeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastUseTimeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {word};
  @override
  SearchKeyword map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SearchKeyword(
      word: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}word'],
      )!,
      usage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}usage'],
      )!,
      lastUseTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_use_time'],
      )!,
    );
  }

  @override
  $SearchKeywordsTable createAlias(String alias) {
    return $SearchKeywordsTable(attachedDatabase, alias);
  }
}

class SearchKeyword extends DataClass implements Insertable<SearchKeyword> {
  final String word;
  final int usage;
  final int lastUseTime;
  const SearchKeyword({
    required this.word,
    required this.usage,
    required this.lastUseTime,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['word'] = Variable<String>(word);
    map['usage'] = Variable<int>(usage);
    map['last_use_time'] = Variable<int>(lastUseTime);
    return map;
  }

  SearchKeywordsCompanion toCompanion(bool nullToAbsent) {
    return SearchKeywordsCompanion(
      word: Value(word),
      usage: Value(usage),
      lastUseTime: Value(lastUseTime),
    );
  }

  factory SearchKeyword.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SearchKeyword(
      word: serializer.fromJson<String>(json['word']),
      usage: serializer.fromJson<int>(json['usage']),
      lastUseTime: serializer.fromJson<int>(json['lastUseTime']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'word': serializer.toJson<String>(word),
      'usage': serializer.toJson<int>(usage),
      'lastUseTime': serializer.toJson<int>(lastUseTime),
    };
  }

  SearchKeyword copyWith({String? word, int? usage, int? lastUseTime}) =>
      SearchKeyword(
        word: word ?? this.word,
        usage: usage ?? this.usage,
        lastUseTime: lastUseTime ?? this.lastUseTime,
      );
  SearchKeyword copyWithCompanion(SearchKeywordsCompanion data) {
    return SearchKeyword(
      word: data.word.present ? data.word.value : this.word,
      usage: data.usage.present ? data.usage.value : this.usage,
      lastUseTime: data.lastUseTime.present
          ? data.lastUseTime.value
          : this.lastUseTime,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SearchKeyword(')
          ..write('word: $word, ')
          ..write('usage: $usage, ')
          ..write('lastUseTime: $lastUseTime')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(word, usage, lastUseTime);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SearchKeyword &&
          other.word == this.word &&
          other.usage == this.usage &&
          other.lastUseTime == this.lastUseTime);
}

class SearchKeywordsCompanion extends UpdateCompanion<SearchKeyword> {
  final Value<String> word;
  final Value<int> usage;
  final Value<int> lastUseTime;
  final Value<int> rowid;
  const SearchKeywordsCompanion({
    this.word = const Value.absent(),
    this.usage = const Value.absent(),
    this.lastUseTime = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SearchKeywordsCompanion.insert({
    required String word,
    required int usage,
    required int lastUseTime,
    this.rowid = const Value.absent(),
  }) : word = Value(word),
       usage = Value(usage),
       lastUseTime = Value(lastUseTime);
  static Insertable<SearchKeyword> custom({
    Expression<String>? word,
    Expression<int>? usage,
    Expression<int>? lastUseTime,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (word != null) 'word': word,
      if (usage != null) 'usage': usage,
      if (lastUseTime != null) 'last_use_time': lastUseTime,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SearchKeywordsCompanion copyWith({
    Value<String>? word,
    Value<int>? usage,
    Value<int>? lastUseTime,
    Value<int>? rowid,
  }) {
    return SearchKeywordsCompanion(
      word: word ?? this.word,
      usage: usage ?? this.usage,
      lastUseTime: lastUseTime ?? this.lastUseTime,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (word.present) {
      map['word'] = Variable<String>(word.value);
    }
    if (usage.present) {
      map['usage'] = Variable<int>(usage.value);
    }
    if (lastUseTime.present) {
      map['last_use_time'] = Variable<int>(lastUseTime.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SearchKeywordsCompanion(')
          ..write('word: $word, ')
          ..write('usage: $usage, ')
          ..write('lastUseTime: $lastUseTime, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CookiesTable extends Cookies with TableInfo<$CookiesTable, Cooky> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CookiesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cookieMeta = const VerificationMeta('cookie');
  @override
  late final GeneratedColumn<String> cookie = GeneratedColumn<String>(
    'cookie',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [url, cookie];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cookies';
  @override
  VerificationContext validateIntegrity(
    Insertable<Cooky> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('cookie')) {
      context.handle(
        _cookieMeta,
        cookie.isAcceptableOrUnknown(data['cookie']!, _cookieMeta),
      );
    } else if (isInserting) {
      context.missing(_cookieMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {url};
  @override
  Cooky map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Cooky(
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      cookie: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cookie'],
      )!,
    );
  }

  @override
  $CookiesTable createAlias(String alias) {
    return $CookiesTable(attachedDatabase, alias);
  }
}

class Cooky extends DataClass implements Insertable<Cooky> {
  final String url;
  final String cookie;
  const Cooky({required this.url, required this.cookie});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['url'] = Variable<String>(url);
    map['cookie'] = Variable<String>(cookie);
    return map;
  }

  CookiesCompanion toCompanion(bool nullToAbsent) {
    return CookiesCompanion(url: Value(url), cookie: Value(cookie));
  }

  factory Cooky.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Cooky(
      url: serializer.fromJson<String>(json['url']),
      cookie: serializer.fromJson<String>(json['cookie']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'url': serializer.toJson<String>(url),
      'cookie': serializer.toJson<String>(cookie),
    };
  }

  Cooky copyWith({String? url, String? cookie}) =>
      Cooky(url: url ?? this.url, cookie: cookie ?? this.cookie);
  Cooky copyWithCompanion(CookiesCompanion data) {
    return Cooky(
      url: data.url.present ? data.url.value : this.url,
      cookie: data.cookie.present ? data.cookie.value : this.cookie,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Cooky(')
          ..write('url: $url, ')
          ..write('cookie: $cookie')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(url, cookie);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Cooky && other.url == this.url && other.cookie == this.cookie);
}

class CookiesCompanion extends UpdateCompanion<Cooky> {
  final Value<String> url;
  final Value<String> cookie;
  final Value<int> rowid;
  const CookiesCompanion({
    this.url = const Value.absent(),
    this.cookie = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CookiesCompanion.insert({
    required String url,
    required String cookie,
    this.rowid = const Value.absent(),
  }) : url = Value(url),
       cookie = Value(cookie);
  static Insertable<Cooky> custom({
    Expression<String>? url,
    Expression<String>? cookie,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (url != null) 'url': url,
      if (cookie != null) 'cookie': cookie,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CookiesCompanion copyWith({
    Value<String>? url,
    Value<String>? cookie,
    Value<int>? rowid,
  }) {
    return CookiesCompanion(
      url: url ?? this.url,
      cookie: cookie ?? this.cookie,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (cookie.present) {
      map['cookie'] = Variable<String>(cookie.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CookiesCompanion(')
          ..write('url: $url, ')
          ..write('cookie: $cookie, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RssSourcesTable extends RssSources
    with TableInfo<$RssSourcesTable, RssSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RssSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceUrlMeta = const VerificationMeta(
    'sourceUrl',
  );
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
    'source_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceNameMeta = const VerificationMeta(
    'sourceName',
  );
  @override
  late final GeneratedColumn<String> sourceName = GeneratedColumn<String>(
    'source_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIconMeta = const VerificationMeta(
    'sourceIcon',
  );
  @override
  late final GeneratedColumn<String> sourceIcon = GeneratedColumn<String>(
    'source_icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceGroupMeta = const VerificationMeta(
    'sourceGroup',
  );
  @override
  late final GeneratedColumn<String> sourceGroup = GeneratedColumn<String>(
    'source_group',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceCommentMeta = const VerificationMeta(
    'sourceComment',
  );
  @override
  late final GeneratedColumn<String> sourceComment = GeneratedColumn<String>(
    'source_comment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<int> enabled = GeneratedColumn<int>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _variableCommentMeta = const VerificationMeta(
    'variableComment',
  );
  @override
  late final GeneratedColumn<String> variableComment = GeneratedColumn<String>(
    'variable_comment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _jsLibMeta = const VerificationMeta('jsLib');
  @override
  late final GeneratedColumn<String> jsLib = GeneratedColumn<String>(
    'js_lib',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledCookieJarMeta = const VerificationMeta(
    'enabledCookieJar',
  );
  @override
  late final GeneratedColumn<int> enabledCookieJar = GeneratedColumn<int>(
    'enabled_cookie_jar',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _concurrentRateMeta = const VerificationMeta(
    'concurrentRate',
  );
  @override
  late final GeneratedColumn<String> concurrentRate = GeneratedColumn<String>(
    'concurrent_rate',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _headerMeta = const VerificationMeta('header');
  @override
  late final GeneratedColumn<String> header = GeneratedColumn<String>(
    'header',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginUrlMeta = const VerificationMeta(
    'loginUrl',
  );
  @override
  late final GeneratedColumn<String> loginUrl = GeneratedColumn<String>(
    'login_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginUiMeta = const VerificationMeta(
    'loginUi',
  );
  @override
  late final GeneratedColumn<String> loginUi = GeneratedColumn<String>(
    'login_ui',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginCheckJsMeta = const VerificationMeta(
    'loginCheckJs',
  );
  @override
  late final GeneratedColumn<String> loginCheckJs = GeneratedColumn<String>(
    'login_check_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverDecodeJsMeta = const VerificationMeta(
    'coverDecodeJs',
  );
  @override
  late final GeneratedColumn<String> coverDecodeJs = GeneratedColumn<String>(
    'cover_decode_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortUrlMeta = const VerificationMeta(
    'sortUrl',
  );
  @override
  late final GeneratedColumn<String> sortUrl = GeneratedColumn<String>(
    'sort_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _singleUrlMeta = const VerificationMeta(
    'singleUrl',
  );
  @override
  late final GeneratedColumn<int> singleUrl = GeneratedColumn<int>(
    'single_url',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _articleStyleMeta = const VerificationMeta(
    'articleStyle',
  );
  @override
  late final GeneratedColumn<int> articleStyle = GeneratedColumn<int>(
    'article_style',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _ruleArticlesMeta = const VerificationMeta(
    'ruleArticles',
  );
  @override
  late final GeneratedColumn<String> ruleArticles = GeneratedColumn<String>(
    'rule_articles',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleNextPageMeta = const VerificationMeta(
    'ruleNextPage',
  );
  @override
  late final GeneratedColumn<String> ruleNextPage = GeneratedColumn<String>(
    'rule_next_page',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleTitleMeta = const VerificationMeta(
    'ruleTitle',
  );
  @override
  late final GeneratedColumn<String> ruleTitle = GeneratedColumn<String>(
    'rule_title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rulePubDateMeta = const VerificationMeta(
    'rulePubDate',
  );
  @override
  late final GeneratedColumn<String> rulePubDate = GeneratedColumn<String>(
    'rule_pub_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleDescriptionMeta = const VerificationMeta(
    'ruleDescription',
  );
  @override
  late final GeneratedColumn<String> ruleDescription = GeneratedColumn<String>(
    'rule_description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleImageMeta = const VerificationMeta(
    'ruleImage',
  );
  @override
  late final GeneratedColumn<String> ruleImage = GeneratedColumn<String>(
    'rule_image',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleLinkMeta = const VerificationMeta(
    'ruleLink',
  );
  @override
  late final GeneratedColumn<String> ruleLink = GeneratedColumn<String>(
    'rule_link',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleContentMeta = const VerificationMeta(
    'ruleContent',
  );
  @override
  late final GeneratedColumn<String> ruleContent = GeneratedColumn<String>(
    'rule_content',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentWhitelistMeta = const VerificationMeta(
    'contentWhitelist',
  );
  @override
  late final GeneratedColumn<String> contentWhitelist = GeneratedColumn<String>(
    'content_whitelist',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentBlacklistMeta = const VerificationMeta(
    'contentBlacklist',
  );
  @override
  late final GeneratedColumn<String> contentBlacklist = GeneratedColumn<String>(
    'content_blacklist',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _shouldOverrideUrlLoadingMeta =
      const VerificationMeta('shouldOverrideUrlLoading');
  @override
  late final GeneratedColumn<String> shouldOverrideUrlLoading =
      GeneratedColumn<String>(
        'should_override_url_loading',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _styleMeta = const VerificationMeta('style');
  @override
  late final GeneratedColumn<String> style = GeneratedColumn<String>(
    'style',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startStyleMeta = const VerificationMeta(
    'startStyle',
  );
  @override
  late final GeneratedColumn<String> startStyle = GeneratedColumn<String>(
    'start_style',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startHtmlMeta = const VerificationMeta(
    'startHtml',
  );
  @override
  late final GeneratedColumn<String> startHtml = GeneratedColumn<String>(
    'start_html',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startJsMeta = const VerificationMeta(
    'startJs',
  );
  @override
  late final GeneratedColumn<String> startJs = GeneratedColumn<String>(
    'start_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _preloadJsMeta = const VerificationMeta(
    'preloadJs',
  );
  @override
  late final GeneratedColumn<String> preloadJs = GeneratedColumn<String>(
    'preload_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _searchUrlMeta = const VerificationMeta(
    'searchUrl',
  );
  @override
  late final GeneratedColumn<String> searchUrl = GeneratedColumn<String>(
    'search_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nextContentUrlMeta = const VerificationMeta(
    'nextContentUrl',
  );
  @override
  late final GeneratedColumn<String> nextContentUrl = GeneratedColumn<String>(
    'next_content_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<int> type = GeneratedColumn<int>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _cacheFirstMeta = const VerificationMeta(
    'cacheFirst',
  );
  @override
  late final GeneratedColumn<int> cacheFirst = GeneratedColumn<int>(
    'cache_first',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _enableJsMeta = const VerificationMeta(
    'enableJs',
  );
  @override
  late final GeneratedColumn<int> enableJs = GeneratedColumn<int>(
    'enable_js',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _loadWithBaseUrlMeta = const VerificationMeta(
    'loadWithBaseUrl',
  );
  @override
  late final GeneratedColumn<int> loadWithBaseUrl = GeneratedColumn<int>(
    'load_with_base_url',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _injectJsMeta = const VerificationMeta(
    'injectJs',
  );
  @override
  late final GeneratedColumn<String> injectJs = GeneratedColumn<String>(
    'inject_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastUpdateTimeMeta = const VerificationMeta(
    'lastUpdateTime',
  );
  @override
  late final GeneratedColumn<int> lastUpdateTime = GeneratedColumn<int>(
    'last_update_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _customOrderMeta = const VerificationMeta(
    'customOrder',
  );
  @override
  late final GeneratedColumn<int> customOrder = GeneratedColumn<int>(
    'custom_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _preloadMeta = const VerificationMeta(
    'preload',
  );
  @override
  late final GeneratedColumn<int> preload = GeneratedColumn<int>(
    'preload',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _enableReadRecordMeta = const VerificationMeta(
    'enableReadRecord',
  );
  @override
  late final GeneratedColumn<int> enableReadRecord = GeneratedColumn<int>(
    'enable_read_record',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _showWebLogMeta = const VerificationMeta(
    'showWebLog',
  );
  @override
  late final GeneratedColumn<int> showWebLog = GeneratedColumn<int>(
    'show_web_log',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceUrl,
    sourceName,
    sourceIcon,
    sourceGroup,
    sourceComment,
    enabled,
    variableComment,
    jsLib,
    enabledCookieJar,
    concurrentRate,
    header,
    loginUrl,
    loginUi,
    loginCheckJs,
    coverDecodeJs,
    sortUrl,
    singleUrl,
    articleStyle,
    ruleArticles,
    ruleNextPage,
    ruleTitle,
    rulePubDate,
    ruleDescription,
    ruleImage,
    ruleLink,
    ruleContent,
    contentWhitelist,
    contentBlacklist,
    shouldOverrideUrlLoading,
    style,
    startStyle,
    startHtml,
    startJs,
    preloadJs,
    searchUrl,
    nextContentUrl,
    type,
    cacheFirst,
    enableJs,
    loadWithBaseUrl,
    injectJs,
    lastUpdateTime,
    customOrder,
    preload,
    enableReadRecord,
    showWebLog,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rssSources';
  @override
  VerificationContext validateIntegrity(
    Insertable<RssSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_url')) {
      context.handle(
        _sourceUrlMeta,
        sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceUrlMeta);
    }
    if (data.containsKey('source_name')) {
      context.handle(
        _sourceNameMeta,
        sourceName.isAcceptableOrUnknown(data['source_name']!, _sourceNameMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceNameMeta);
    }
    if (data.containsKey('source_icon')) {
      context.handle(
        _sourceIconMeta,
        sourceIcon.isAcceptableOrUnknown(data['source_icon']!, _sourceIconMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIconMeta);
    }
    if (data.containsKey('source_group')) {
      context.handle(
        _sourceGroupMeta,
        sourceGroup.isAcceptableOrUnknown(
          data['source_group']!,
          _sourceGroupMeta,
        ),
      );
    }
    if (data.containsKey('source_comment')) {
      context.handle(
        _sourceCommentMeta,
        sourceComment.isAcceptableOrUnknown(
          data['source_comment']!,
          _sourceCommentMeta,
        ),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    } else if (isInserting) {
      context.missing(_enabledMeta);
    }
    if (data.containsKey('variable_comment')) {
      context.handle(
        _variableCommentMeta,
        variableComment.isAcceptableOrUnknown(
          data['variable_comment']!,
          _variableCommentMeta,
        ),
      );
    }
    if (data.containsKey('js_lib')) {
      context.handle(
        _jsLibMeta,
        jsLib.isAcceptableOrUnknown(data['js_lib']!, _jsLibMeta),
      );
    }
    if (data.containsKey('enabled_cookie_jar')) {
      context.handle(
        _enabledCookieJarMeta,
        enabledCookieJar.isAcceptableOrUnknown(
          data['enabled_cookie_jar']!,
          _enabledCookieJarMeta,
        ),
      );
    }
    if (data.containsKey('concurrent_rate')) {
      context.handle(
        _concurrentRateMeta,
        concurrentRate.isAcceptableOrUnknown(
          data['concurrent_rate']!,
          _concurrentRateMeta,
        ),
      );
    }
    if (data.containsKey('header')) {
      context.handle(
        _headerMeta,
        header.isAcceptableOrUnknown(data['header']!, _headerMeta),
      );
    }
    if (data.containsKey('login_url')) {
      context.handle(
        _loginUrlMeta,
        loginUrl.isAcceptableOrUnknown(data['login_url']!, _loginUrlMeta),
      );
    }
    if (data.containsKey('login_ui')) {
      context.handle(
        _loginUiMeta,
        loginUi.isAcceptableOrUnknown(data['login_ui']!, _loginUiMeta),
      );
    }
    if (data.containsKey('login_check_js')) {
      context.handle(
        _loginCheckJsMeta,
        loginCheckJs.isAcceptableOrUnknown(
          data['login_check_js']!,
          _loginCheckJsMeta,
        ),
      );
    }
    if (data.containsKey('cover_decode_js')) {
      context.handle(
        _coverDecodeJsMeta,
        coverDecodeJs.isAcceptableOrUnknown(
          data['cover_decode_js']!,
          _coverDecodeJsMeta,
        ),
      );
    }
    if (data.containsKey('sort_url')) {
      context.handle(
        _sortUrlMeta,
        sortUrl.isAcceptableOrUnknown(data['sort_url']!, _sortUrlMeta),
      );
    }
    if (data.containsKey('single_url')) {
      context.handle(
        _singleUrlMeta,
        singleUrl.isAcceptableOrUnknown(data['single_url']!, _singleUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_singleUrlMeta);
    }
    if (data.containsKey('article_style')) {
      context.handle(
        _articleStyleMeta,
        articleStyle.isAcceptableOrUnknown(
          data['article_style']!,
          _articleStyleMeta,
        ),
      );
    }
    if (data.containsKey('rule_articles')) {
      context.handle(
        _ruleArticlesMeta,
        ruleArticles.isAcceptableOrUnknown(
          data['rule_articles']!,
          _ruleArticlesMeta,
        ),
      );
    }
    if (data.containsKey('rule_next_page')) {
      context.handle(
        _ruleNextPageMeta,
        ruleNextPage.isAcceptableOrUnknown(
          data['rule_next_page']!,
          _ruleNextPageMeta,
        ),
      );
    }
    if (data.containsKey('rule_title')) {
      context.handle(
        _ruleTitleMeta,
        ruleTitle.isAcceptableOrUnknown(data['rule_title']!, _ruleTitleMeta),
      );
    }
    if (data.containsKey('rule_pub_date')) {
      context.handle(
        _rulePubDateMeta,
        rulePubDate.isAcceptableOrUnknown(
          data['rule_pub_date']!,
          _rulePubDateMeta,
        ),
      );
    }
    if (data.containsKey('rule_description')) {
      context.handle(
        _ruleDescriptionMeta,
        ruleDescription.isAcceptableOrUnknown(
          data['rule_description']!,
          _ruleDescriptionMeta,
        ),
      );
    }
    if (data.containsKey('rule_image')) {
      context.handle(
        _ruleImageMeta,
        ruleImage.isAcceptableOrUnknown(data['rule_image']!, _ruleImageMeta),
      );
    }
    if (data.containsKey('rule_link')) {
      context.handle(
        _ruleLinkMeta,
        ruleLink.isAcceptableOrUnknown(data['rule_link']!, _ruleLinkMeta),
      );
    }
    if (data.containsKey('rule_content')) {
      context.handle(
        _ruleContentMeta,
        ruleContent.isAcceptableOrUnknown(
          data['rule_content']!,
          _ruleContentMeta,
        ),
      );
    }
    if (data.containsKey('content_whitelist')) {
      context.handle(
        _contentWhitelistMeta,
        contentWhitelist.isAcceptableOrUnknown(
          data['content_whitelist']!,
          _contentWhitelistMeta,
        ),
      );
    }
    if (data.containsKey('content_blacklist')) {
      context.handle(
        _contentBlacklistMeta,
        contentBlacklist.isAcceptableOrUnknown(
          data['content_blacklist']!,
          _contentBlacklistMeta,
        ),
      );
    }
    if (data.containsKey('should_override_url_loading')) {
      context.handle(
        _shouldOverrideUrlLoadingMeta,
        shouldOverrideUrlLoading.isAcceptableOrUnknown(
          data['should_override_url_loading']!,
          _shouldOverrideUrlLoadingMeta,
        ),
      );
    }
    if (data.containsKey('style')) {
      context.handle(
        _styleMeta,
        style.isAcceptableOrUnknown(data['style']!, _styleMeta),
      );
    }
    if (data.containsKey('start_style')) {
      context.handle(
        _startStyleMeta,
        startStyle.isAcceptableOrUnknown(data['start_style']!, _startStyleMeta),
      );
    }
    if (data.containsKey('start_html')) {
      context.handle(
        _startHtmlMeta,
        startHtml.isAcceptableOrUnknown(data['start_html']!, _startHtmlMeta),
      );
    }
    if (data.containsKey('start_js')) {
      context.handle(
        _startJsMeta,
        startJs.isAcceptableOrUnknown(data['start_js']!, _startJsMeta),
      );
    }
    if (data.containsKey('preload_js')) {
      context.handle(
        _preloadJsMeta,
        preloadJs.isAcceptableOrUnknown(data['preload_js']!, _preloadJsMeta),
      );
    }
    if (data.containsKey('search_url')) {
      context.handle(
        _searchUrlMeta,
        searchUrl.isAcceptableOrUnknown(data['search_url']!, _searchUrlMeta),
      );
    }
    if (data.containsKey('next_content_url')) {
      context.handle(
        _nextContentUrlMeta,
        nextContentUrl.isAcceptableOrUnknown(
          data['next_content_url']!,
          _nextContentUrlMeta,
        ),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    }
    if (data.containsKey('cache_first')) {
      context.handle(
        _cacheFirstMeta,
        cacheFirst.isAcceptableOrUnknown(data['cache_first']!, _cacheFirstMeta),
      );
    }
    if (data.containsKey('enable_js')) {
      context.handle(
        _enableJsMeta,
        enableJs.isAcceptableOrUnknown(data['enable_js']!, _enableJsMeta),
      );
    }
    if (data.containsKey('load_with_base_url')) {
      context.handle(
        _loadWithBaseUrlMeta,
        loadWithBaseUrl.isAcceptableOrUnknown(
          data['load_with_base_url']!,
          _loadWithBaseUrlMeta,
        ),
      );
    }
    if (data.containsKey('inject_js')) {
      context.handle(
        _injectJsMeta,
        injectJs.isAcceptableOrUnknown(data['inject_js']!, _injectJsMeta),
      );
    }
    if (data.containsKey('last_update_time')) {
      context.handle(
        _lastUpdateTimeMeta,
        lastUpdateTime.isAcceptableOrUnknown(
          data['last_update_time']!,
          _lastUpdateTimeMeta,
        ),
      );
    }
    if (data.containsKey('custom_order')) {
      context.handle(
        _customOrderMeta,
        customOrder.isAcceptableOrUnknown(
          data['custom_order']!,
          _customOrderMeta,
        ),
      );
    }
    if (data.containsKey('preload')) {
      context.handle(
        _preloadMeta,
        preload.isAcceptableOrUnknown(data['preload']!, _preloadMeta),
      );
    }
    if (data.containsKey('enable_read_record')) {
      context.handle(
        _enableReadRecordMeta,
        enableReadRecord.isAcceptableOrUnknown(
          data['enable_read_record']!,
          _enableReadRecordMeta,
        ),
      );
    }
    if (data.containsKey('show_web_log')) {
      context.handle(
        _showWebLogMeta,
        showWebLog.isAcceptableOrUnknown(
          data['show_web_log']!,
          _showWebLogMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceUrl};
  @override
  RssSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RssSource(
      sourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_url'],
      )!,
      sourceName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_name'],
      )!,
      sourceIcon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_icon'],
      )!,
      sourceGroup: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_group'],
      ),
      sourceComment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_comment'],
      ),
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enabled'],
      )!,
      variableComment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable_comment'],
      ),
      jsLib: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}js_lib'],
      ),
      enabledCookieJar: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enabled_cookie_jar'],
      ),
      concurrentRate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}concurrent_rate'],
      ),
      header: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}header'],
      ),
      loginUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_url'],
      ),
      loginUi: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_ui'],
      ),
      loginCheckJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_check_js'],
      ),
      coverDecodeJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_decode_js'],
      ),
      sortUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_url'],
      ),
      singleUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}single_url'],
      )!,
      articleStyle: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}article_style'],
      )!,
      ruleArticles: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_articles'],
      ),
      ruleNextPage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_next_page'],
      ),
      ruleTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_title'],
      ),
      rulePubDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_pub_date'],
      ),
      ruleDescription: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_description'],
      ),
      ruleImage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_image'],
      ),
      ruleLink: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_link'],
      ),
      ruleContent: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_content'],
      ),
      contentWhitelist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_whitelist'],
      ),
      contentBlacklist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_blacklist'],
      ),
      shouldOverrideUrlLoading: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}should_override_url_loading'],
      ),
      style: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}style'],
      ),
      startStyle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_style'],
      ),
      startHtml: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_html'],
      ),
      startJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_js'],
      ),
      preloadJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}preload_js'],
      ),
      searchUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}search_url'],
      ),
      nextContentUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}next_content_url'],
      ),
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}type'],
      )!,
      cacheFirst: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cache_first'],
      )!,
      enableJs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enable_js'],
      )!,
      loadWithBaseUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}load_with_base_url'],
      )!,
      injectJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}inject_js'],
      ),
      lastUpdateTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_update_time'],
      )!,
      customOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_order'],
      )!,
      preload: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}preload'],
      )!,
      enableReadRecord: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enable_read_record'],
      )!,
      showWebLog: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}show_web_log'],
      )!,
    );
  }

  @override
  $RssSourcesTable createAlias(String alias) {
    return $RssSourcesTable(attachedDatabase, alias);
  }
}

class RssSource extends DataClass implements Insertable<RssSource> {
  final String sourceUrl;
  final String sourceName;
  final String sourceIcon;
  final String? sourceGroup;
  final String? sourceComment;
  final int enabled;
  final String? variableComment;
  final String? jsLib;
  final int? enabledCookieJar;
  final String? concurrentRate;
  final String? header;
  final String? loginUrl;
  final String? loginUi;
  final String? loginCheckJs;
  final String? coverDecodeJs;
  final String? sortUrl;
  final int singleUrl;
  final int articleStyle;
  final String? ruleArticles;
  final String? ruleNextPage;
  final String? ruleTitle;
  final String? rulePubDate;
  final String? ruleDescription;
  final String? ruleImage;
  final String? ruleLink;
  final String? ruleContent;
  final String? contentWhitelist;
  final String? contentBlacklist;
  final String? shouldOverrideUrlLoading;
  final String? style;
  final String? startStyle;
  final String? startHtml;
  final String? startJs;
  final String? preloadJs;
  final String? searchUrl;
  final String? nextContentUrl;
  final int type;
  final int cacheFirst;
  final int enableJs;
  final int loadWithBaseUrl;
  final String? injectJs;
  final int lastUpdateTime;
  final int customOrder;

  /// 是否预加载文章列表（对应上游 preload）
  final int preload;

  /// 是否记录阅读时长（对应上游 enableReadRecord，默认开）
  final int enableReadRecord;

  /// 阅读页是否显示网页日志（对应上游 showWebLog）
  final int showWebLog;
  const RssSource({
    required this.sourceUrl,
    required this.sourceName,
    required this.sourceIcon,
    this.sourceGroup,
    this.sourceComment,
    required this.enabled,
    this.variableComment,
    this.jsLib,
    this.enabledCookieJar,
    this.concurrentRate,
    this.header,
    this.loginUrl,
    this.loginUi,
    this.loginCheckJs,
    this.coverDecodeJs,
    this.sortUrl,
    required this.singleUrl,
    required this.articleStyle,
    this.ruleArticles,
    this.ruleNextPage,
    this.ruleTitle,
    this.rulePubDate,
    this.ruleDescription,
    this.ruleImage,
    this.ruleLink,
    this.ruleContent,
    this.contentWhitelist,
    this.contentBlacklist,
    this.shouldOverrideUrlLoading,
    this.style,
    this.startStyle,
    this.startHtml,
    this.startJs,
    this.preloadJs,
    this.searchUrl,
    this.nextContentUrl,
    required this.type,
    required this.cacheFirst,
    required this.enableJs,
    required this.loadWithBaseUrl,
    this.injectJs,
    required this.lastUpdateTime,
    required this.customOrder,
    required this.preload,
    required this.enableReadRecord,
    required this.showWebLog,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_url'] = Variable<String>(sourceUrl);
    map['source_name'] = Variable<String>(sourceName);
    map['source_icon'] = Variable<String>(sourceIcon);
    if (!nullToAbsent || sourceGroup != null) {
      map['source_group'] = Variable<String>(sourceGroup);
    }
    if (!nullToAbsent || sourceComment != null) {
      map['source_comment'] = Variable<String>(sourceComment);
    }
    map['enabled'] = Variable<int>(enabled);
    if (!nullToAbsent || variableComment != null) {
      map['variable_comment'] = Variable<String>(variableComment);
    }
    if (!nullToAbsent || jsLib != null) {
      map['js_lib'] = Variable<String>(jsLib);
    }
    if (!nullToAbsent || enabledCookieJar != null) {
      map['enabled_cookie_jar'] = Variable<int>(enabledCookieJar);
    }
    if (!nullToAbsent || concurrentRate != null) {
      map['concurrent_rate'] = Variable<String>(concurrentRate);
    }
    if (!nullToAbsent || header != null) {
      map['header'] = Variable<String>(header);
    }
    if (!nullToAbsent || loginUrl != null) {
      map['login_url'] = Variable<String>(loginUrl);
    }
    if (!nullToAbsent || loginUi != null) {
      map['login_ui'] = Variable<String>(loginUi);
    }
    if (!nullToAbsent || loginCheckJs != null) {
      map['login_check_js'] = Variable<String>(loginCheckJs);
    }
    if (!nullToAbsent || coverDecodeJs != null) {
      map['cover_decode_js'] = Variable<String>(coverDecodeJs);
    }
    if (!nullToAbsent || sortUrl != null) {
      map['sort_url'] = Variable<String>(sortUrl);
    }
    map['single_url'] = Variable<int>(singleUrl);
    map['article_style'] = Variable<int>(articleStyle);
    if (!nullToAbsent || ruleArticles != null) {
      map['rule_articles'] = Variable<String>(ruleArticles);
    }
    if (!nullToAbsent || ruleNextPage != null) {
      map['rule_next_page'] = Variable<String>(ruleNextPage);
    }
    if (!nullToAbsent || ruleTitle != null) {
      map['rule_title'] = Variable<String>(ruleTitle);
    }
    if (!nullToAbsent || rulePubDate != null) {
      map['rule_pub_date'] = Variable<String>(rulePubDate);
    }
    if (!nullToAbsent || ruleDescription != null) {
      map['rule_description'] = Variable<String>(ruleDescription);
    }
    if (!nullToAbsent || ruleImage != null) {
      map['rule_image'] = Variable<String>(ruleImage);
    }
    if (!nullToAbsent || ruleLink != null) {
      map['rule_link'] = Variable<String>(ruleLink);
    }
    if (!nullToAbsent || ruleContent != null) {
      map['rule_content'] = Variable<String>(ruleContent);
    }
    if (!nullToAbsent || contentWhitelist != null) {
      map['content_whitelist'] = Variable<String>(contentWhitelist);
    }
    if (!nullToAbsent || contentBlacklist != null) {
      map['content_blacklist'] = Variable<String>(contentBlacklist);
    }
    if (!nullToAbsent || shouldOverrideUrlLoading != null) {
      map['should_override_url_loading'] = Variable<String>(
        shouldOverrideUrlLoading,
      );
    }
    if (!nullToAbsent || style != null) {
      map['style'] = Variable<String>(style);
    }
    if (!nullToAbsent || startStyle != null) {
      map['start_style'] = Variable<String>(startStyle);
    }
    if (!nullToAbsent || startHtml != null) {
      map['start_html'] = Variable<String>(startHtml);
    }
    if (!nullToAbsent || startJs != null) {
      map['start_js'] = Variable<String>(startJs);
    }
    if (!nullToAbsent || preloadJs != null) {
      map['preload_js'] = Variable<String>(preloadJs);
    }
    if (!nullToAbsent || searchUrl != null) {
      map['search_url'] = Variable<String>(searchUrl);
    }
    if (!nullToAbsent || nextContentUrl != null) {
      map['next_content_url'] = Variable<String>(nextContentUrl);
    }
    map['type'] = Variable<int>(type);
    map['cache_first'] = Variable<int>(cacheFirst);
    map['enable_js'] = Variable<int>(enableJs);
    map['load_with_base_url'] = Variable<int>(loadWithBaseUrl);
    if (!nullToAbsent || injectJs != null) {
      map['inject_js'] = Variable<String>(injectJs);
    }
    map['last_update_time'] = Variable<int>(lastUpdateTime);
    map['custom_order'] = Variable<int>(customOrder);
    map['preload'] = Variable<int>(preload);
    map['enable_read_record'] = Variable<int>(enableReadRecord);
    map['show_web_log'] = Variable<int>(showWebLog);
    return map;
  }

  RssSourcesCompanion toCompanion(bool nullToAbsent) {
    return RssSourcesCompanion(
      sourceUrl: Value(sourceUrl),
      sourceName: Value(sourceName),
      sourceIcon: Value(sourceIcon),
      sourceGroup: sourceGroup == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceGroup),
      sourceComment: sourceComment == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceComment),
      enabled: Value(enabled),
      variableComment: variableComment == null && nullToAbsent
          ? const Value.absent()
          : Value(variableComment),
      jsLib: jsLib == null && nullToAbsent
          ? const Value.absent()
          : Value(jsLib),
      enabledCookieJar: enabledCookieJar == null && nullToAbsent
          ? const Value.absent()
          : Value(enabledCookieJar),
      concurrentRate: concurrentRate == null && nullToAbsent
          ? const Value.absent()
          : Value(concurrentRate),
      header: header == null && nullToAbsent
          ? const Value.absent()
          : Value(header),
      loginUrl: loginUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUrl),
      loginUi: loginUi == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUi),
      loginCheckJs: loginCheckJs == null && nullToAbsent
          ? const Value.absent()
          : Value(loginCheckJs),
      coverDecodeJs: coverDecodeJs == null && nullToAbsent
          ? const Value.absent()
          : Value(coverDecodeJs),
      sortUrl: sortUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(sortUrl),
      singleUrl: Value(singleUrl),
      articleStyle: Value(articleStyle),
      ruleArticles: ruleArticles == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleArticles),
      ruleNextPage: ruleNextPage == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleNextPage),
      ruleTitle: ruleTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleTitle),
      rulePubDate: rulePubDate == null && nullToAbsent
          ? const Value.absent()
          : Value(rulePubDate),
      ruleDescription: ruleDescription == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleDescription),
      ruleImage: ruleImage == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleImage),
      ruleLink: ruleLink == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleLink),
      ruleContent: ruleContent == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleContent),
      contentWhitelist: contentWhitelist == null && nullToAbsent
          ? const Value.absent()
          : Value(contentWhitelist),
      contentBlacklist: contentBlacklist == null && nullToAbsent
          ? const Value.absent()
          : Value(contentBlacklist),
      shouldOverrideUrlLoading: shouldOverrideUrlLoading == null && nullToAbsent
          ? const Value.absent()
          : Value(shouldOverrideUrlLoading),
      style: style == null && nullToAbsent
          ? const Value.absent()
          : Value(style),
      startStyle: startStyle == null && nullToAbsent
          ? const Value.absent()
          : Value(startStyle),
      startHtml: startHtml == null && nullToAbsent
          ? const Value.absent()
          : Value(startHtml),
      startJs: startJs == null && nullToAbsent
          ? const Value.absent()
          : Value(startJs),
      preloadJs: preloadJs == null && nullToAbsent
          ? const Value.absent()
          : Value(preloadJs),
      searchUrl: searchUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(searchUrl),
      nextContentUrl: nextContentUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(nextContentUrl),
      type: Value(type),
      cacheFirst: Value(cacheFirst),
      enableJs: Value(enableJs),
      loadWithBaseUrl: Value(loadWithBaseUrl),
      injectJs: injectJs == null && nullToAbsent
          ? const Value.absent()
          : Value(injectJs),
      lastUpdateTime: Value(lastUpdateTime),
      customOrder: Value(customOrder),
      preload: Value(preload),
      enableReadRecord: Value(enableReadRecord),
      showWebLog: Value(showWebLog),
    );
  }

  factory RssSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RssSource(
      sourceUrl: serializer.fromJson<String>(json['sourceUrl']),
      sourceName: serializer.fromJson<String>(json['sourceName']),
      sourceIcon: serializer.fromJson<String>(json['sourceIcon']),
      sourceGroup: serializer.fromJson<String?>(json['sourceGroup']),
      sourceComment: serializer.fromJson<String?>(json['sourceComment']),
      enabled: serializer.fromJson<int>(json['enabled']),
      variableComment: serializer.fromJson<String?>(json['variableComment']),
      jsLib: serializer.fromJson<String?>(json['jsLib']),
      enabledCookieJar: serializer.fromJson<int?>(json['enabledCookieJar']),
      concurrentRate: serializer.fromJson<String?>(json['concurrentRate']),
      header: serializer.fromJson<String?>(json['header']),
      loginUrl: serializer.fromJson<String?>(json['loginUrl']),
      loginUi: serializer.fromJson<String?>(json['loginUi']),
      loginCheckJs: serializer.fromJson<String?>(json['loginCheckJs']),
      coverDecodeJs: serializer.fromJson<String?>(json['coverDecodeJs']),
      sortUrl: serializer.fromJson<String?>(json['sortUrl']),
      singleUrl: serializer.fromJson<int>(json['singleUrl']),
      articleStyle: serializer.fromJson<int>(json['articleStyle']),
      ruleArticles: serializer.fromJson<String?>(json['ruleArticles']),
      ruleNextPage: serializer.fromJson<String?>(json['ruleNextPage']),
      ruleTitle: serializer.fromJson<String?>(json['ruleTitle']),
      rulePubDate: serializer.fromJson<String?>(json['rulePubDate']),
      ruleDescription: serializer.fromJson<String?>(json['ruleDescription']),
      ruleImage: serializer.fromJson<String?>(json['ruleImage']),
      ruleLink: serializer.fromJson<String?>(json['ruleLink']),
      ruleContent: serializer.fromJson<String?>(json['ruleContent']),
      contentWhitelist: serializer.fromJson<String?>(json['contentWhitelist']),
      contentBlacklist: serializer.fromJson<String?>(json['contentBlacklist']),
      shouldOverrideUrlLoading: serializer.fromJson<String?>(
        json['shouldOverrideUrlLoading'],
      ),
      style: serializer.fromJson<String?>(json['style']),
      startStyle: serializer.fromJson<String?>(json['startStyle']),
      startHtml: serializer.fromJson<String?>(json['startHtml']),
      startJs: serializer.fromJson<String?>(json['startJs']),
      preloadJs: serializer.fromJson<String?>(json['preloadJs']),
      searchUrl: serializer.fromJson<String?>(json['searchUrl']),
      nextContentUrl: serializer.fromJson<String?>(json['nextContentUrl']),
      type: serializer.fromJson<int>(json['type']),
      cacheFirst: serializer.fromJson<int>(json['cacheFirst']),
      enableJs: serializer.fromJson<int>(json['enableJs']),
      loadWithBaseUrl: serializer.fromJson<int>(json['loadWithBaseUrl']),
      injectJs: serializer.fromJson<String?>(json['injectJs']),
      lastUpdateTime: serializer.fromJson<int>(json['lastUpdateTime']),
      customOrder: serializer.fromJson<int>(json['customOrder']),
      preload: serializer.fromJson<int>(json['preload']),
      enableReadRecord: serializer.fromJson<int>(json['enableReadRecord']),
      showWebLog: serializer.fromJson<int>(json['showWebLog']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceUrl': serializer.toJson<String>(sourceUrl),
      'sourceName': serializer.toJson<String>(sourceName),
      'sourceIcon': serializer.toJson<String>(sourceIcon),
      'sourceGroup': serializer.toJson<String?>(sourceGroup),
      'sourceComment': serializer.toJson<String?>(sourceComment),
      'enabled': serializer.toJson<int>(enabled),
      'variableComment': serializer.toJson<String?>(variableComment),
      'jsLib': serializer.toJson<String?>(jsLib),
      'enabledCookieJar': serializer.toJson<int?>(enabledCookieJar),
      'concurrentRate': serializer.toJson<String?>(concurrentRate),
      'header': serializer.toJson<String?>(header),
      'loginUrl': serializer.toJson<String?>(loginUrl),
      'loginUi': serializer.toJson<String?>(loginUi),
      'loginCheckJs': serializer.toJson<String?>(loginCheckJs),
      'coverDecodeJs': serializer.toJson<String?>(coverDecodeJs),
      'sortUrl': serializer.toJson<String?>(sortUrl),
      'singleUrl': serializer.toJson<int>(singleUrl),
      'articleStyle': serializer.toJson<int>(articleStyle),
      'ruleArticles': serializer.toJson<String?>(ruleArticles),
      'ruleNextPage': serializer.toJson<String?>(ruleNextPage),
      'ruleTitle': serializer.toJson<String?>(ruleTitle),
      'rulePubDate': serializer.toJson<String?>(rulePubDate),
      'ruleDescription': serializer.toJson<String?>(ruleDescription),
      'ruleImage': serializer.toJson<String?>(ruleImage),
      'ruleLink': serializer.toJson<String?>(ruleLink),
      'ruleContent': serializer.toJson<String?>(ruleContent),
      'contentWhitelist': serializer.toJson<String?>(contentWhitelist),
      'contentBlacklist': serializer.toJson<String?>(contentBlacklist),
      'shouldOverrideUrlLoading': serializer.toJson<String?>(
        shouldOverrideUrlLoading,
      ),
      'style': serializer.toJson<String?>(style),
      'startStyle': serializer.toJson<String?>(startStyle),
      'startHtml': serializer.toJson<String?>(startHtml),
      'startJs': serializer.toJson<String?>(startJs),
      'preloadJs': serializer.toJson<String?>(preloadJs),
      'searchUrl': serializer.toJson<String?>(searchUrl),
      'nextContentUrl': serializer.toJson<String?>(nextContentUrl),
      'type': serializer.toJson<int>(type),
      'cacheFirst': serializer.toJson<int>(cacheFirst),
      'enableJs': serializer.toJson<int>(enableJs),
      'loadWithBaseUrl': serializer.toJson<int>(loadWithBaseUrl),
      'injectJs': serializer.toJson<String?>(injectJs),
      'lastUpdateTime': serializer.toJson<int>(lastUpdateTime),
      'customOrder': serializer.toJson<int>(customOrder),
      'preload': serializer.toJson<int>(preload),
      'enableReadRecord': serializer.toJson<int>(enableReadRecord),
      'showWebLog': serializer.toJson<int>(showWebLog),
    };
  }

  RssSource copyWith({
    String? sourceUrl,
    String? sourceName,
    String? sourceIcon,
    Value<String?> sourceGroup = const Value.absent(),
    Value<String?> sourceComment = const Value.absent(),
    int? enabled,
    Value<String?> variableComment = const Value.absent(),
    Value<String?> jsLib = const Value.absent(),
    Value<int?> enabledCookieJar = const Value.absent(),
    Value<String?> concurrentRate = const Value.absent(),
    Value<String?> header = const Value.absent(),
    Value<String?> loginUrl = const Value.absent(),
    Value<String?> loginUi = const Value.absent(),
    Value<String?> loginCheckJs = const Value.absent(),
    Value<String?> coverDecodeJs = const Value.absent(),
    Value<String?> sortUrl = const Value.absent(),
    int? singleUrl,
    int? articleStyle,
    Value<String?> ruleArticles = const Value.absent(),
    Value<String?> ruleNextPage = const Value.absent(),
    Value<String?> ruleTitle = const Value.absent(),
    Value<String?> rulePubDate = const Value.absent(),
    Value<String?> ruleDescription = const Value.absent(),
    Value<String?> ruleImage = const Value.absent(),
    Value<String?> ruleLink = const Value.absent(),
    Value<String?> ruleContent = const Value.absent(),
    Value<String?> contentWhitelist = const Value.absent(),
    Value<String?> contentBlacklist = const Value.absent(),
    Value<String?> shouldOverrideUrlLoading = const Value.absent(),
    Value<String?> style = const Value.absent(),
    Value<String?> startStyle = const Value.absent(),
    Value<String?> startHtml = const Value.absent(),
    Value<String?> startJs = const Value.absent(),
    Value<String?> preloadJs = const Value.absent(),
    Value<String?> searchUrl = const Value.absent(),
    Value<String?> nextContentUrl = const Value.absent(),
    int? type,
    int? cacheFirst,
    int? enableJs,
    int? loadWithBaseUrl,
    Value<String?> injectJs = const Value.absent(),
    int? lastUpdateTime,
    int? customOrder,
    int? preload,
    int? enableReadRecord,
    int? showWebLog,
  }) => RssSource(
    sourceUrl: sourceUrl ?? this.sourceUrl,
    sourceName: sourceName ?? this.sourceName,
    sourceIcon: sourceIcon ?? this.sourceIcon,
    sourceGroup: sourceGroup.present ? sourceGroup.value : this.sourceGroup,
    sourceComment: sourceComment.present
        ? sourceComment.value
        : this.sourceComment,
    enabled: enabled ?? this.enabled,
    variableComment: variableComment.present
        ? variableComment.value
        : this.variableComment,
    jsLib: jsLib.present ? jsLib.value : this.jsLib,
    enabledCookieJar: enabledCookieJar.present
        ? enabledCookieJar.value
        : this.enabledCookieJar,
    concurrentRate: concurrentRate.present
        ? concurrentRate.value
        : this.concurrentRate,
    header: header.present ? header.value : this.header,
    loginUrl: loginUrl.present ? loginUrl.value : this.loginUrl,
    loginUi: loginUi.present ? loginUi.value : this.loginUi,
    loginCheckJs: loginCheckJs.present ? loginCheckJs.value : this.loginCheckJs,
    coverDecodeJs: coverDecodeJs.present
        ? coverDecodeJs.value
        : this.coverDecodeJs,
    sortUrl: sortUrl.present ? sortUrl.value : this.sortUrl,
    singleUrl: singleUrl ?? this.singleUrl,
    articleStyle: articleStyle ?? this.articleStyle,
    ruleArticles: ruleArticles.present ? ruleArticles.value : this.ruleArticles,
    ruleNextPage: ruleNextPage.present ? ruleNextPage.value : this.ruleNextPage,
    ruleTitle: ruleTitle.present ? ruleTitle.value : this.ruleTitle,
    rulePubDate: rulePubDate.present ? rulePubDate.value : this.rulePubDate,
    ruleDescription: ruleDescription.present
        ? ruleDescription.value
        : this.ruleDescription,
    ruleImage: ruleImage.present ? ruleImage.value : this.ruleImage,
    ruleLink: ruleLink.present ? ruleLink.value : this.ruleLink,
    ruleContent: ruleContent.present ? ruleContent.value : this.ruleContent,
    contentWhitelist: contentWhitelist.present
        ? contentWhitelist.value
        : this.contentWhitelist,
    contentBlacklist: contentBlacklist.present
        ? contentBlacklist.value
        : this.contentBlacklist,
    shouldOverrideUrlLoading: shouldOverrideUrlLoading.present
        ? shouldOverrideUrlLoading.value
        : this.shouldOverrideUrlLoading,
    style: style.present ? style.value : this.style,
    startStyle: startStyle.present ? startStyle.value : this.startStyle,
    startHtml: startHtml.present ? startHtml.value : this.startHtml,
    startJs: startJs.present ? startJs.value : this.startJs,
    preloadJs: preloadJs.present ? preloadJs.value : this.preloadJs,
    searchUrl: searchUrl.present ? searchUrl.value : this.searchUrl,
    nextContentUrl: nextContentUrl.present
        ? nextContentUrl.value
        : this.nextContentUrl,
    type: type ?? this.type,
    cacheFirst: cacheFirst ?? this.cacheFirst,
    enableJs: enableJs ?? this.enableJs,
    loadWithBaseUrl: loadWithBaseUrl ?? this.loadWithBaseUrl,
    injectJs: injectJs.present ? injectJs.value : this.injectJs,
    lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
    customOrder: customOrder ?? this.customOrder,
    preload: preload ?? this.preload,
    enableReadRecord: enableReadRecord ?? this.enableReadRecord,
    showWebLog: showWebLog ?? this.showWebLog,
  );
  RssSource copyWithCompanion(RssSourcesCompanion data) {
    return RssSource(
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
      sourceName: data.sourceName.present
          ? data.sourceName.value
          : this.sourceName,
      sourceIcon: data.sourceIcon.present
          ? data.sourceIcon.value
          : this.sourceIcon,
      sourceGroup: data.sourceGroup.present
          ? data.sourceGroup.value
          : this.sourceGroup,
      sourceComment: data.sourceComment.present
          ? data.sourceComment.value
          : this.sourceComment,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      variableComment: data.variableComment.present
          ? data.variableComment.value
          : this.variableComment,
      jsLib: data.jsLib.present ? data.jsLib.value : this.jsLib,
      enabledCookieJar: data.enabledCookieJar.present
          ? data.enabledCookieJar.value
          : this.enabledCookieJar,
      concurrentRate: data.concurrentRate.present
          ? data.concurrentRate.value
          : this.concurrentRate,
      header: data.header.present ? data.header.value : this.header,
      loginUrl: data.loginUrl.present ? data.loginUrl.value : this.loginUrl,
      loginUi: data.loginUi.present ? data.loginUi.value : this.loginUi,
      loginCheckJs: data.loginCheckJs.present
          ? data.loginCheckJs.value
          : this.loginCheckJs,
      coverDecodeJs: data.coverDecodeJs.present
          ? data.coverDecodeJs.value
          : this.coverDecodeJs,
      sortUrl: data.sortUrl.present ? data.sortUrl.value : this.sortUrl,
      singleUrl: data.singleUrl.present ? data.singleUrl.value : this.singleUrl,
      articleStyle: data.articleStyle.present
          ? data.articleStyle.value
          : this.articleStyle,
      ruleArticles: data.ruleArticles.present
          ? data.ruleArticles.value
          : this.ruleArticles,
      ruleNextPage: data.ruleNextPage.present
          ? data.ruleNextPage.value
          : this.ruleNextPage,
      ruleTitle: data.ruleTitle.present ? data.ruleTitle.value : this.ruleTitle,
      rulePubDate: data.rulePubDate.present
          ? data.rulePubDate.value
          : this.rulePubDate,
      ruleDescription: data.ruleDescription.present
          ? data.ruleDescription.value
          : this.ruleDescription,
      ruleImage: data.ruleImage.present ? data.ruleImage.value : this.ruleImage,
      ruleLink: data.ruleLink.present ? data.ruleLink.value : this.ruleLink,
      ruleContent: data.ruleContent.present
          ? data.ruleContent.value
          : this.ruleContent,
      contentWhitelist: data.contentWhitelist.present
          ? data.contentWhitelist.value
          : this.contentWhitelist,
      contentBlacklist: data.contentBlacklist.present
          ? data.contentBlacklist.value
          : this.contentBlacklist,
      shouldOverrideUrlLoading: data.shouldOverrideUrlLoading.present
          ? data.shouldOverrideUrlLoading.value
          : this.shouldOverrideUrlLoading,
      style: data.style.present ? data.style.value : this.style,
      startStyle: data.startStyle.present
          ? data.startStyle.value
          : this.startStyle,
      startHtml: data.startHtml.present ? data.startHtml.value : this.startHtml,
      startJs: data.startJs.present ? data.startJs.value : this.startJs,
      preloadJs: data.preloadJs.present ? data.preloadJs.value : this.preloadJs,
      searchUrl: data.searchUrl.present ? data.searchUrl.value : this.searchUrl,
      nextContentUrl: data.nextContentUrl.present
          ? data.nextContentUrl.value
          : this.nextContentUrl,
      type: data.type.present ? data.type.value : this.type,
      cacheFirst: data.cacheFirst.present
          ? data.cacheFirst.value
          : this.cacheFirst,
      enableJs: data.enableJs.present ? data.enableJs.value : this.enableJs,
      loadWithBaseUrl: data.loadWithBaseUrl.present
          ? data.loadWithBaseUrl.value
          : this.loadWithBaseUrl,
      injectJs: data.injectJs.present ? data.injectJs.value : this.injectJs,
      lastUpdateTime: data.lastUpdateTime.present
          ? data.lastUpdateTime.value
          : this.lastUpdateTime,
      customOrder: data.customOrder.present
          ? data.customOrder.value
          : this.customOrder,
      preload: data.preload.present ? data.preload.value : this.preload,
      enableReadRecord: data.enableReadRecord.present
          ? data.enableReadRecord.value
          : this.enableReadRecord,
      showWebLog: data.showWebLog.present
          ? data.showWebLog.value
          : this.showWebLog,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RssSource(')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('sourceName: $sourceName, ')
          ..write('sourceIcon: $sourceIcon, ')
          ..write('sourceGroup: $sourceGroup, ')
          ..write('sourceComment: $sourceComment, ')
          ..write('enabled: $enabled, ')
          ..write('variableComment: $variableComment, ')
          ..write('jsLib: $jsLib, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('header: $header, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('loginUi: $loginUi, ')
          ..write('loginCheckJs: $loginCheckJs, ')
          ..write('coverDecodeJs: $coverDecodeJs, ')
          ..write('sortUrl: $sortUrl, ')
          ..write('singleUrl: $singleUrl, ')
          ..write('articleStyle: $articleStyle, ')
          ..write('ruleArticles: $ruleArticles, ')
          ..write('ruleNextPage: $ruleNextPage, ')
          ..write('ruleTitle: $ruleTitle, ')
          ..write('rulePubDate: $rulePubDate, ')
          ..write('ruleDescription: $ruleDescription, ')
          ..write('ruleImage: $ruleImage, ')
          ..write('ruleLink: $ruleLink, ')
          ..write('ruleContent: $ruleContent, ')
          ..write('contentWhitelist: $contentWhitelist, ')
          ..write('contentBlacklist: $contentBlacklist, ')
          ..write('shouldOverrideUrlLoading: $shouldOverrideUrlLoading, ')
          ..write('style: $style, ')
          ..write('startStyle: $startStyle, ')
          ..write('startHtml: $startHtml, ')
          ..write('startJs: $startJs, ')
          ..write('preloadJs: $preloadJs, ')
          ..write('searchUrl: $searchUrl, ')
          ..write('nextContentUrl: $nextContentUrl, ')
          ..write('type: $type, ')
          ..write('cacheFirst: $cacheFirst, ')
          ..write('enableJs: $enableJs, ')
          ..write('loadWithBaseUrl: $loadWithBaseUrl, ')
          ..write('injectJs: $injectJs, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('customOrder: $customOrder, ')
          ..write('preload: $preload, ')
          ..write('enableReadRecord: $enableReadRecord, ')
          ..write('showWebLog: $showWebLog')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    sourceUrl,
    sourceName,
    sourceIcon,
    sourceGroup,
    sourceComment,
    enabled,
    variableComment,
    jsLib,
    enabledCookieJar,
    concurrentRate,
    header,
    loginUrl,
    loginUi,
    loginCheckJs,
    coverDecodeJs,
    sortUrl,
    singleUrl,
    articleStyle,
    ruleArticles,
    ruleNextPage,
    ruleTitle,
    rulePubDate,
    ruleDescription,
    ruleImage,
    ruleLink,
    ruleContent,
    contentWhitelist,
    contentBlacklist,
    shouldOverrideUrlLoading,
    style,
    startStyle,
    startHtml,
    startJs,
    preloadJs,
    searchUrl,
    nextContentUrl,
    type,
    cacheFirst,
    enableJs,
    loadWithBaseUrl,
    injectJs,
    lastUpdateTime,
    customOrder,
    preload,
    enableReadRecord,
    showWebLog,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RssSource &&
          other.sourceUrl == this.sourceUrl &&
          other.sourceName == this.sourceName &&
          other.sourceIcon == this.sourceIcon &&
          other.sourceGroup == this.sourceGroup &&
          other.sourceComment == this.sourceComment &&
          other.enabled == this.enabled &&
          other.variableComment == this.variableComment &&
          other.jsLib == this.jsLib &&
          other.enabledCookieJar == this.enabledCookieJar &&
          other.concurrentRate == this.concurrentRate &&
          other.header == this.header &&
          other.loginUrl == this.loginUrl &&
          other.loginUi == this.loginUi &&
          other.loginCheckJs == this.loginCheckJs &&
          other.coverDecodeJs == this.coverDecodeJs &&
          other.sortUrl == this.sortUrl &&
          other.singleUrl == this.singleUrl &&
          other.articleStyle == this.articleStyle &&
          other.ruleArticles == this.ruleArticles &&
          other.ruleNextPage == this.ruleNextPage &&
          other.ruleTitle == this.ruleTitle &&
          other.rulePubDate == this.rulePubDate &&
          other.ruleDescription == this.ruleDescription &&
          other.ruleImage == this.ruleImage &&
          other.ruleLink == this.ruleLink &&
          other.ruleContent == this.ruleContent &&
          other.contentWhitelist == this.contentWhitelist &&
          other.contentBlacklist == this.contentBlacklist &&
          other.shouldOverrideUrlLoading == this.shouldOverrideUrlLoading &&
          other.style == this.style &&
          other.startStyle == this.startStyle &&
          other.startHtml == this.startHtml &&
          other.startJs == this.startJs &&
          other.preloadJs == this.preloadJs &&
          other.searchUrl == this.searchUrl &&
          other.nextContentUrl == this.nextContentUrl &&
          other.type == this.type &&
          other.cacheFirst == this.cacheFirst &&
          other.enableJs == this.enableJs &&
          other.loadWithBaseUrl == this.loadWithBaseUrl &&
          other.injectJs == this.injectJs &&
          other.lastUpdateTime == this.lastUpdateTime &&
          other.customOrder == this.customOrder &&
          other.preload == this.preload &&
          other.enableReadRecord == this.enableReadRecord &&
          other.showWebLog == this.showWebLog);
}

class RssSourcesCompanion extends UpdateCompanion<RssSource> {
  final Value<String> sourceUrl;
  final Value<String> sourceName;
  final Value<String> sourceIcon;
  final Value<String?> sourceGroup;
  final Value<String?> sourceComment;
  final Value<int> enabled;
  final Value<String?> variableComment;
  final Value<String?> jsLib;
  final Value<int?> enabledCookieJar;
  final Value<String?> concurrentRate;
  final Value<String?> header;
  final Value<String?> loginUrl;
  final Value<String?> loginUi;
  final Value<String?> loginCheckJs;
  final Value<String?> coverDecodeJs;
  final Value<String?> sortUrl;
  final Value<int> singleUrl;
  final Value<int> articleStyle;
  final Value<String?> ruleArticles;
  final Value<String?> ruleNextPage;
  final Value<String?> ruleTitle;
  final Value<String?> rulePubDate;
  final Value<String?> ruleDescription;
  final Value<String?> ruleImage;
  final Value<String?> ruleLink;
  final Value<String?> ruleContent;
  final Value<String?> contentWhitelist;
  final Value<String?> contentBlacklist;
  final Value<String?> shouldOverrideUrlLoading;
  final Value<String?> style;
  final Value<String?> startStyle;
  final Value<String?> startHtml;
  final Value<String?> startJs;
  final Value<String?> preloadJs;
  final Value<String?> searchUrl;
  final Value<String?> nextContentUrl;
  final Value<int> type;
  final Value<int> cacheFirst;
  final Value<int> enableJs;
  final Value<int> loadWithBaseUrl;
  final Value<String?> injectJs;
  final Value<int> lastUpdateTime;
  final Value<int> customOrder;
  final Value<int> preload;
  final Value<int> enableReadRecord;
  final Value<int> showWebLog;
  final Value<int> rowid;
  const RssSourcesCompanion({
    this.sourceUrl = const Value.absent(),
    this.sourceName = const Value.absent(),
    this.sourceIcon = const Value.absent(),
    this.sourceGroup = const Value.absent(),
    this.sourceComment = const Value.absent(),
    this.enabled = const Value.absent(),
    this.variableComment = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.header = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.loginUi = const Value.absent(),
    this.loginCheckJs = const Value.absent(),
    this.coverDecodeJs = const Value.absent(),
    this.sortUrl = const Value.absent(),
    this.singleUrl = const Value.absent(),
    this.articleStyle = const Value.absent(),
    this.ruleArticles = const Value.absent(),
    this.ruleNextPage = const Value.absent(),
    this.ruleTitle = const Value.absent(),
    this.rulePubDate = const Value.absent(),
    this.ruleDescription = const Value.absent(),
    this.ruleImage = const Value.absent(),
    this.ruleLink = const Value.absent(),
    this.ruleContent = const Value.absent(),
    this.contentWhitelist = const Value.absent(),
    this.contentBlacklist = const Value.absent(),
    this.shouldOverrideUrlLoading = const Value.absent(),
    this.style = const Value.absent(),
    this.startStyle = const Value.absent(),
    this.startHtml = const Value.absent(),
    this.startJs = const Value.absent(),
    this.preloadJs = const Value.absent(),
    this.searchUrl = const Value.absent(),
    this.nextContentUrl = const Value.absent(),
    this.type = const Value.absent(),
    this.cacheFirst = const Value.absent(),
    this.enableJs = const Value.absent(),
    this.loadWithBaseUrl = const Value.absent(),
    this.injectJs = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.preload = const Value.absent(),
    this.enableReadRecord = const Value.absent(),
    this.showWebLog = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RssSourcesCompanion.insert({
    required String sourceUrl,
    required String sourceName,
    required String sourceIcon,
    this.sourceGroup = const Value.absent(),
    this.sourceComment = const Value.absent(),
    required int enabled,
    this.variableComment = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.header = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.loginUi = const Value.absent(),
    this.loginCheckJs = const Value.absent(),
    this.coverDecodeJs = const Value.absent(),
    this.sortUrl = const Value.absent(),
    required int singleUrl,
    this.articleStyle = const Value.absent(),
    this.ruleArticles = const Value.absent(),
    this.ruleNextPage = const Value.absent(),
    this.ruleTitle = const Value.absent(),
    this.rulePubDate = const Value.absent(),
    this.ruleDescription = const Value.absent(),
    this.ruleImage = const Value.absent(),
    this.ruleLink = const Value.absent(),
    this.ruleContent = const Value.absent(),
    this.contentWhitelist = const Value.absent(),
    this.contentBlacklist = const Value.absent(),
    this.shouldOverrideUrlLoading = const Value.absent(),
    this.style = const Value.absent(),
    this.startStyle = const Value.absent(),
    this.startHtml = const Value.absent(),
    this.startJs = const Value.absent(),
    this.preloadJs = const Value.absent(),
    this.searchUrl = const Value.absent(),
    this.nextContentUrl = const Value.absent(),
    this.type = const Value.absent(),
    this.cacheFirst = const Value.absent(),
    this.enableJs = const Value.absent(),
    this.loadWithBaseUrl = const Value.absent(),
    this.injectJs = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.preload = const Value.absent(),
    this.enableReadRecord = const Value.absent(),
    this.showWebLog = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sourceUrl = Value(sourceUrl),
       sourceName = Value(sourceName),
       sourceIcon = Value(sourceIcon),
       enabled = Value(enabled),
       singleUrl = Value(singleUrl);
  static Insertable<RssSource> custom({
    Expression<String>? sourceUrl,
    Expression<String>? sourceName,
    Expression<String>? sourceIcon,
    Expression<String>? sourceGroup,
    Expression<String>? sourceComment,
    Expression<int>? enabled,
    Expression<String>? variableComment,
    Expression<String>? jsLib,
    Expression<int>? enabledCookieJar,
    Expression<String>? concurrentRate,
    Expression<String>? header,
    Expression<String>? loginUrl,
    Expression<String>? loginUi,
    Expression<String>? loginCheckJs,
    Expression<String>? coverDecodeJs,
    Expression<String>? sortUrl,
    Expression<int>? singleUrl,
    Expression<int>? articleStyle,
    Expression<String>? ruleArticles,
    Expression<String>? ruleNextPage,
    Expression<String>? ruleTitle,
    Expression<String>? rulePubDate,
    Expression<String>? ruleDescription,
    Expression<String>? ruleImage,
    Expression<String>? ruleLink,
    Expression<String>? ruleContent,
    Expression<String>? contentWhitelist,
    Expression<String>? contentBlacklist,
    Expression<String>? shouldOverrideUrlLoading,
    Expression<String>? style,
    Expression<String>? startStyle,
    Expression<String>? startHtml,
    Expression<String>? startJs,
    Expression<String>? preloadJs,
    Expression<String>? searchUrl,
    Expression<String>? nextContentUrl,
    Expression<int>? type,
    Expression<int>? cacheFirst,
    Expression<int>? enableJs,
    Expression<int>? loadWithBaseUrl,
    Expression<String>? injectJs,
    Expression<int>? lastUpdateTime,
    Expression<int>? customOrder,
    Expression<int>? preload,
    Expression<int>? enableReadRecord,
    Expression<int>? showWebLog,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceUrl != null) 'source_url': sourceUrl,
      if (sourceName != null) 'source_name': sourceName,
      if (sourceIcon != null) 'source_icon': sourceIcon,
      if (sourceGroup != null) 'source_group': sourceGroup,
      if (sourceComment != null) 'source_comment': sourceComment,
      if (enabled != null) 'enabled': enabled,
      if (variableComment != null) 'variable_comment': variableComment,
      if (jsLib != null) 'js_lib': jsLib,
      if (enabledCookieJar != null) 'enabled_cookie_jar': enabledCookieJar,
      if (concurrentRate != null) 'concurrent_rate': concurrentRate,
      if (header != null) 'header': header,
      if (loginUrl != null) 'login_url': loginUrl,
      if (loginUi != null) 'login_ui': loginUi,
      if (loginCheckJs != null) 'login_check_js': loginCheckJs,
      if (coverDecodeJs != null) 'cover_decode_js': coverDecodeJs,
      if (sortUrl != null) 'sort_url': sortUrl,
      if (singleUrl != null) 'single_url': singleUrl,
      if (articleStyle != null) 'article_style': articleStyle,
      if (ruleArticles != null) 'rule_articles': ruleArticles,
      if (ruleNextPage != null) 'rule_next_page': ruleNextPage,
      if (ruleTitle != null) 'rule_title': ruleTitle,
      if (rulePubDate != null) 'rule_pub_date': rulePubDate,
      if (ruleDescription != null) 'rule_description': ruleDescription,
      if (ruleImage != null) 'rule_image': ruleImage,
      if (ruleLink != null) 'rule_link': ruleLink,
      if (ruleContent != null) 'rule_content': ruleContent,
      if (contentWhitelist != null) 'content_whitelist': contentWhitelist,
      if (contentBlacklist != null) 'content_blacklist': contentBlacklist,
      if (shouldOverrideUrlLoading != null)
        'should_override_url_loading': shouldOverrideUrlLoading,
      if (style != null) 'style': style,
      if (startStyle != null) 'start_style': startStyle,
      if (startHtml != null) 'start_html': startHtml,
      if (startJs != null) 'start_js': startJs,
      if (preloadJs != null) 'preload_js': preloadJs,
      if (searchUrl != null) 'search_url': searchUrl,
      if (nextContentUrl != null) 'next_content_url': nextContentUrl,
      if (type != null) 'type': type,
      if (cacheFirst != null) 'cache_first': cacheFirst,
      if (enableJs != null) 'enable_js': enableJs,
      if (loadWithBaseUrl != null) 'load_with_base_url': loadWithBaseUrl,
      if (injectJs != null) 'inject_js': injectJs,
      if (lastUpdateTime != null) 'last_update_time': lastUpdateTime,
      if (customOrder != null) 'custom_order': customOrder,
      if (preload != null) 'preload': preload,
      if (enableReadRecord != null) 'enable_read_record': enableReadRecord,
      if (showWebLog != null) 'show_web_log': showWebLog,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RssSourcesCompanion copyWith({
    Value<String>? sourceUrl,
    Value<String>? sourceName,
    Value<String>? sourceIcon,
    Value<String?>? sourceGroup,
    Value<String?>? sourceComment,
    Value<int>? enabled,
    Value<String?>? variableComment,
    Value<String?>? jsLib,
    Value<int?>? enabledCookieJar,
    Value<String?>? concurrentRate,
    Value<String?>? header,
    Value<String?>? loginUrl,
    Value<String?>? loginUi,
    Value<String?>? loginCheckJs,
    Value<String?>? coverDecodeJs,
    Value<String?>? sortUrl,
    Value<int>? singleUrl,
    Value<int>? articleStyle,
    Value<String?>? ruleArticles,
    Value<String?>? ruleNextPage,
    Value<String?>? ruleTitle,
    Value<String?>? rulePubDate,
    Value<String?>? ruleDescription,
    Value<String?>? ruleImage,
    Value<String?>? ruleLink,
    Value<String?>? ruleContent,
    Value<String?>? contentWhitelist,
    Value<String?>? contentBlacklist,
    Value<String?>? shouldOverrideUrlLoading,
    Value<String?>? style,
    Value<String?>? startStyle,
    Value<String?>? startHtml,
    Value<String?>? startJs,
    Value<String?>? preloadJs,
    Value<String?>? searchUrl,
    Value<String?>? nextContentUrl,
    Value<int>? type,
    Value<int>? cacheFirst,
    Value<int>? enableJs,
    Value<int>? loadWithBaseUrl,
    Value<String?>? injectJs,
    Value<int>? lastUpdateTime,
    Value<int>? customOrder,
    Value<int>? preload,
    Value<int>? enableReadRecord,
    Value<int>? showWebLog,
    Value<int>? rowid,
  }) {
    return RssSourcesCompanion(
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceName: sourceName ?? this.sourceName,
      sourceIcon: sourceIcon ?? this.sourceIcon,
      sourceGroup: sourceGroup ?? this.sourceGroup,
      sourceComment: sourceComment ?? this.sourceComment,
      enabled: enabled ?? this.enabled,
      variableComment: variableComment ?? this.variableComment,
      jsLib: jsLib ?? this.jsLib,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      header: header ?? this.header,
      loginUrl: loginUrl ?? this.loginUrl,
      loginUi: loginUi ?? this.loginUi,
      loginCheckJs: loginCheckJs ?? this.loginCheckJs,
      coverDecodeJs: coverDecodeJs ?? this.coverDecodeJs,
      sortUrl: sortUrl ?? this.sortUrl,
      singleUrl: singleUrl ?? this.singleUrl,
      articleStyle: articleStyle ?? this.articleStyle,
      ruleArticles: ruleArticles ?? this.ruleArticles,
      ruleNextPage: ruleNextPage ?? this.ruleNextPage,
      ruleTitle: ruleTitle ?? this.ruleTitle,
      rulePubDate: rulePubDate ?? this.rulePubDate,
      ruleDescription: ruleDescription ?? this.ruleDescription,
      ruleImage: ruleImage ?? this.ruleImage,
      ruleLink: ruleLink ?? this.ruleLink,
      ruleContent: ruleContent ?? this.ruleContent,
      contentWhitelist: contentWhitelist ?? this.contentWhitelist,
      contentBlacklist: contentBlacklist ?? this.contentBlacklist,
      shouldOverrideUrlLoading:
          shouldOverrideUrlLoading ?? this.shouldOverrideUrlLoading,
      style: style ?? this.style,
      startStyle: startStyle ?? this.startStyle,
      startHtml: startHtml ?? this.startHtml,
      startJs: startJs ?? this.startJs,
      preloadJs: preloadJs ?? this.preloadJs,
      searchUrl: searchUrl ?? this.searchUrl,
      nextContentUrl: nextContentUrl ?? this.nextContentUrl,
      type: type ?? this.type,
      cacheFirst: cacheFirst ?? this.cacheFirst,
      enableJs: enableJs ?? this.enableJs,
      loadWithBaseUrl: loadWithBaseUrl ?? this.loadWithBaseUrl,
      injectJs: injectJs ?? this.injectJs,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      customOrder: customOrder ?? this.customOrder,
      preload: preload ?? this.preload,
      enableReadRecord: enableReadRecord ?? this.enableReadRecord,
      showWebLog: showWebLog ?? this.showWebLog,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    if (sourceName.present) {
      map['source_name'] = Variable<String>(sourceName.value);
    }
    if (sourceIcon.present) {
      map['source_icon'] = Variable<String>(sourceIcon.value);
    }
    if (sourceGroup.present) {
      map['source_group'] = Variable<String>(sourceGroup.value);
    }
    if (sourceComment.present) {
      map['source_comment'] = Variable<String>(sourceComment.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<int>(enabled.value);
    }
    if (variableComment.present) {
      map['variable_comment'] = Variable<String>(variableComment.value);
    }
    if (jsLib.present) {
      map['js_lib'] = Variable<String>(jsLib.value);
    }
    if (enabledCookieJar.present) {
      map['enabled_cookie_jar'] = Variable<int>(enabledCookieJar.value);
    }
    if (concurrentRate.present) {
      map['concurrent_rate'] = Variable<String>(concurrentRate.value);
    }
    if (header.present) {
      map['header'] = Variable<String>(header.value);
    }
    if (loginUrl.present) {
      map['login_url'] = Variable<String>(loginUrl.value);
    }
    if (loginUi.present) {
      map['login_ui'] = Variable<String>(loginUi.value);
    }
    if (loginCheckJs.present) {
      map['login_check_js'] = Variable<String>(loginCheckJs.value);
    }
    if (coverDecodeJs.present) {
      map['cover_decode_js'] = Variable<String>(coverDecodeJs.value);
    }
    if (sortUrl.present) {
      map['sort_url'] = Variable<String>(sortUrl.value);
    }
    if (singleUrl.present) {
      map['single_url'] = Variable<int>(singleUrl.value);
    }
    if (articleStyle.present) {
      map['article_style'] = Variable<int>(articleStyle.value);
    }
    if (ruleArticles.present) {
      map['rule_articles'] = Variable<String>(ruleArticles.value);
    }
    if (ruleNextPage.present) {
      map['rule_next_page'] = Variable<String>(ruleNextPage.value);
    }
    if (ruleTitle.present) {
      map['rule_title'] = Variable<String>(ruleTitle.value);
    }
    if (rulePubDate.present) {
      map['rule_pub_date'] = Variable<String>(rulePubDate.value);
    }
    if (ruleDescription.present) {
      map['rule_description'] = Variable<String>(ruleDescription.value);
    }
    if (ruleImage.present) {
      map['rule_image'] = Variable<String>(ruleImage.value);
    }
    if (ruleLink.present) {
      map['rule_link'] = Variable<String>(ruleLink.value);
    }
    if (ruleContent.present) {
      map['rule_content'] = Variable<String>(ruleContent.value);
    }
    if (contentWhitelist.present) {
      map['content_whitelist'] = Variable<String>(contentWhitelist.value);
    }
    if (contentBlacklist.present) {
      map['content_blacklist'] = Variable<String>(contentBlacklist.value);
    }
    if (shouldOverrideUrlLoading.present) {
      map['should_override_url_loading'] = Variable<String>(
        shouldOverrideUrlLoading.value,
      );
    }
    if (style.present) {
      map['style'] = Variable<String>(style.value);
    }
    if (startStyle.present) {
      map['start_style'] = Variable<String>(startStyle.value);
    }
    if (startHtml.present) {
      map['start_html'] = Variable<String>(startHtml.value);
    }
    if (startJs.present) {
      map['start_js'] = Variable<String>(startJs.value);
    }
    if (preloadJs.present) {
      map['preload_js'] = Variable<String>(preloadJs.value);
    }
    if (searchUrl.present) {
      map['search_url'] = Variable<String>(searchUrl.value);
    }
    if (nextContentUrl.present) {
      map['next_content_url'] = Variable<String>(nextContentUrl.value);
    }
    if (type.present) {
      map['type'] = Variable<int>(type.value);
    }
    if (cacheFirst.present) {
      map['cache_first'] = Variable<int>(cacheFirst.value);
    }
    if (enableJs.present) {
      map['enable_js'] = Variable<int>(enableJs.value);
    }
    if (loadWithBaseUrl.present) {
      map['load_with_base_url'] = Variable<int>(loadWithBaseUrl.value);
    }
    if (injectJs.present) {
      map['inject_js'] = Variable<String>(injectJs.value);
    }
    if (lastUpdateTime.present) {
      map['last_update_time'] = Variable<int>(lastUpdateTime.value);
    }
    if (customOrder.present) {
      map['custom_order'] = Variable<int>(customOrder.value);
    }
    if (preload.present) {
      map['preload'] = Variable<int>(preload.value);
    }
    if (enableReadRecord.present) {
      map['enable_read_record'] = Variable<int>(enableReadRecord.value);
    }
    if (showWebLog.present) {
      map['show_web_log'] = Variable<int>(showWebLog.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RssSourcesCompanion(')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('sourceName: $sourceName, ')
          ..write('sourceIcon: $sourceIcon, ')
          ..write('sourceGroup: $sourceGroup, ')
          ..write('sourceComment: $sourceComment, ')
          ..write('enabled: $enabled, ')
          ..write('variableComment: $variableComment, ')
          ..write('jsLib: $jsLib, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('header: $header, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('loginUi: $loginUi, ')
          ..write('loginCheckJs: $loginCheckJs, ')
          ..write('coverDecodeJs: $coverDecodeJs, ')
          ..write('sortUrl: $sortUrl, ')
          ..write('singleUrl: $singleUrl, ')
          ..write('articleStyle: $articleStyle, ')
          ..write('ruleArticles: $ruleArticles, ')
          ..write('ruleNextPage: $ruleNextPage, ')
          ..write('ruleTitle: $ruleTitle, ')
          ..write('rulePubDate: $rulePubDate, ')
          ..write('ruleDescription: $ruleDescription, ')
          ..write('ruleImage: $ruleImage, ')
          ..write('ruleLink: $ruleLink, ')
          ..write('ruleContent: $ruleContent, ')
          ..write('contentWhitelist: $contentWhitelist, ')
          ..write('contentBlacklist: $contentBlacklist, ')
          ..write('shouldOverrideUrlLoading: $shouldOverrideUrlLoading, ')
          ..write('style: $style, ')
          ..write('startStyle: $startStyle, ')
          ..write('startHtml: $startHtml, ')
          ..write('startJs: $startJs, ')
          ..write('preloadJs: $preloadJs, ')
          ..write('searchUrl: $searchUrl, ')
          ..write('nextContentUrl: $nextContentUrl, ')
          ..write('type: $type, ')
          ..write('cacheFirst: $cacheFirst, ')
          ..write('enableJs: $enableJs, ')
          ..write('loadWithBaseUrl: $loadWithBaseUrl, ')
          ..write('injectJs: $injectJs, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('customOrder: $customOrder, ')
          ..write('preload: $preload, ')
          ..write('enableReadRecord: $enableReadRecord, ')
          ..write('showWebLog: $showWebLog, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BookmarksTable extends Bookmarks
    with TableInfo<$BookmarksTable, Bookmark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookmarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _timeMeta = const VerificationMeta('time');
  @override
  late final GeneratedColumn<int> time = GeneratedColumn<int>(
    'time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bookNameMeta = const VerificationMeta(
    'bookName',
  );
  @override
  late final GeneratedColumn<String> bookName = GeneratedColumn<String>(
    'book_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookAuthorMeta = const VerificationMeta(
    'bookAuthor',
  );
  @override
  late final GeneratedColumn<String> bookAuthor = GeneratedColumn<String>(
    'book_author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chapterIndexMeta = const VerificationMeta(
    'chapterIndex',
  );
  @override
  late final GeneratedColumn<int> chapterIndex = GeneratedColumn<int>(
    'chapter_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chapterPosMeta = const VerificationMeta(
    'chapterPos',
  );
  @override
  late final GeneratedColumn<int> chapterPos = GeneratedColumn<int>(
    'chapter_pos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chapterNameMeta = const VerificationMeta(
    'chapterName',
  );
  @override
  late final GeneratedColumn<String> chapterName = GeneratedColumn<String>(
    'chapter_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookTextMeta = const VerificationMeta(
    'bookText',
  );
  @override
  late final GeneratedColumn<String> bookText = GeneratedColumn<String>(
    'book_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    time,
    bookName,
    bookAuthor,
    chapterIndex,
    chapterPos,
    chapterName,
    bookText,
    content,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bookmarks';
  @override
  VerificationContext validateIntegrity(
    Insertable<Bookmark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('time')) {
      context.handle(
        _timeMeta,
        time.isAcceptableOrUnknown(data['time']!, _timeMeta),
      );
    }
    if (data.containsKey('book_name')) {
      context.handle(
        _bookNameMeta,
        bookName.isAcceptableOrUnknown(data['book_name']!, _bookNameMeta),
      );
    } else if (isInserting) {
      context.missing(_bookNameMeta);
    }
    if (data.containsKey('book_author')) {
      context.handle(
        _bookAuthorMeta,
        bookAuthor.isAcceptableOrUnknown(data['book_author']!, _bookAuthorMeta),
      );
    } else if (isInserting) {
      context.missing(_bookAuthorMeta);
    }
    if (data.containsKey('chapter_index')) {
      context.handle(
        _chapterIndexMeta,
        chapterIndex.isAcceptableOrUnknown(
          data['chapter_index']!,
          _chapterIndexMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_chapterIndexMeta);
    }
    if (data.containsKey('chapter_pos')) {
      context.handle(
        _chapterPosMeta,
        chapterPos.isAcceptableOrUnknown(data['chapter_pos']!, _chapterPosMeta),
      );
    } else if (isInserting) {
      context.missing(_chapterPosMeta);
    }
    if (data.containsKey('chapter_name')) {
      context.handle(
        _chapterNameMeta,
        chapterName.isAcceptableOrUnknown(
          data['chapter_name']!,
          _chapterNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_chapterNameMeta);
    }
    if (data.containsKey('book_text')) {
      context.handle(
        _bookTextMeta,
        bookText.isAcceptableOrUnknown(data['book_text']!, _bookTextMeta),
      );
    } else if (isInserting) {
      context.missing(_bookTextMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {time};
  @override
  Bookmark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Bookmark(
      time: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time'],
      )!,
      bookName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_name'],
      )!,
      bookAuthor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_author'],
      )!,
      chapterIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter_index'],
      )!,
      chapterPos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter_pos'],
      )!,
      chapterName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_name'],
      )!,
      bookText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_text'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
    );
  }

  @override
  $BookmarksTable createAlias(String alias) {
    return $BookmarksTable(attachedDatabase, alias);
  }
}

class Bookmark extends DataClass implements Insertable<Bookmark> {
  final int time;
  final String bookName;
  final String bookAuthor;
  final int chapterIndex;
  final int chapterPos;
  final String chapterName;
  final String bookText;
  final String content;
  const Bookmark({
    required this.time,
    required this.bookName,
    required this.bookAuthor,
    required this.chapterIndex,
    required this.chapterPos,
    required this.chapterName,
    required this.bookText,
    required this.content,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['time'] = Variable<int>(time);
    map['book_name'] = Variable<String>(bookName);
    map['book_author'] = Variable<String>(bookAuthor);
    map['chapter_index'] = Variable<int>(chapterIndex);
    map['chapter_pos'] = Variable<int>(chapterPos);
    map['chapter_name'] = Variable<String>(chapterName);
    map['book_text'] = Variable<String>(bookText);
    map['content'] = Variable<String>(content);
    return map;
  }

  BookmarksCompanion toCompanion(bool nullToAbsent) {
    return BookmarksCompanion(
      time: Value(time),
      bookName: Value(bookName),
      bookAuthor: Value(bookAuthor),
      chapterIndex: Value(chapterIndex),
      chapterPos: Value(chapterPos),
      chapterName: Value(chapterName),
      bookText: Value(bookText),
      content: Value(content),
    );
  }

  factory Bookmark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Bookmark(
      time: serializer.fromJson<int>(json['time']),
      bookName: serializer.fromJson<String>(json['bookName']),
      bookAuthor: serializer.fromJson<String>(json['bookAuthor']),
      chapterIndex: serializer.fromJson<int>(json['chapterIndex']),
      chapterPos: serializer.fromJson<int>(json['chapterPos']),
      chapterName: serializer.fromJson<String>(json['chapterName']),
      bookText: serializer.fromJson<String>(json['bookText']),
      content: serializer.fromJson<String>(json['content']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'time': serializer.toJson<int>(time),
      'bookName': serializer.toJson<String>(bookName),
      'bookAuthor': serializer.toJson<String>(bookAuthor),
      'chapterIndex': serializer.toJson<int>(chapterIndex),
      'chapterPos': serializer.toJson<int>(chapterPos),
      'chapterName': serializer.toJson<String>(chapterName),
      'bookText': serializer.toJson<String>(bookText),
      'content': serializer.toJson<String>(content),
    };
  }

  Bookmark copyWith({
    int? time,
    String? bookName,
    String? bookAuthor,
    int? chapterIndex,
    int? chapterPos,
    String? chapterName,
    String? bookText,
    String? content,
  }) => Bookmark(
    time: time ?? this.time,
    bookName: bookName ?? this.bookName,
    bookAuthor: bookAuthor ?? this.bookAuthor,
    chapterIndex: chapterIndex ?? this.chapterIndex,
    chapterPos: chapterPos ?? this.chapterPos,
    chapterName: chapterName ?? this.chapterName,
    bookText: bookText ?? this.bookText,
    content: content ?? this.content,
  );
  Bookmark copyWithCompanion(BookmarksCompanion data) {
    return Bookmark(
      time: data.time.present ? data.time.value : this.time,
      bookName: data.bookName.present ? data.bookName.value : this.bookName,
      bookAuthor: data.bookAuthor.present
          ? data.bookAuthor.value
          : this.bookAuthor,
      chapterIndex: data.chapterIndex.present
          ? data.chapterIndex.value
          : this.chapterIndex,
      chapterPos: data.chapterPos.present
          ? data.chapterPos.value
          : this.chapterPos,
      chapterName: data.chapterName.present
          ? data.chapterName.value
          : this.chapterName,
      bookText: data.bookText.present ? data.bookText.value : this.bookText,
      content: data.content.present ? data.content.value : this.content,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Bookmark(')
          ..write('time: $time, ')
          ..write('bookName: $bookName, ')
          ..write('bookAuthor: $bookAuthor, ')
          ..write('chapterIndex: $chapterIndex, ')
          ..write('chapterPos: $chapterPos, ')
          ..write('chapterName: $chapterName, ')
          ..write('bookText: $bookText, ')
          ..write('content: $content')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    time,
    bookName,
    bookAuthor,
    chapterIndex,
    chapterPos,
    chapterName,
    bookText,
    content,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Bookmark &&
          other.time == this.time &&
          other.bookName == this.bookName &&
          other.bookAuthor == this.bookAuthor &&
          other.chapterIndex == this.chapterIndex &&
          other.chapterPos == this.chapterPos &&
          other.chapterName == this.chapterName &&
          other.bookText == this.bookText &&
          other.content == this.content);
}

class BookmarksCompanion extends UpdateCompanion<Bookmark> {
  final Value<int> time;
  final Value<String> bookName;
  final Value<String> bookAuthor;
  final Value<int> chapterIndex;
  final Value<int> chapterPos;
  final Value<String> chapterName;
  final Value<String> bookText;
  final Value<String> content;
  const BookmarksCompanion({
    this.time = const Value.absent(),
    this.bookName = const Value.absent(),
    this.bookAuthor = const Value.absent(),
    this.chapterIndex = const Value.absent(),
    this.chapterPos = const Value.absent(),
    this.chapterName = const Value.absent(),
    this.bookText = const Value.absent(),
    this.content = const Value.absent(),
  });
  BookmarksCompanion.insert({
    this.time = const Value.absent(),
    required String bookName,
    required String bookAuthor,
    required int chapterIndex,
    required int chapterPos,
    required String chapterName,
    required String bookText,
    required String content,
  }) : bookName = Value(bookName),
       bookAuthor = Value(bookAuthor),
       chapterIndex = Value(chapterIndex),
       chapterPos = Value(chapterPos),
       chapterName = Value(chapterName),
       bookText = Value(bookText),
       content = Value(content);
  static Insertable<Bookmark> custom({
    Expression<int>? time,
    Expression<String>? bookName,
    Expression<String>? bookAuthor,
    Expression<int>? chapterIndex,
    Expression<int>? chapterPos,
    Expression<String>? chapterName,
    Expression<String>? bookText,
    Expression<String>? content,
  }) {
    return RawValuesInsertable({
      if (time != null) 'time': time,
      if (bookName != null) 'book_name': bookName,
      if (bookAuthor != null) 'book_author': bookAuthor,
      if (chapterIndex != null) 'chapter_index': chapterIndex,
      if (chapterPos != null) 'chapter_pos': chapterPos,
      if (chapterName != null) 'chapter_name': chapterName,
      if (bookText != null) 'book_text': bookText,
      if (content != null) 'content': content,
    });
  }

  BookmarksCompanion copyWith({
    Value<int>? time,
    Value<String>? bookName,
    Value<String>? bookAuthor,
    Value<int>? chapterIndex,
    Value<int>? chapterPos,
    Value<String>? chapterName,
    Value<String>? bookText,
    Value<String>? content,
  }) {
    return BookmarksCompanion(
      time: time ?? this.time,
      bookName: bookName ?? this.bookName,
      bookAuthor: bookAuthor ?? this.bookAuthor,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      chapterPos: chapterPos ?? this.chapterPos,
      chapterName: chapterName ?? this.chapterName,
      bookText: bookText ?? this.bookText,
      content: content ?? this.content,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (time.present) {
      map['time'] = Variable<int>(time.value);
    }
    if (bookName.present) {
      map['book_name'] = Variable<String>(bookName.value);
    }
    if (bookAuthor.present) {
      map['book_author'] = Variable<String>(bookAuthor.value);
    }
    if (chapterIndex.present) {
      map['chapter_index'] = Variable<int>(chapterIndex.value);
    }
    if (chapterPos.present) {
      map['chapter_pos'] = Variable<int>(chapterPos.value);
    }
    if (chapterName.present) {
      map['chapter_name'] = Variable<String>(chapterName.value);
    }
    if (bookText.present) {
      map['book_text'] = Variable<String>(bookText.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookmarksCompanion(')
          ..write('time: $time, ')
          ..write('bookName: $bookName, ')
          ..write('bookAuthor: $bookAuthor, ')
          ..write('chapterIndex: $chapterIndex, ')
          ..write('chapterPos: $chapterPos, ')
          ..write('chapterName: $chapterName, ')
          ..write('bookText: $bookText, ')
          ..write('content: $content')
          ..write(')'))
        .toString();
  }
}

class $RssArticlesTable extends RssArticles
    with TableInfo<$RssArticlesTable, RssArticle> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RssArticlesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortMeta = const VerificationMeta('sort');
  @override
  late final GeneratedColumn<String> sort = GeneratedColumn<String>(
    'sort',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
    'order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _linkMeta = const VerificationMeta('link');
  @override
  late final GeneratedColumn<String> link = GeneratedColumn<String>(
    'link',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pubDateMeta = const VerificationMeta(
    'pubDate',
  );
  @override
  late final GeneratedColumn<String> pubDate = GeneratedColumn<String>(
    'pub_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _imageMeta = const VerificationMeta('image');
  @override
  late final GeneratedColumn<String> image = GeneratedColumn<String>(
    'image',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<int> type = GeneratedColumn<int>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _groupMeta = const VerificationMeta('group');
  @override
  late final GeneratedColumn<String> group = GeneratedColumn<String>(
    'group',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('默认分组'),
  );
  static const VerificationMeta _readMeta = const VerificationMeta('read');
  @override
  late final GeneratedColumn<int> read = GeneratedColumn<int>(
    'read',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durPosMeta = const VerificationMeta('durPos');
  @override
  late final GeneratedColumn<int> durPos = GeneratedColumn<int>(
    'dur_pos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    origin,
    sort,
    title,
    order,
    link,
    pubDate,
    description,
    content,
    image,
    type,
    group,
    read,
    variable,
    durPos,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rssArticles';
  @override
  VerificationContext validateIntegrity(
    Insertable<RssArticle> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('sort')) {
      context.handle(
        _sortMeta,
        sort.isAcceptableOrUnknown(data['sort']!, _sortMeta),
      );
    } else if (isInserting) {
      context.missing(_sortMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('order')) {
      context.handle(
        _orderMeta,
        order.isAcceptableOrUnknown(data['order']!, _orderMeta),
      );
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('link')) {
      context.handle(
        _linkMeta,
        link.isAcceptableOrUnknown(data['link']!, _linkMeta),
      );
    } else if (isInserting) {
      context.missing(_linkMeta);
    }
    if (data.containsKey('pub_date')) {
      context.handle(
        _pubDateMeta,
        pubDate.isAcceptableOrUnknown(data['pub_date']!, _pubDateMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    }
    if (data.containsKey('image')) {
      context.handle(
        _imageMeta,
        image.isAcceptableOrUnknown(data['image']!, _imageMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    }
    if (data.containsKey('group')) {
      context.handle(
        _groupMeta,
        group.isAcceptableOrUnknown(data['group']!, _groupMeta),
      );
    }
    if (data.containsKey('read')) {
      context.handle(
        _readMeta,
        read.isAcceptableOrUnknown(data['read']!, _readMeta),
      );
    } else if (isInserting) {
      context.missing(_readMeta);
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('dur_pos')) {
      context.handle(
        _durPosMeta,
        durPos.isAcceptableOrUnknown(data['dur_pos']!, _durPosMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {origin, link, sort};
  @override
  RssArticle map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RssArticle(
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      sort: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      order: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order'],
      )!,
      link: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}link'],
      )!,
      pubDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pub_date'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      ),
      image: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image'],
      ),
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}type'],
      )!,
      group: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group'],
      )!,
      read: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read'],
      )!,
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      durPos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dur_pos'],
      )!,
    );
  }

  @override
  $RssArticlesTable createAlias(String alias) {
    return $RssArticlesTable(attachedDatabase, alias);
  }
}

class RssArticle extends DataClass implements Insertable<RssArticle> {
  final String origin;
  final String sort;
  final String title;
  final int order;
  final String link;
  final String? pubDate;
  final String? description;
  final String? content;
  final String? image;
  final int type;
  final String group;
  final int read;
  final String? variable;

  /// 音视频播放进度（对应上游 durPos）
  final int durPos;
  const RssArticle({
    required this.origin,
    required this.sort,
    required this.title,
    required this.order,
    required this.link,
    this.pubDate,
    this.description,
    this.content,
    this.image,
    required this.type,
    required this.group,
    required this.read,
    this.variable,
    required this.durPos,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['origin'] = Variable<String>(origin);
    map['sort'] = Variable<String>(sort);
    map['title'] = Variable<String>(title);
    map['order'] = Variable<int>(order);
    map['link'] = Variable<String>(link);
    if (!nullToAbsent || pubDate != null) {
      map['pub_date'] = Variable<String>(pubDate);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || content != null) {
      map['content'] = Variable<String>(content);
    }
    if (!nullToAbsent || image != null) {
      map['image'] = Variable<String>(image);
    }
    map['type'] = Variable<int>(type);
    map['group'] = Variable<String>(group);
    map['read'] = Variable<int>(read);
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    map['dur_pos'] = Variable<int>(durPos);
    return map;
  }

  RssArticlesCompanion toCompanion(bool nullToAbsent) {
    return RssArticlesCompanion(
      origin: Value(origin),
      sort: Value(sort),
      title: Value(title),
      order: Value(order),
      link: Value(link),
      pubDate: pubDate == null && nullToAbsent
          ? const Value.absent()
          : Value(pubDate),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      content: content == null && nullToAbsent
          ? const Value.absent()
          : Value(content),
      image: image == null && nullToAbsent
          ? const Value.absent()
          : Value(image),
      type: Value(type),
      group: Value(group),
      read: Value(read),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      durPos: Value(durPos),
    );
  }

  factory RssArticle.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RssArticle(
      origin: serializer.fromJson<String>(json['origin']),
      sort: serializer.fromJson<String>(json['sort']),
      title: serializer.fromJson<String>(json['title']),
      order: serializer.fromJson<int>(json['order']),
      link: serializer.fromJson<String>(json['link']),
      pubDate: serializer.fromJson<String?>(json['pubDate']),
      description: serializer.fromJson<String?>(json['description']),
      content: serializer.fromJson<String?>(json['content']),
      image: serializer.fromJson<String?>(json['image']),
      type: serializer.fromJson<int>(json['type']),
      group: serializer.fromJson<String>(json['group']),
      read: serializer.fromJson<int>(json['read']),
      variable: serializer.fromJson<String?>(json['variable']),
      durPos: serializer.fromJson<int>(json['durPos']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'origin': serializer.toJson<String>(origin),
      'sort': serializer.toJson<String>(sort),
      'title': serializer.toJson<String>(title),
      'order': serializer.toJson<int>(order),
      'link': serializer.toJson<String>(link),
      'pubDate': serializer.toJson<String?>(pubDate),
      'description': serializer.toJson<String?>(description),
      'content': serializer.toJson<String?>(content),
      'image': serializer.toJson<String?>(image),
      'type': serializer.toJson<int>(type),
      'group': serializer.toJson<String>(group),
      'read': serializer.toJson<int>(read),
      'variable': serializer.toJson<String?>(variable),
      'durPos': serializer.toJson<int>(durPos),
    };
  }

  RssArticle copyWith({
    String? origin,
    String? sort,
    String? title,
    int? order,
    String? link,
    Value<String?> pubDate = const Value.absent(),
    Value<String?> description = const Value.absent(),
    Value<String?> content = const Value.absent(),
    Value<String?> image = const Value.absent(),
    int? type,
    String? group,
    int? read,
    Value<String?> variable = const Value.absent(),
    int? durPos,
  }) => RssArticle(
    origin: origin ?? this.origin,
    sort: sort ?? this.sort,
    title: title ?? this.title,
    order: order ?? this.order,
    link: link ?? this.link,
    pubDate: pubDate.present ? pubDate.value : this.pubDate,
    description: description.present ? description.value : this.description,
    content: content.present ? content.value : this.content,
    image: image.present ? image.value : this.image,
    type: type ?? this.type,
    group: group ?? this.group,
    read: read ?? this.read,
    variable: variable.present ? variable.value : this.variable,
    durPos: durPos ?? this.durPos,
  );
  RssArticle copyWithCompanion(RssArticlesCompanion data) {
    return RssArticle(
      origin: data.origin.present ? data.origin.value : this.origin,
      sort: data.sort.present ? data.sort.value : this.sort,
      title: data.title.present ? data.title.value : this.title,
      order: data.order.present ? data.order.value : this.order,
      link: data.link.present ? data.link.value : this.link,
      pubDate: data.pubDate.present ? data.pubDate.value : this.pubDate,
      description: data.description.present
          ? data.description.value
          : this.description,
      content: data.content.present ? data.content.value : this.content,
      image: data.image.present ? data.image.value : this.image,
      type: data.type.present ? data.type.value : this.type,
      group: data.group.present ? data.group.value : this.group,
      read: data.read.present ? data.read.value : this.read,
      variable: data.variable.present ? data.variable.value : this.variable,
      durPos: data.durPos.present ? data.durPos.value : this.durPos,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RssArticle(')
          ..write('origin: $origin, ')
          ..write('sort: $sort, ')
          ..write('title: $title, ')
          ..write('order: $order, ')
          ..write('link: $link, ')
          ..write('pubDate: $pubDate, ')
          ..write('description: $description, ')
          ..write('content: $content, ')
          ..write('image: $image, ')
          ..write('type: $type, ')
          ..write('group: $group, ')
          ..write('read: $read, ')
          ..write('variable: $variable, ')
          ..write('durPos: $durPos')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    origin,
    sort,
    title,
    order,
    link,
    pubDate,
    description,
    content,
    image,
    type,
    group,
    read,
    variable,
    durPos,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RssArticle &&
          other.origin == this.origin &&
          other.sort == this.sort &&
          other.title == this.title &&
          other.order == this.order &&
          other.link == this.link &&
          other.pubDate == this.pubDate &&
          other.description == this.description &&
          other.content == this.content &&
          other.image == this.image &&
          other.type == this.type &&
          other.group == this.group &&
          other.read == this.read &&
          other.variable == this.variable &&
          other.durPos == this.durPos);
}

class RssArticlesCompanion extends UpdateCompanion<RssArticle> {
  final Value<String> origin;
  final Value<String> sort;
  final Value<String> title;
  final Value<int> order;
  final Value<String> link;
  final Value<String?> pubDate;
  final Value<String?> description;
  final Value<String?> content;
  final Value<String?> image;
  final Value<int> type;
  final Value<String> group;
  final Value<int> read;
  final Value<String?> variable;
  final Value<int> durPos;
  final Value<int> rowid;
  const RssArticlesCompanion({
    this.origin = const Value.absent(),
    this.sort = const Value.absent(),
    this.title = const Value.absent(),
    this.order = const Value.absent(),
    this.link = const Value.absent(),
    this.pubDate = const Value.absent(),
    this.description = const Value.absent(),
    this.content = const Value.absent(),
    this.image = const Value.absent(),
    this.type = const Value.absent(),
    this.group = const Value.absent(),
    this.read = const Value.absent(),
    this.variable = const Value.absent(),
    this.durPos = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RssArticlesCompanion.insert({
    required String origin,
    required String sort,
    required String title,
    required int order,
    required String link,
    this.pubDate = const Value.absent(),
    this.description = const Value.absent(),
    this.content = const Value.absent(),
    this.image = const Value.absent(),
    this.type = const Value.absent(),
    this.group = const Value.absent(),
    required int read,
    this.variable = const Value.absent(),
    this.durPos = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : origin = Value(origin),
       sort = Value(sort),
       title = Value(title),
       order = Value(order),
       link = Value(link),
       read = Value(read);
  static Insertable<RssArticle> custom({
    Expression<String>? origin,
    Expression<String>? sort,
    Expression<String>? title,
    Expression<int>? order,
    Expression<String>? link,
    Expression<String>? pubDate,
    Expression<String>? description,
    Expression<String>? content,
    Expression<String>? image,
    Expression<int>? type,
    Expression<String>? group,
    Expression<int>? read,
    Expression<String>? variable,
    Expression<int>? durPos,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (origin != null) 'origin': origin,
      if (sort != null) 'sort': sort,
      if (title != null) 'title': title,
      if (order != null) 'order': order,
      if (link != null) 'link': link,
      if (pubDate != null) 'pub_date': pubDate,
      if (description != null) 'description': description,
      if (content != null) 'content': content,
      if (image != null) 'image': image,
      if (type != null) 'type': type,
      if (group != null) 'group': group,
      if (read != null) 'read': read,
      if (variable != null) 'variable': variable,
      if (durPos != null) 'dur_pos': durPos,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RssArticlesCompanion copyWith({
    Value<String>? origin,
    Value<String>? sort,
    Value<String>? title,
    Value<int>? order,
    Value<String>? link,
    Value<String?>? pubDate,
    Value<String?>? description,
    Value<String?>? content,
    Value<String?>? image,
    Value<int>? type,
    Value<String>? group,
    Value<int>? read,
    Value<String?>? variable,
    Value<int>? durPos,
    Value<int>? rowid,
  }) {
    return RssArticlesCompanion(
      origin: origin ?? this.origin,
      sort: sort ?? this.sort,
      title: title ?? this.title,
      order: order ?? this.order,
      link: link ?? this.link,
      pubDate: pubDate ?? this.pubDate,
      description: description ?? this.description,
      content: content ?? this.content,
      image: image ?? this.image,
      type: type ?? this.type,
      group: group ?? this.group,
      read: read ?? this.read,
      variable: variable ?? this.variable,
      durPos: durPos ?? this.durPos,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (sort.present) {
      map['sort'] = Variable<String>(sort.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (link.present) {
      map['link'] = Variable<String>(link.value);
    }
    if (pubDate.present) {
      map['pub_date'] = Variable<String>(pubDate.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (image.present) {
      map['image'] = Variable<String>(image.value);
    }
    if (type.present) {
      map['type'] = Variable<int>(type.value);
    }
    if (group.present) {
      map['group'] = Variable<String>(group.value);
    }
    if (read.present) {
      map['read'] = Variable<int>(read.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (durPos.present) {
      map['dur_pos'] = Variable<int>(durPos.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RssArticlesCompanion(')
          ..write('origin: $origin, ')
          ..write('sort: $sort, ')
          ..write('title: $title, ')
          ..write('order: $order, ')
          ..write('link: $link, ')
          ..write('pubDate: $pubDate, ')
          ..write('description: $description, ')
          ..write('content: $content, ')
          ..write('image: $image, ')
          ..write('type: $type, ')
          ..write('group: $group, ')
          ..write('read: $read, ')
          ..write('variable: $variable, ')
          ..write('durPos: $durPos, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RssReadRecordsTable extends RssReadRecords
    with TableInfo<$RssReadRecordsTable, RssReadRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RssReadRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _recordMeta = const VerificationMeta('record');
  @override
  late final GeneratedColumn<String> record = GeneratedColumn<String>(
    'record',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _readTimeMeta = const VerificationMeta(
    'readTime',
  );
  @override
  late final GeneratedColumn<int> readTime = GeneratedColumn<int>(
    'read_time',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _readMeta = const VerificationMeta('read');
  @override
  late final GeneratedColumn<int> read = GeneratedColumn<int>(
    'read',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sortMeta = const VerificationMeta('sort');
  @override
  late final GeneratedColumn<String> sort = GeneratedColumn<String>(
    'sort',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _imageMeta = const VerificationMeta('image');
  @override
  late final GeneratedColumn<String> image = GeneratedColumn<String>(
    'image',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<int> type = GeneratedColumn<int>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durPosMeta = const VerificationMeta('durPos');
  @override
  late final GeneratedColumn<int> durPos = GeneratedColumn<int>(
    'dur_pos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _pubDateMeta = const VerificationMeta(
    'pubDate',
  );
  @override
  late final GeneratedColumn<String> pubDate = GeneratedColumn<String>(
    'pub_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    record,
    title,
    readTime,
    read,
    origin,
    sort,
    image,
    type,
    durPos,
    pubDate,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rssReadRecords';
  @override
  VerificationContext validateIntegrity(
    Insertable<RssReadRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('record')) {
      context.handle(
        _recordMeta,
        record.isAcceptableOrUnknown(data['record']!, _recordMeta),
      );
    } else if (isInserting) {
      context.missing(_recordMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('read_time')) {
      context.handle(
        _readTimeMeta,
        readTime.isAcceptableOrUnknown(data['read_time']!, _readTimeMeta),
      );
    }
    if (data.containsKey('read')) {
      context.handle(
        _readMeta,
        read.isAcceptableOrUnknown(data['read']!, _readMeta),
      );
    } else if (isInserting) {
      context.missing(_readMeta);
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    }
    if (data.containsKey('sort')) {
      context.handle(
        _sortMeta,
        sort.isAcceptableOrUnknown(data['sort']!, _sortMeta),
      );
    }
    if (data.containsKey('image')) {
      context.handle(
        _imageMeta,
        image.isAcceptableOrUnknown(data['image']!, _imageMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    }
    if (data.containsKey('dur_pos')) {
      context.handle(
        _durPosMeta,
        durPos.isAcceptableOrUnknown(data['dur_pos']!, _durPosMeta),
      );
    }
    if (data.containsKey('pub_date')) {
      context.handle(
        _pubDateMeta,
        pubDate.isAcceptableOrUnknown(data['pub_date']!, _pubDateMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {record};
  @override
  RssReadRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RssReadRecord(
      record: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      readTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read_time'],
      ),
      read: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      sort: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort'],
      )!,
      image: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image'],
      ),
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}type'],
      )!,
      durPos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dur_pos'],
      )!,
      pubDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pub_date'],
      ),
    );
  }

  @override
  $RssReadRecordsTable createAlias(String alias) {
    return $RssReadRecordsTable(attachedDatabase, alias);
  }
}

class RssReadRecord extends DataClass implements Insertable<RssReadRecord> {
  final String record;
  final String? title;
  final int? readTime;
  final int read;

  /// 来源订阅源 URL，用于按源筛选（=0 时上游显示 menu_more）
  final String origin;

  /// 分类
  final String sort;
  final String? image;

  /// 0 网页 / 1 图片 / 2 视频
  final int type;

  /// 阅读进度
  final int durPos;
  final String? pubDate;
  const RssReadRecord({
    required this.record,
    this.title,
    this.readTime,
    required this.read,
    required this.origin,
    required this.sort,
    this.image,
    required this.type,
    required this.durPos,
    this.pubDate,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['record'] = Variable<String>(record);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    if (!nullToAbsent || readTime != null) {
      map['read_time'] = Variable<int>(readTime);
    }
    map['read'] = Variable<int>(read);
    map['origin'] = Variable<String>(origin);
    map['sort'] = Variable<String>(sort);
    if (!nullToAbsent || image != null) {
      map['image'] = Variable<String>(image);
    }
    map['type'] = Variable<int>(type);
    map['dur_pos'] = Variable<int>(durPos);
    if (!nullToAbsent || pubDate != null) {
      map['pub_date'] = Variable<String>(pubDate);
    }
    return map;
  }

  RssReadRecordsCompanion toCompanion(bool nullToAbsent) {
    return RssReadRecordsCompanion(
      record: Value(record),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      readTime: readTime == null && nullToAbsent
          ? const Value.absent()
          : Value(readTime),
      read: Value(read),
      origin: Value(origin),
      sort: Value(sort),
      image: image == null && nullToAbsent
          ? const Value.absent()
          : Value(image),
      type: Value(type),
      durPos: Value(durPos),
      pubDate: pubDate == null && nullToAbsent
          ? const Value.absent()
          : Value(pubDate),
    );
  }

  factory RssReadRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RssReadRecord(
      record: serializer.fromJson<String>(json['record']),
      title: serializer.fromJson<String?>(json['title']),
      readTime: serializer.fromJson<int?>(json['readTime']),
      read: serializer.fromJson<int>(json['read']),
      origin: serializer.fromJson<String>(json['origin']),
      sort: serializer.fromJson<String>(json['sort']),
      image: serializer.fromJson<String?>(json['image']),
      type: serializer.fromJson<int>(json['type']),
      durPos: serializer.fromJson<int>(json['durPos']),
      pubDate: serializer.fromJson<String?>(json['pubDate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'record': serializer.toJson<String>(record),
      'title': serializer.toJson<String?>(title),
      'readTime': serializer.toJson<int?>(readTime),
      'read': serializer.toJson<int>(read),
      'origin': serializer.toJson<String>(origin),
      'sort': serializer.toJson<String>(sort),
      'image': serializer.toJson<String?>(image),
      'type': serializer.toJson<int>(type),
      'durPos': serializer.toJson<int>(durPos),
      'pubDate': serializer.toJson<String?>(pubDate),
    };
  }

  RssReadRecord copyWith({
    String? record,
    Value<String?> title = const Value.absent(),
    Value<int?> readTime = const Value.absent(),
    int? read,
    String? origin,
    String? sort,
    Value<String?> image = const Value.absent(),
    int? type,
    int? durPos,
    Value<String?> pubDate = const Value.absent(),
  }) => RssReadRecord(
    record: record ?? this.record,
    title: title.present ? title.value : this.title,
    readTime: readTime.present ? readTime.value : this.readTime,
    read: read ?? this.read,
    origin: origin ?? this.origin,
    sort: sort ?? this.sort,
    image: image.present ? image.value : this.image,
    type: type ?? this.type,
    durPos: durPos ?? this.durPos,
    pubDate: pubDate.present ? pubDate.value : this.pubDate,
  );
  RssReadRecord copyWithCompanion(RssReadRecordsCompanion data) {
    return RssReadRecord(
      record: data.record.present ? data.record.value : this.record,
      title: data.title.present ? data.title.value : this.title,
      readTime: data.readTime.present ? data.readTime.value : this.readTime,
      read: data.read.present ? data.read.value : this.read,
      origin: data.origin.present ? data.origin.value : this.origin,
      sort: data.sort.present ? data.sort.value : this.sort,
      image: data.image.present ? data.image.value : this.image,
      type: data.type.present ? data.type.value : this.type,
      durPos: data.durPos.present ? data.durPos.value : this.durPos,
      pubDate: data.pubDate.present ? data.pubDate.value : this.pubDate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RssReadRecord(')
          ..write('record: $record, ')
          ..write('title: $title, ')
          ..write('readTime: $readTime, ')
          ..write('read: $read, ')
          ..write('origin: $origin, ')
          ..write('sort: $sort, ')
          ..write('image: $image, ')
          ..write('type: $type, ')
          ..write('durPos: $durPos, ')
          ..write('pubDate: $pubDate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    record,
    title,
    readTime,
    read,
    origin,
    sort,
    image,
    type,
    durPos,
    pubDate,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RssReadRecord &&
          other.record == this.record &&
          other.title == this.title &&
          other.readTime == this.readTime &&
          other.read == this.read &&
          other.origin == this.origin &&
          other.sort == this.sort &&
          other.image == this.image &&
          other.type == this.type &&
          other.durPos == this.durPos &&
          other.pubDate == this.pubDate);
}

class RssReadRecordsCompanion extends UpdateCompanion<RssReadRecord> {
  final Value<String> record;
  final Value<String?> title;
  final Value<int?> readTime;
  final Value<int> read;
  final Value<String> origin;
  final Value<String> sort;
  final Value<String?> image;
  final Value<int> type;
  final Value<int> durPos;
  final Value<String?> pubDate;
  final Value<int> rowid;
  const RssReadRecordsCompanion({
    this.record = const Value.absent(),
    this.title = const Value.absent(),
    this.readTime = const Value.absent(),
    this.read = const Value.absent(),
    this.origin = const Value.absent(),
    this.sort = const Value.absent(),
    this.image = const Value.absent(),
    this.type = const Value.absent(),
    this.durPos = const Value.absent(),
    this.pubDate = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RssReadRecordsCompanion.insert({
    required String record,
    this.title = const Value.absent(),
    this.readTime = const Value.absent(),
    required int read,
    this.origin = const Value.absent(),
    this.sort = const Value.absent(),
    this.image = const Value.absent(),
    this.type = const Value.absent(),
    this.durPos = const Value.absent(),
    this.pubDate = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : record = Value(record),
       read = Value(read);
  static Insertable<RssReadRecord> custom({
    Expression<String>? record,
    Expression<String>? title,
    Expression<int>? readTime,
    Expression<int>? read,
    Expression<String>? origin,
    Expression<String>? sort,
    Expression<String>? image,
    Expression<int>? type,
    Expression<int>? durPos,
    Expression<String>? pubDate,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (record != null) 'record': record,
      if (title != null) 'title': title,
      if (readTime != null) 'read_time': readTime,
      if (read != null) 'read': read,
      if (origin != null) 'origin': origin,
      if (sort != null) 'sort': sort,
      if (image != null) 'image': image,
      if (type != null) 'type': type,
      if (durPos != null) 'dur_pos': durPos,
      if (pubDate != null) 'pub_date': pubDate,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RssReadRecordsCompanion copyWith({
    Value<String>? record,
    Value<String?>? title,
    Value<int?>? readTime,
    Value<int>? read,
    Value<String>? origin,
    Value<String>? sort,
    Value<String?>? image,
    Value<int>? type,
    Value<int>? durPos,
    Value<String?>? pubDate,
    Value<int>? rowid,
  }) {
    return RssReadRecordsCompanion(
      record: record ?? this.record,
      title: title ?? this.title,
      readTime: readTime ?? this.readTime,
      read: read ?? this.read,
      origin: origin ?? this.origin,
      sort: sort ?? this.sort,
      image: image ?? this.image,
      type: type ?? this.type,
      durPos: durPos ?? this.durPos,
      pubDate: pubDate ?? this.pubDate,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (record.present) {
      map['record'] = Variable<String>(record.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (readTime.present) {
      map['read_time'] = Variable<int>(readTime.value);
    }
    if (read.present) {
      map['read'] = Variable<int>(read.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (sort.present) {
      map['sort'] = Variable<String>(sort.value);
    }
    if (image.present) {
      map['image'] = Variable<String>(image.value);
    }
    if (type.present) {
      map['type'] = Variable<int>(type.value);
    }
    if (durPos.present) {
      map['dur_pos'] = Variable<int>(durPos.value);
    }
    if (pubDate.present) {
      map['pub_date'] = Variable<String>(pubDate.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RssReadRecordsCompanion(')
          ..write('record: $record, ')
          ..write('title: $title, ')
          ..write('readTime: $readTime, ')
          ..write('read: $read, ')
          ..write('origin: $origin, ')
          ..write('sort: $sort, ')
          ..write('image: $image, ')
          ..write('type: $type, ')
          ..write('durPos: $durPos, ')
          ..write('pubDate: $pubDate, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RssStarsTable extends RssStars with TableInfo<$RssStarsTable, RssStar> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RssStarsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortMeta = const VerificationMeta('sort');
  @override
  late final GeneratedColumn<String> sort = GeneratedColumn<String>(
    'sort',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _starTimeMeta = const VerificationMeta(
    'starTime',
  );
  @override
  late final GeneratedColumn<int> starTime = GeneratedColumn<int>(
    'star_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _linkMeta = const VerificationMeta('link');
  @override
  late final GeneratedColumn<String> link = GeneratedColumn<String>(
    'link',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pubDateMeta = const VerificationMeta(
    'pubDate',
  );
  @override
  late final GeneratedColumn<String> pubDate = GeneratedColumn<String>(
    'pub_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _imageMeta = const VerificationMeta('image');
  @override
  late final GeneratedColumn<String> image = GeneratedColumn<String>(
    'image',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _groupMeta = const VerificationMeta('group');
  @override
  late final GeneratedColumn<String> group = GeneratedColumn<String>(
    'group',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('默认分组'),
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<int> type = GeneratedColumn<int>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durPosMeta = const VerificationMeta('durPos');
  @override
  late final GeneratedColumn<int> durPos = GeneratedColumn<int>(
    'dur_pos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    origin,
    sort,
    title,
    starTime,
    link,
    pubDate,
    description,
    content,
    image,
    group,
    variable,
    type,
    durPos,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rssStars';
  @override
  VerificationContext validateIntegrity(
    Insertable<RssStar> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('sort')) {
      context.handle(
        _sortMeta,
        sort.isAcceptableOrUnknown(data['sort']!, _sortMeta),
      );
    } else if (isInserting) {
      context.missing(_sortMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('star_time')) {
      context.handle(
        _starTimeMeta,
        starTime.isAcceptableOrUnknown(data['star_time']!, _starTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_starTimeMeta);
    }
    if (data.containsKey('link')) {
      context.handle(
        _linkMeta,
        link.isAcceptableOrUnknown(data['link']!, _linkMeta),
      );
    } else if (isInserting) {
      context.missing(_linkMeta);
    }
    if (data.containsKey('pub_date')) {
      context.handle(
        _pubDateMeta,
        pubDate.isAcceptableOrUnknown(data['pub_date']!, _pubDateMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    }
    if (data.containsKey('image')) {
      context.handle(
        _imageMeta,
        image.isAcceptableOrUnknown(data['image']!, _imageMeta),
      );
    }
    if (data.containsKey('group')) {
      context.handle(
        _groupMeta,
        group.isAcceptableOrUnknown(data['group']!, _groupMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    }
    if (data.containsKey('dur_pos')) {
      context.handle(
        _durPosMeta,
        durPos.isAcceptableOrUnknown(data['dur_pos']!, _durPosMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {origin, link};
  @override
  RssStar map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RssStar(
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      sort: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      starTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}star_time'],
      )!,
      link: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}link'],
      )!,
      pubDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pub_date'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      ),
      image: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image'],
      ),
      group: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group'],
      )!,
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}type'],
      )!,
      durPos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dur_pos'],
      )!,
    );
  }

  @override
  $RssStarsTable createAlias(String alias) {
    return $RssStarsTable(attachedDatabase, alias);
  }
}

class RssStar extends DataClass implements Insertable<RssStar> {
  final String origin;
  final String sort;
  final String title;
  final int starTime;
  final String link;
  final String? pubDate;
  final String? description;
  final String? content;
  final String? image;
  final String group;
  final String? variable;

  /// 0 网页 / 1 图片 / 2 视频（对齐上游 RssStar.kt:28-33）
  final int type;

  /// 阅读进度
  final int durPos;
  const RssStar({
    required this.origin,
    required this.sort,
    required this.title,
    required this.starTime,
    required this.link,
    this.pubDate,
    this.description,
    this.content,
    this.image,
    required this.group,
    this.variable,
    required this.type,
    required this.durPos,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['origin'] = Variable<String>(origin);
    map['sort'] = Variable<String>(sort);
    map['title'] = Variable<String>(title);
    map['star_time'] = Variable<int>(starTime);
    map['link'] = Variable<String>(link);
    if (!nullToAbsent || pubDate != null) {
      map['pub_date'] = Variable<String>(pubDate);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || content != null) {
      map['content'] = Variable<String>(content);
    }
    if (!nullToAbsent || image != null) {
      map['image'] = Variable<String>(image);
    }
    map['group'] = Variable<String>(group);
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    map['type'] = Variable<int>(type);
    map['dur_pos'] = Variable<int>(durPos);
    return map;
  }

  RssStarsCompanion toCompanion(bool nullToAbsent) {
    return RssStarsCompanion(
      origin: Value(origin),
      sort: Value(sort),
      title: Value(title),
      starTime: Value(starTime),
      link: Value(link),
      pubDate: pubDate == null && nullToAbsent
          ? const Value.absent()
          : Value(pubDate),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      content: content == null && nullToAbsent
          ? const Value.absent()
          : Value(content),
      image: image == null && nullToAbsent
          ? const Value.absent()
          : Value(image),
      group: Value(group),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      type: Value(type),
      durPos: Value(durPos),
    );
  }

  factory RssStar.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RssStar(
      origin: serializer.fromJson<String>(json['origin']),
      sort: serializer.fromJson<String>(json['sort']),
      title: serializer.fromJson<String>(json['title']),
      starTime: serializer.fromJson<int>(json['starTime']),
      link: serializer.fromJson<String>(json['link']),
      pubDate: serializer.fromJson<String?>(json['pubDate']),
      description: serializer.fromJson<String?>(json['description']),
      content: serializer.fromJson<String?>(json['content']),
      image: serializer.fromJson<String?>(json['image']),
      group: serializer.fromJson<String>(json['group']),
      variable: serializer.fromJson<String?>(json['variable']),
      type: serializer.fromJson<int>(json['type']),
      durPos: serializer.fromJson<int>(json['durPos']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'origin': serializer.toJson<String>(origin),
      'sort': serializer.toJson<String>(sort),
      'title': serializer.toJson<String>(title),
      'starTime': serializer.toJson<int>(starTime),
      'link': serializer.toJson<String>(link),
      'pubDate': serializer.toJson<String?>(pubDate),
      'description': serializer.toJson<String?>(description),
      'content': serializer.toJson<String?>(content),
      'image': serializer.toJson<String?>(image),
      'group': serializer.toJson<String>(group),
      'variable': serializer.toJson<String?>(variable),
      'type': serializer.toJson<int>(type),
      'durPos': serializer.toJson<int>(durPos),
    };
  }

  RssStar copyWith({
    String? origin,
    String? sort,
    String? title,
    int? starTime,
    String? link,
    Value<String?> pubDate = const Value.absent(),
    Value<String?> description = const Value.absent(),
    Value<String?> content = const Value.absent(),
    Value<String?> image = const Value.absent(),
    String? group,
    Value<String?> variable = const Value.absent(),
    int? type,
    int? durPos,
  }) => RssStar(
    origin: origin ?? this.origin,
    sort: sort ?? this.sort,
    title: title ?? this.title,
    starTime: starTime ?? this.starTime,
    link: link ?? this.link,
    pubDate: pubDate.present ? pubDate.value : this.pubDate,
    description: description.present ? description.value : this.description,
    content: content.present ? content.value : this.content,
    image: image.present ? image.value : this.image,
    group: group ?? this.group,
    variable: variable.present ? variable.value : this.variable,
    type: type ?? this.type,
    durPos: durPos ?? this.durPos,
  );
  RssStar copyWithCompanion(RssStarsCompanion data) {
    return RssStar(
      origin: data.origin.present ? data.origin.value : this.origin,
      sort: data.sort.present ? data.sort.value : this.sort,
      title: data.title.present ? data.title.value : this.title,
      starTime: data.starTime.present ? data.starTime.value : this.starTime,
      link: data.link.present ? data.link.value : this.link,
      pubDate: data.pubDate.present ? data.pubDate.value : this.pubDate,
      description: data.description.present
          ? data.description.value
          : this.description,
      content: data.content.present ? data.content.value : this.content,
      image: data.image.present ? data.image.value : this.image,
      group: data.group.present ? data.group.value : this.group,
      variable: data.variable.present ? data.variable.value : this.variable,
      type: data.type.present ? data.type.value : this.type,
      durPos: data.durPos.present ? data.durPos.value : this.durPos,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RssStar(')
          ..write('origin: $origin, ')
          ..write('sort: $sort, ')
          ..write('title: $title, ')
          ..write('starTime: $starTime, ')
          ..write('link: $link, ')
          ..write('pubDate: $pubDate, ')
          ..write('description: $description, ')
          ..write('content: $content, ')
          ..write('image: $image, ')
          ..write('group: $group, ')
          ..write('variable: $variable, ')
          ..write('type: $type, ')
          ..write('durPos: $durPos')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    origin,
    sort,
    title,
    starTime,
    link,
    pubDate,
    description,
    content,
    image,
    group,
    variable,
    type,
    durPos,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RssStar &&
          other.origin == this.origin &&
          other.sort == this.sort &&
          other.title == this.title &&
          other.starTime == this.starTime &&
          other.link == this.link &&
          other.pubDate == this.pubDate &&
          other.description == this.description &&
          other.content == this.content &&
          other.image == this.image &&
          other.group == this.group &&
          other.variable == this.variable &&
          other.type == this.type &&
          other.durPos == this.durPos);
}

class RssStarsCompanion extends UpdateCompanion<RssStar> {
  final Value<String> origin;
  final Value<String> sort;
  final Value<String> title;
  final Value<int> starTime;
  final Value<String> link;
  final Value<String?> pubDate;
  final Value<String?> description;
  final Value<String?> content;
  final Value<String?> image;
  final Value<String> group;
  final Value<String?> variable;
  final Value<int> type;
  final Value<int> durPos;
  final Value<int> rowid;
  const RssStarsCompanion({
    this.origin = const Value.absent(),
    this.sort = const Value.absent(),
    this.title = const Value.absent(),
    this.starTime = const Value.absent(),
    this.link = const Value.absent(),
    this.pubDate = const Value.absent(),
    this.description = const Value.absent(),
    this.content = const Value.absent(),
    this.image = const Value.absent(),
    this.group = const Value.absent(),
    this.variable = const Value.absent(),
    this.type = const Value.absent(),
    this.durPos = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RssStarsCompanion.insert({
    required String origin,
    required String sort,
    required String title,
    required int starTime,
    required String link,
    this.pubDate = const Value.absent(),
    this.description = const Value.absent(),
    this.content = const Value.absent(),
    this.image = const Value.absent(),
    this.group = const Value.absent(),
    this.variable = const Value.absent(),
    this.type = const Value.absent(),
    this.durPos = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : origin = Value(origin),
       sort = Value(sort),
       title = Value(title),
       starTime = Value(starTime),
       link = Value(link);
  static Insertable<RssStar> custom({
    Expression<String>? origin,
    Expression<String>? sort,
    Expression<String>? title,
    Expression<int>? starTime,
    Expression<String>? link,
    Expression<String>? pubDate,
    Expression<String>? description,
    Expression<String>? content,
    Expression<String>? image,
    Expression<String>? group,
    Expression<String>? variable,
    Expression<int>? type,
    Expression<int>? durPos,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (origin != null) 'origin': origin,
      if (sort != null) 'sort': sort,
      if (title != null) 'title': title,
      if (starTime != null) 'star_time': starTime,
      if (link != null) 'link': link,
      if (pubDate != null) 'pub_date': pubDate,
      if (description != null) 'description': description,
      if (content != null) 'content': content,
      if (image != null) 'image': image,
      if (group != null) 'group': group,
      if (variable != null) 'variable': variable,
      if (type != null) 'type': type,
      if (durPos != null) 'dur_pos': durPos,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RssStarsCompanion copyWith({
    Value<String>? origin,
    Value<String>? sort,
    Value<String>? title,
    Value<int>? starTime,
    Value<String>? link,
    Value<String?>? pubDate,
    Value<String?>? description,
    Value<String?>? content,
    Value<String?>? image,
    Value<String>? group,
    Value<String?>? variable,
    Value<int>? type,
    Value<int>? durPos,
    Value<int>? rowid,
  }) {
    return RssStarsCompanion(
      origin: origin ?? this.origin,
      sort: sort ?? this.sort,
      title: title ?? this.title,
      starTime: starTime ?? this.starTime,
      link: link ?? this.link,
      pubDate: pubDate ?? this.pubDate,
      description: description ?? this.description,
      content: content ?? this.content,
      image: image ?? this.image,
      group: group ?? this.group,
      variable: variable ?? this.variable,
      type: type ?? this.type,
      durPos: durPos ?? this.durPos,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (sort.present) {
      map['sort'] = Variable<String>(sort.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (starTime.present) {
      map['star_time'] = Variable<int>(starTime.value);
    }
    if (link.present) {
      map['link'] = Variable<String>(link.value);
    }
    if (pubDate.present) {
      map['pub_date'] = Variable<String>(pubDate.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (image.present) {
      map['image'] = Variable<String>(image.value);
    }
    if (group.present) {
      map['group'] = Variable<String>(group.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (type.present) {
      map['type'] = Variable<int>(type.value);
    }
    if (durPos.present) {
      map['dur_pos'] = Variable<int>(durPos.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RssStarsCompanion(')
          ..write('origin: $origin, ')
          ..write('sort: $sort, ')
          ..write('title: $title, ')
          ..write('starTime: $starTime, ')
          ..write('link: $link, ')
          ..write('pubDate: $pubDate, ')
          ..write('description: $description, ')
          ..write('content: $content, ')
          ..write('image: $image, ')
          ..write('group: $group, ')
          ..write('variable: $variable, ')
          ..write('type: $type, ')
          ..write('durPos: $durPos, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TxtTocRulesTable extends TxtTocRules
    with TableInfo<$TxtTocRulesTable, TxtTocRule> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TxtTocRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ruleMeta = const VerificationMeta('rule');
  @override
  late final GeneratedColumn<String> rule = GeneratedColumn<String>(
    'rule',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _replacementMeta = const VerificationMeta(
    'replacement',
  );
  @override
  late final GeneratedColumn<String> replacement = GeneratedColumn<String>(
    'replacement',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _exampleMeta = const VerificationMeta(
    'example',
  );
  @override
  late final GeneratedColumn<String> example = GeneratedColumn<String>(
    'example',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serialNumberMeta = const VerificationMeta(
    'serialNumber',
  );
  @override
  late final GeneratedColumn<int> serialNumber = GeneratedColumn<int>(
    'serial_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enableMeta = const VerificationMeta('enable');
  @override
  late final GeneratedColumn<int> enable = GeneratedColumn<int>(
    'enable',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    rule,
    replacement,
    example,
    serialNumber,
    enable,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'txt_toc_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<TxtTocRule> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('rule')) {
      context.handle(
        _ruleMeta,
        rule.isAcceptableOrUnknown(data['rule']!, _ruleMeta),
      );
    } else if (isInserting) {
      context.missing(_ruleMeta);
    }
    if (data.containsKey('replacement')) {
      context.handle(
        _replacementMeta,
        replacement.isAcceptableOrUnknown(
          data['replacement']!,
          _replacementMeta,
        ),
      );
    }
    if (data.containsKey('example')) {
      context.handle(
        _exampleMeta,
        example.isAcceptableOrUnknown(data['example']!, _exampleMeta),
      );
    }
    if (data.containsKey('serial_number')) {
      context.handle(
        _serialNumberMeta,
        serialNumber.isAcceptableOrUnknown(
          data['serial_number']!,
          _serialNumberMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_serialNumberMeta);
    }
    if (data.containsKey('enable')) {
      context.handle(
        _enableMeta,
        enable.isAcceptableOrUnknown(data['enable']!, _enableMeta),
      );
    } else if (isInserting) {
      context.missing(_enableMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TxtTocRule map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TxtTocRule(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      rule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule'],
      )!,
      replacement: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}replacement'],
      )!,
      example: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}example'],
      ),
      serialNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}serial_number'],
      )!,
      enable: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enable'],
      )!,
    );
  }

  @override
  $TxtTocRulesTable createAlias(String alias) {
    return $TxtTocRulesTable(attachedDatabase, alias);
  }
}

class TxtTocRule extends DataClass implements Insertable<TxtTocRule> {
  final int id;
  final String name;
  final String rule;

  /// 标题净化脚本（对应上游 `TxtTocRule.replacement`）
  ///
  /// 空串表示不处理。老库没有该列，迁移时补默认值。
  final String replacement;
  final String? example;
  final int serialNumber;
  final int enable;
  const TxtTocRule({
    required this.id,
    required this.name,
    required this.rule,
    required this.replacement,
    this.example,
    required this.serialNumber,
    required this.enable,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['rule'] = Variable<String>(rule);
    map['replacement'] = Variable<String>(replacement);
    if (!nullToAbsent || example != null) {
      map['example'] = Variable<String>(example);
    }
    map['serial_number'] = Variable<int>(serialNumber);
    map['enable'] = Variable<int>(enable);
    return map;
  }

  TxtTocRulesCompanion toCompanion(bool nullToAbsent) {
    return TxtTocRulesCompanion(
      id: Value(id),
      name: Value(name),
      rule: Value(rule),
      replacement: Value(replacement),
      example: example == null && nullToAbsent
          ? const Value.absent()
          : Value(example),
      serialNumber: Value(serialNumber),
      enable: Value(enable),
    );
  }

  factory TxtTocRule.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TxtTocRule(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      rule: serializer.fromJson<String>(json['rule']),
      replacement: serializer.fromJson<String>(json['replacement']),
      example: serializer.fromJson<String?>(json['example']),
      serialNumber: serializer.fromJson<int>(json['serialNumber']),
      enable: serializer.fromJson<int>(json['enable']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'rule': serializer.toJson<String>(rule),
      'replacement': serializer.toJson<String>(replacement),
      'example': serializer.toJson<String?>(example),
      'serialNumber': serializer.toJson<int>(serialNumber),
      'enable': serializer.toJson<int>(enable),
    };
  }

  TxtTocRule copyWith({
    int? id,
    String? name,
    String? rule,
    String? replacement,
    Value<String?> example = const Value.absent(),
    int? serialNumber,
    int? enable,
  }) => TxtTocRule(
    id: id ?? this.id,
    name: name ?? this.name,
    rule: rule ?? this.rule,
    replacement: replacement ?? this.replacement,
    example: example.present ? example.value : this.example,
    serialNumber: serialNumber ?? this.serialNumber,
    enable: enable ?? this.enable,
  );
  TxtTocRule copyWithCompanion(TxtTocRulesCompanion data) {
    return TxtTocRule(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      rule: data.rule.present ? data.rule.value : this.rule,
      replacement: data.replacement.present
          ? data.replacement.value
          : this.replacement,
      example: data.example.present ? data.example.value : this.example,
      serialNumber: data.serialNumber.present
          ? data.serialNumber.value
          : this.serialNumber,
      enable: data.enable.present ? data.enable.value : this.enable,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TxtTocRule(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('rule: $rule, ')
          ..write('replacement: $replacement, ')
          ..write('example: $example, ')
          ..write('serialNumber: $serialNumber, ')
          ..write('enable: $enable')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, rule, replacement, example, serialNumber, enable);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TxtTocRule &&
          other.id == this.id &&
          other.name == this.name &&
          other.rule == this.rule &&
          other.replacement == this.replacement &&
          other.example == this.example &&
          other.serialNumber == this.serialNumber &&
          other.enable == this.enable);
}

class TxtTocRulesCompanion extends UpdateCompanion<TxtTocRule> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> rule;
  final Value<String> replacement;
  final Value<String?> example;
  final Value<int> serialNumber;
  final Value<int> enable;
  const TxtTocRulesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.rule = const Value.absent(),
    this.replacement = const Value.absent(),
    this.example = const Value.absent(),
    this.serialNumber = const Value.absent(),
    this.enable = const Value.absent(),
  });
  TxtTocRulesCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required String rule,
    this.replacement = const Value.absent(),
    this.example = const Value.absent(),
    required int serialNumber,
    required int enable,
  }) : name = Value(name),
       rule = Value(rule),
       serialNumber = Value(serialNumber),
       enable = Value(enable);
  static Insertable<TxtTocRule> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? rule,
    Expression<String>? replacement,
    Expression<String>? example,
    Expression<int>? serialNumber,
    Expression<int>? enable,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (rule != null) 'rule': rule,
      if (replacement != null) 'replacement': replacement,
      if (example != null) 'example': example,
      if (serialNumber != null) 'serial_number': serialNumber,
      if (enable != null) 'enable': enable,
    });
  }

  TxtTocRulesCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? rule,
    Value<String>? replacement,
    Value<String?>? example,
    Value<int>? serialNumber,
    Value<int>? enable,
  }) {
    return TxtTocRulesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      rule: rule ?? this.rule,
      replacement: replacement ?? this.replacement,
      example: example ?? this.example,
      serialNumber: serialNumber ?? this.serialNumber,
      enable: enable ?? this.enable,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (rule.present) {
      map['rule'] = Variable<String>(rule.value);
    }
    if (replacement.present) {
      map['replacement'] = Variable<String>(replacement.value);
    }
    if (example.present) {
      map['example'] = Variable<String>(example.value);
    }
    if (serialNumber.present) {
      map['serial_number'] = Variable<int>(serialNumber.value);
    }
    if (enable.present) {
      map['enable'] = Variable<int>(enable.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TxtTocRulesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('rule: $rule, ')
          ..write('replacement: $replacement, ')
          ..write('example: $example, ')
          ..write('serialNumber: $serialNumber, ')
          ..write('enable: $enable')
          ..write(')'))
        .toString();
  }
}

class $ReadRecordsTable extends ReadRecords
    with TableInfo<$ReadRecordsTable, ReadRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReadRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookNameMeta = const VerificationMeta(
    'bookName',
  );
  @override
  late final GeneratedColumn<String> bookName = GeneratedColumn<String>(
    'book_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authorMeta = const VerificationMeta('author');
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
    'author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _readTimeMeta = const VerificationMeta(
    'readTime',
  );
  @override
  late final GeneratedColumn<int> readTime = GeneratedColumn<int>(
    'read_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastReadMeta = const VerificationMeta(
    'lastRead',
  );
  @override
  late final GeneratedColumn<int> lastRead = GeneratedColumn<int>(
    'last_read',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastChapterTitleMeta = const VerificationMeta(
    'lastChapterTitle',
  );
  @override
  late final GeneratedColumn<String> lastChapterTitle = GeneratedColumn<String>(
    'last_chapter_title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastChapterIndexMeta = const VerificationMeta(
    'lastChapterIndex',
  );
  @override
  late final GeneratedColumn<int> lastChapterIndex = GeneratedColumn<int>(
    'last_chapter_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(-1),
  );
  static const VerificationMeta _lastChapterPosMeta = const VerificationMeta(
    'lastChapterPos',
  );
  @override
  late final GeneratedColumn<int> lastChapterPos = GeneratedColumn<int>(
    'last_chapter_pos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _resolvedAuthorMeta = const VerificationMeta(
    'resolvedAuthor',
  );
  @override
  late final GeneratedColumn<String> resolvedAuthor = GeneratedColumn<String>(
    'resolved_author',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _displayBookNameMeta = const VerificationMeta(
    'displayBookName',
  );
  @override
  late final GeneratedColumn<String> displayBookName = GeneratedColumn<String>(
    'display_book_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _displayAuthorMeta = const VerificationMeta(
    'displayAuthor',
  );
  @override
  late final GeneratedColumn<String> displayAuthor = GeneratedColumn<String>(
    'display_author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _metadataEditedAtMeta = const VerificationMeta(
    'metadataEditedAt',
  );
  @override
  late final GeneratedColumn<int> metadataEditedAt = GeneratedColumn<int>(
    'metadata_edited_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    deviceId,
    bookName,
    author,
    readTime,
    lastRead,
    lastChapterTitle,
    lastChapterIndex,
    lastChapterPos,
    coverUrl,
    resolvedAuthor,
    displayBookName,
    displayAuthor,
    metadataEditedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'read_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('book_name')) {
      context.handle(
        _bookNameMeta,
        bookName.isAcceptableOrUnknown(data['book_name']!, _bookNameMeta),
      );
    } else if (isInserting) {
      context.missing(_bookNameMeta);
    }
    if (data.containsKey('author')) {
      context.handle(
        _authorMeta,
        author.isAcceptableOrUnknown(data['author']!, _authorMeta),
      );
    }
    if (data.containsKey('read_time')) {
      context.handle(
        _readTimeMeta,
        readTime.isAcceptableOrUnknown(data['read_time']!, _readTimeMeta),
      );
    }
    if (data.containsKey('last_read')) {
      context.handle(
        _lastReadMeta,
        lastRead.isAcceptableOrUnknown(data['last_read']!, _lastReadMeta),
      );
    }
    if (data.containsKey('last_chapter_title')) {
      context.handle(
        _lastChapterTitleMeta,
        lastChapterTitle.isAcceptableOrUnknown(
          data['last_chapter_title']!,
          _lastChapterTitleMeta,
        ),
      );
    }
    if (data.containsKey('last_chapter_index')) {
      context.handle(
        _lastChapterIndexMeta,
        lastChapterIndex.isAcceptableOrUnknown(
          data['last_chapter_index']!,
          _lastChapterIndexMeta,
        ),
      );
    }
    if (data.containsKey('last_chapter_pos')) {
      context.handle(
        _lastChapterPosMeta,
        lastChapterPos.isAcceptableOrUnknown(
          data['last_chapter_pos']!,
          _lastChapterPosMeta,
        ),
      );
    }
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('resolved_author')) {
      context.handle(
        _resolvedAuthorMeta,
        resolvedAuthor.isAcceptableOrUnknown(
          data['resolved_author']!,
          _resolvedAuthorMeta,
        ),
      );
    }
    if (data.containsKey('display_book_name')) {
      context.handle(
        _displayBookNameMeta,
        displayBookName.isAcceptableOrUnknown(
          data['display_book_name']!,
          _displayBookNameMeta,
        ),
      );
    }
    if (data.containsKey('display_author')) {
      context.handle(
        _displayAuthorMeta,
        displayAuthor.isAcceptableOrUnknown(
          data['display_author']!,
          _displayAuthorMeta,
        ),
      );
    }
    if (data.containsKey('metadata_edited_at')) {
      context.handle(
        _metadataEditedAtMeta,
        metadataEditedAt.isAcceptableOrUnknown(
          data['metadata_edited_at']!,
          _metadataEditedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {deviceId, bookName, author};
  @override
  ReadRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadRecord(
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      bookName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_name'],
      )!,
      author: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author'],
      )!,
      readTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read_time'],
      )!,
      lastRead: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_read'],
      )!,
      lastChapterTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_chapter_title'],
      ),
      lastChapterIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_chapter_index'],
      )!,
      lastChapterPos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_chapter_pos'],
      )!,
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      resolvedAuthor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resolved_author'],
      ),
      displayBookName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_book_name'],
      )!,
      displayAuthor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_author'],
      )!,
      metadataEditedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}metadata_edited_at'],
      )!,
    );
  }

  @override
  $ReadRecordsTable createAlias(String alias) {
    return $ReadRecordsTable(attachedDatabase, alias);
  }
}

class ReadRecord extends DataClass implements Insertable<ReadRecord> {
  final String deviceId;
  final String bookName;
  final String author;
  final int readTime;
  final int lastRead;

  /// 最后阅读章节标题（书架删书后仍可展示）
  final String? lastChapterTitle;

  /// 最后阅读章节序号，-1 表示未知
  final int lastChapterIndex;

  /// 最后阅读位置（章节内滚动偏移）
  final int lastChapterPos;

  /// 封面快照 URL
  final String? coverUrl;

  /// 旧版空作者行被首次真实阅读补齐的作者（对应上游 resolvedAuthor）
  ///
  /// 旧数据作者为 ''；用户以真实作者重读时回填该列，聚合查询据此
  /// 把空作者行归并到真实作者分组，避免同一本书拆成两行、时长被平分。
  final String? resolvedAuthor;

  /// 展示用书名（用户手动改过则与 [bookName] 不同）
  ///
  /// [bookName]/[author] 是身份键，改名只写这一列，避免同一条记录被拆成两条。
  final String displayBookName;

  /// 展示用作者（作者为空时默认取 resolvedAuthor）
  final String displayAuthor;

  /// 元数据最后编辑时间（毫秒），0 表示从未编辑
  final int metadataEditedAt;
  const ReadRecord({
    required this.deviceId,
    required this.bookName,
    required this.author,
    required this.readTime,
    required this.lastRead,
    this.lastChapterTitle,
    required this.lastChapterIndex,
    required this.lastChapterPos,
    this.coverUrl,
    this.resolvedAuthor,
    required this.displayBookName,
    required this.displayAuthor,
    required this.metadataEditedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['device_id'] = Variable<String>(deviceId);
    map['book_name'] = Variable<String>(bookName);
    map['author'] = Variable<String>(author);
    map['read_time'] = Variable<int>(readTime);
    map['last_read'] = Variable<int>(lastRead);
    if (!nullToAbsent || lastChapterTitle != null) {
      map['last_chapter_title'] = Variable<String>(lastChapterTitle);
    }
    map['last_chapter_index'] = Variable<int>(lastChapterIndex);
    map['last_chapter_pos'] = Variable<int>(lastChapterPos);
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    if (!nullToAbsent || resolvedAuthor != null) {
      map['resolved_author'] = Variable<String>(resolvedAuthor);
    }
    map['display_book_name'] = Variable<String>(displayBookName);
    map['display_author'] = Variable<String>(displayAuthor);
    map['metadata_edited_at'] = Variable<int>(metadataEditedAt);
    return map;
  }

  ReadRecordsCompanion toCompanion(bool nullToAbsent) {
    return ReadRecordsCompanion(
      deviceId: Value(deviceId),
      bookName: Value(bookName),
      author: Value(author),
      readTime: Value(readTime),
      lastRead: Value(lastRead),
      lastChapterTitle: lastChapterTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(lastChapterTitle),
      lastChapterIndex: Value(lastChapterIndex),
      lastChapterPos: Value(lastChapterPos),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      resolvedAuthor: resolvedAuthor == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedAuthor),
      displayBookName: Value(displayBookName),
      displayAuthor: Value(displayAuthor),
      metadataEditedAt: Value(metadataEditedAt),
    );
  }

  factory ReadRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadRecord(
      deviceId: serializer.fromJson<String>(json['deviceId']),
      bookName: serializer.fromJson<String>(json['bookName']),
      author: serializer.fromJson<String>(json['author']),
      readTime: serializer.fromJson<int>(json['readTime']),
      lastRead: serializer.fromJson<int>(json['lastRead']),
      lastChapterTitle: serializer.fromJson<String?>(json['lastChapterTitle']),
      lastChapterIndex: serializer.fromJson<int>(json['lastChapterIndex']),
      lastChapterPos: serializer.fromJson<int>(json['lastChapterPos']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      resolvedAuthor: serializer.fromJson<String?>(json['resolvedAuthor']),
      displayBookName: serializer.fromJson<String>(json['displayBookName']),
      displayAuthor: serializer.fromJson<String>(json['displayAuthor']),
      metadataEditedAt: serializer.fromJson<int>(json['metadataEditedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'deviceId': serializer.toJson<String>(deviceId),
      'bookName': serializer.toJson<String>(bookName),
      'author': serializer.toJson<String>(author),
      'readTime': serializer.toJson<int>(readTime),
      'lastRead': serializer.toJson<int>(lastRead),
      'lastChapterTitle': serializer.toJson<String?>(lastChapterTitle),
      'lastChapterIndex': serializer.toJson<int>(lastChapterIndex),
      'lastChapterPos': serializer.toJson<int>(lastChapterPos),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'resolvedAuthor': serializer.toJson<String?>(resolvedAuthor),
      'displayBookName': serializer.toJson<String>(displayBookName),
      'displayAuthor': serializer.toJson<String>(displayAuthor),
      'metadataEditedAt': serializer.toJson<int>(metadataEditedAt),
    };
  }

  ReadRecord copyWith({
    String? deviceId,
    String? bookName,
    String? author,
    int? readTime,
    int? lastRead,
    Value<String?> lastChapterTitle = const Value.absent(),
    int? lastChapterIndex,
    int? lastChapterPos,
    Value<String?> coverUrl = const Value.absent(),
    Value<String?> resolvedAuthor = const Value.absent(),
    String? displayBookName,
    String? displayAuthor,
    int? metadataEditedAt,
  }) => ReadRecord(
    deviceId: deviceId ?? this.deviceId,
    bookName: bookName ?? this.bookName,
    author: author ?? this.author,
    readTime: readTime ?? this.readTime,
    lastRead: lastRead ?? this.lastRead,
    lastChapterTitle: lastChapterTitle.present
        ? lastChapterTitle.value
        : this.lastChapterTitle,
    lastChapterIndex: lastChapterIndex ?? this.lastChapterIndex,
    lastChapterPos: lastChapterPos ?? this.lastChapterPos,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    resolvedAuthor: resolvedAuthor.present
        ? resolvedAuthor.value
        : this.resolvedAuthor,
    displayBookName: displayBookName ?? this.displayBookName,
    displayAuthor: displayAuthor ?? this.displayAuthor,
    metadataEditedAt: metadataEditedAt ?? this.metadataEditedAt,
  );
  ReadRecord copyWithCompanion(ReadRecordsCompanion data) {
    return ReadRecord(
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      bookName: data.bookName.present ? data.bookName.value : this.bookName,
      author: data.author.present ? data.author.value : this.author,
      readTime: data.readTime.present ? data.readTime.value : this.readTime,
      lastRead: data.lastRead.present ? data.lastRead.value : this.lastRead,
      lastChapterTitle: data.lastChapterTitle.present
          ? data.lastChapterTitle.value
          : this.lastChapterTitle,
      lastChapterIndex: data.lastChapterIndex.present
          ? data.lastChapterIndex.value
          : this.lastChapterIndex,
      lastChapterPos: data.lastChapterPos.present
          ? data.lastChapterPos.value
          : this.lastChapterPos,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      resolvedAuthor: data.resolvedAuthor.present
          ? data.resolvedAuthor.value
          : this.resolvedAuthor,
      displayBookName: data.displayBookName.present
          ? data.displayBookName.value
          : this.displayBookName,
      displayAuthor: data.displayAuthor.present
          ? data.displayAuthor.value
          : this.displayAuthor,
      metadataEditedAt: data.metadataEditedAt.present
          ? data.metadataEditedAt.value
          : this.metadataEditedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadRecord(')
          ..write('deviceId: $deviceId, ')
          ..write('bookName: $bookName, ')
          ..write('author: $author, ')
          ..write('readTime: $readTime, ')
          ..write('lastRead: $lastRead, ')
          ..write('lastChapterTitle: $lastChapterTitle, ')
          ..write('lastChapterIndex: $lastChapterIndex, ')
          ..write('lastChapterPos: $lastChapterPos, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('resolvedAuthor: $resolvedAuthor, ')
          ..write('displayBookName: $displayBookName, ')
          ..write('displayAuthor: $displayAuthor, ')
          ..write('metadataEditedAt: $metadataEditedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    deviceId,
    bookName,
    author,
    readTime,
    lastRead,
    lastChapterTitle,
    lastChapterIndex,
    lastChapterPos,
    coverUrl,
    resolvedAuthor,
    displayBookName,
    displayAuthor,
    metadataEditedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadRecord &&
          other.deviceId == this.deviceId &&
          other.bookName == this.bookName &&
          other.author == this.author &&
          other.readTime == this.readTime &&
          other.lastRead == this.lastRead &&
          other.lastChapterTitle == this.lastChapterTitle &&
          other.lastChapterIndex == this.lastChapterIndex &&
          other.lastChapterPos == this.lastChapterPos &&
          other.coverUrl == this.coverUrl &&
          other.resolvedAuthor == this.resolvedAuthor &&
          other.displayBookName == this.displayBookName &&
          other.displayAuthor == this.displayAuthor &&
          other.metadataEditedAt == this.metadataEditedAt);
}

class ReadRecordsCompanion extends UpdateCompanion<ReadRecord> {
  final Value<String> deviceId;
  final Value<String> bookName;
  final Value<String> author;
  final Value<int> readTime;
  final Value<int> lastRead;
  final Value<String?> lastChapterTitle;
  final Value<int> lastChapterIndex;
  final Value<int> lastChapterPos;
  final Value<String?> coverUrl;
  final Value<String?> resolvedAuthor;
  final Value<String> displayBookName;
  final Value<String> displayAuthor;
  final Value<int> metadataEditedAt;
  final Value<int> rowid;
  const ReadRecordsCompanion({
    this.deviceId = const Value.absent(),
    this.bookName = const Value.absent(),
    this.author = const Value.absent(),
    this.readTime = const Value.absent(),
    this.lastRead = const Value.absent(),
    this.lastChapterTitle = const Value.absent(),
    this.lastChapterIndex = const Value.absent(),
    this.lastChapterPos = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.resolvedAuthor = const Value.absent(),
    this.displayBookName = const Value.absent(),
    this.displayAuthor = const Value.absent(),
    this.metadataEditedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReadRecordsCompanion.insert({
    required String deviceId,
    required String bookName,
    this.author = const Value.absent(),
    this.readTime = const Value.absent(),
    this.lastRead = const Value.absent(),
    this.lastChapterTitle = const Value.absent(),
    this.lastChapterIndex = const Value.absent(),
    this.lastChapterPos = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.resolvedAuthor = const Value.absent(),
    this.displayBookName = const Value.absent(),
    this.displayAuthor = const Value.absent(),
    this.metadataEditedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : deviceId = Value(deviceId),
       bookName = Value(bookName);
  static Insertable<ReadRecord> custom({
    Expression<String>? deviceId,
    Expression<String>? bookName,
    Expression<String>? author,
    Expression<int>? readTime,
    Expression<int>? lastRead,
    Expression<String>? lastChapterTitle,
    Expression<int>? lastChapterIndex,
    Expression<int>? lastChapterPos,
    Expression<String>? coverUrl,
    Expression<String>? resolvedAuthor,
    Expression<String>? displayBookName,
    Expression<String>? displayAuthor,
    Expression<int>? metadataEditedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (deviceId != null) 'device_id': deviceId,
      if (bookName != null) 'book_name': bookName,
      if (author != null) 'author': author,
      if (readTime != null) 'read_time': readTime,
      if (lastRead != null) 'last_read': lastRead,
      if (lastChapterTitle != null) 'last_chapter_title': lastChapterTitle,
      if (lastChapterIndex != null) 'last_chapter_index': lastChapterIndex,
      if (lastChapterPos != null) 'last_chapter_pos': lastChapterPos,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (resolvedAuthor != null) 'resolved_author': resolvedAuthor,
      if (displayBookName != null) 'display_book_name': displayBookName,
      if (displayAuthor != null) 'display_author': displayAuthor,
      if (metadataEditedAt != null) 'metadata_edited_at': metadataEditedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReadRecordsCompanion copyWith({
    Value<String>? deviceId,
    Value<String>? bookName,
    Value<String>? author,
    Value<int>? readTime,
    Value<int>? lastRead,
    Value<String?>? lastChapterTitle,
    Value<int>? lastChapterIndex,
    Value<int>? lastChapterPos,
    Value<String?>? coverUrl,
    Value<String?>? resolvedAuthor,
    Value<String>? displayBookName,
    Value<String>? displayAuthor,
    Value<int>? metadataEditedAt,
    Value<int>? rowid,
  }) {
    return ReadRecordsCompanion(
      deviceId: deviceId ?? this.deviceId,
      bookName: bookName ?? this.bookName,
      author: author ?? this.author,
      readTime: readTime ?? this.readTime,
      lastRead: lastRead ?? this.lastRead,
      lastChapterTitle: lastChapterTitle ?? this.lastChapterTitle,
      lastChapterIndex: lastChapterIndex ?? this.lastChapterIndex,
      lastChapterPos: lastChapterPos ?? this.lastChapterPos,
      coverUrl: coverUrl ?? this.coverUrl,
      resolvedAuthor: resolvedAuthor ?? this.resolvedAuthor,
      displayBookName: displayBookName ?? this.displayBookName,
      displayAuthor: displayAuthor ?? this.displayAuthor,
      metadataEditedAt: metadataEditedAt ?? this.metadataEditedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (bookName.present) {
      map['book_name'] = Variable<String>(bookName.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (readTime.present) {
      map['read_time'] = Variable<int>(readTime.value);
    }
    if (lastRead.present) {
      map['last_read'] = Variable<int>(lastRead.value);
    }
    if (lastChapterTitle.present) {
      map['last_chapter_title'] = Variable<String>(lastChapterTitle.value);
    }
    if (lastChapterIndex.present) {
      map['last_chapter_index'] = Variable<int>(lastChapterIndex.value);
    }
    if (lastChapterPos.present) {
      map['last_chapter_pos'] = Variable<int>(lastChapterPos.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (resolvedAuthor.present) {
      map['resolved_author'] = Variable<String>(resolvedAuthor.value);
    }
    if (displayBookName.present) {
      map['display_book_name'] = Variable<String>(displayBookName.value);
    }
    if (displayAuthor.present) {
      map['display_author'] = Variable<String>(displayAuthor.value);
    }
    if (metadataEditedAt.present) {
      map['metadata_edited_at'] = Variable<int>(metadataEditedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadRecordsCompanion(')
          ..write('deviceId: $deviceId, ')
          ..write('bookName: $bookName, ')
          ..write('author: $author, ')
          ..write('readTime: $readTime, ')
          ..write('lastRead: $lastRead, ')
          ..write('lastChapterTitle: $lastChapterTitle, ')
          ..write('lastChapterIndex: $lastChapterIndex, ')
          ..write('lastChapterPos: $lastChapterPos, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('resolvedAuthor: $resolvedAuthor, ')
          ..write('displayBookName: $displayBookName, ')
          ..write('displayAuthor: $displayAuthor, ')
          ..write('metadataEditedAt: $metadataEditedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HttpTTSTable extends HttpTTS with TableInfo<$HttpTTSTable, HttpTTSData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HttpTTSTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentTypeMeta = const VerificationMeta(
    'contentType',
  );
  @override
  late final GeneratedColumn<String> contentType = GeneratedColumn<String>(
    'content_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _concurrentRateMeta = const VerificationMeta(
    'concurrentRate',
  );
  @override
  late final GeneratedColumn<String> concurrentRate = GeneratedColumn<String>(
    'concurrent_rate',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('0'),
  );
  static const VerificationMeta _loginUrlMeta = const VerificationMeta(
    'loginUrl',
  );
  @override
  late final GeneratedColumn<String> loginUrl = GeneratedColumn<String>(
    'login_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginUiMeta = const VerificationMeta(
    'loginUi',
  );
  @override
  late final GeneratedColumn<String> loginUi = GeneratedColumn<String>(
    'login_ui',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _headerMeta = const VerificationMeta('header');
  @override
  late final GeneratedColumn<String> header = GeneratedColumn<String>(
    'header',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _jsLibMeta = const VerificationMeta('jsLib');
  @override
  late final GeneratedColumn<String> jsLib = GeneratedColumn<String>(
    'js_lib',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledCookieJarMeta = const VerificationMeta(
    'enabledCookieJar',
  );
  @override
  late final GeneratedColumn<int> enabledCookieJar = GeneratedColumn<int>(
    'enabled_cookie_jar',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _loginCheckJsMeta = const VerificationMeta(
    'loginCheckJs',
  );
  @override
  late final GeneratedColumn<String> loginCheckJs = GeneratedColumn<String>(
    'login_check_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastUpdateTimeMeta = const VerificationMeta(
    'lastUpdateTime',
  );
  @override
  late final GeneratedColumn<int> lastUpdateTime = GeneratedColumn<int>(
    'last_update_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    url,
    contentType,
    concurrentRate,
    loginUrl,
    loginUi,
    header,
    jsLib,
    enabledCookieJar,
    loginCheckJs,
    lastUpdateTime,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'http_t_t_s';
  @override
  VerificationContext validateIntegrity(
    Insertable<HttpTTSData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('content_type')) {
      context.handle(
        _contentTypeMeta,
        contentType.isAcceptableOrUnknown(
          data['content_type']!,
          _contentTypeMeta,
        ),
      );
    }
    if (data.containsKey('concurrent_rate')) {
      context.handle(
        _concurrentRateMeta,
        concurrentRate.isAcceptableOrUnknown(
          data['concurrent_rate']!,
          _concurrentRateMeta,
        ),
      );
    }
    if (data.containsKey('login_url')) {
      context.handle(
        _loginUrlMeta,
        loginUrl.isAcceptableOrUnknown(data['login_url']!, _loginUrlMeta),
      );
    }
    if (data.containsKey('login_ui')) {
      context.handle(
        _loginUiMeta,
        loginUi.isAcceptableOrUnknown(data['login_ui']!, _loginUiMeta),
      );
    }
    if (data.containsKey('header')) {
      context.handle(
        _headerMeta,
        header.isAcceptableOrUnknown(data['header']!, _headerMeta),
      );
    }
    if (data.containsKey('js_lib')) {
      context.handle(
        _jsLibMeta,
        jsLib.isAcceptableOrUnknown(data['js_lib']!, _jsLibMeta),
      );
    }
    if (data.containsKey('enabled_cookie_jar')) {
      context.handle(
        _enabledCookieJarMeta,
        enabledCookieJar.isAcceptableOrUnknown(
          data['enabled_cookie_jar']!,
          _enabledCookieJarMeta,
        ),
      );
    }
    if (data.containsKey('login_check_js')) {
      context.handle(
        _loginCheckJsMeta,
        loginCheckJs.isAcceptableOrUnknown(
          data['login_check_js']!,
          _loginCheckJsMeta,
        ),
      );
    }
    if (data.containsKey('last_update_time')) {
      context.handle(
        _lastUpdateTimeMeta,
        lastUpdateTime.isAcceptableOrUnknown(
          data['last_update_time']!,
          _lastUpdateTimeMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  HttpTTSData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HttpTTSData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      contentType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_type'],
      ),
      concurrentRate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}concurrent_rate'],
      ),
      loginUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_url'],
      ),
      loginUi: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_ui'],
      ),
      header: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}header'],
      ),
      jsLib: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}js_lib'],
      ),
      enabledCookieJar: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enabled_cookie_jar'],
      ),
      loginCheckJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_check_js'],
      ),
      lastUpdateTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_update_time'],
      )!,
    );
  }

  @override
  $HttpTTSTable createAlias(String alias) {
    return $HttpTTSTable(attachedDatabase, alias);
  }
}

class HttpTTSData extends DataClass implements Insertable<HttpTTSData> {
  final int id;
  final String name;
  final String url;
  final String? contentType;
  final String? concurrentRate;
  final String? loginUrl;
  final String? loginUi;
  final String? header;
  final String? jsLib;
  final int? enabledCookieJar;
  final String? loginCheckJs;
  final int lastUpdateTime;
  const HttpTTSData({
    required this.id,
    required this.name,
    required this.url,
    this.contentType,
    this.concurrentRate,
    this.loginUrl,
    this.loginUi,
    this.header,
    this.jsLib,
    this.enabledCookieJar,
    this.loginCheckJs,
    required this.lastUpdateTime,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['url'] = Variable<String>(url);
    if (!nullToAbsent || contentType != null) {
      map['content_type'] = Variable<String>(contentType);
    }
    if (!nullToAbsent || concurrentRate != null) {
      map['concurrent_rate'] = Variable<String>(concurrentRate);
    }
    if (!nullToAbsent || loginUrl != null) {
      map['login_url'] = Variable<String>(loginUrl);
    }
    if (!nullToAbsent || loginUi != null) {
      map['login_ui'] = Variable<String>(loginUi);
    }
    if (!nullToAbsent || header != null) {
      map['header'] = Variable<String>(header);
    }
    if (!nullToAbsent || jsLib != null) {
      map['js_lib'] = Variable<String>(jsLib);
    }
    if (!nullToAbsent || enabledCookieJar != null) {
      map['enabled_cookie_jar'] = Variable<int>(enabledCookieJar);
    }
    if (!nullToAbsent || loginCheckJs != null) {
      map['login_check_js'] = Variable<String>(loginCheckJs);
    }
    map['last_update_time'] = Variable<int>(lastUpdateTime);
    return map;
  }

  HttpTTSCompanion toCompanion(bool nullToAbsent) {
    return HttpTTSCompanion(
      id: Value(id),
      name: Value(name),
      url: Value(url),
      contentType: contentType == null && nullToAbsent
          ? const Value.absent()
          : Value(contentType),
      concurrentRate: concurrentRate == null && nullToAbsent
          ? const Value.absent()
          : Value(concurrentRate),
      loginUrl: loginUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUrl),
      loginUi: loginUi == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUi),
      header: header == null && nullToAbsent
          ? const Value.absent()
          : Value(header),
      jsLib: jsLib == null && nullToAbsent
          ? const Value.absent()
          : Value(jsLib),
      enabledCookieJar: enabledCookieJar == null && nullToAbsent
          ? const Value.absent()
          : Value(enabledCookieJar),
      loginCheckJs: loginCheckJs == null && nullToAbsent
          ? const Value.absent()
          : Value(loginCheckJs),
      lastUpdateTime: Value(lastUpdateTime),
    );
  }

  factory HttpTTSData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HttpTTSData(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      url: serializer.fromJson<String>(json['url']),
      contentType: serializer.fromJson<String?>(json['contentType']),
      concurrentRate: serializer.fromJson<String?>(json['concurrentRate']),
      loginUrl: serializer.fromJson<String?>(json['loginUrl']),
      loginUi: serializer.fromJson<String?>(json['loginUi']),
      header: serializer.fromJson<String?>(json['header']),
      jsLib: serializer.fromJson<String?>(json['jsLib']),
      enabledCookieJar: serializer.fromJson<int?>(json['enabledCookieJar']),
      loginCheckJs: serializer.fromJson<String?>(json['loginCheckJs']),
      lastUpdateTime: serializer.fromJson<int>(json['lastUpdateTime']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'url': serializer.toJson<String>(url),
      'contentType': serializer.toJson<String?>(contentType),
      'concurrentRate': serializer.toJson<String?>(concurrentRate),
      'loginUrl': serializer.toJson<String?>(loginUrl),
      'loginUi': serializer.toJson<String?>(loginUi),
      'header': serializer.toJson<String?>(header),
      'jsLib': serializer.toJson<String?>(jsLib),
      'enabledCookieJar': serializer.toJson<int?>(enabledCookieJar),
      'loginCheckJs': serializer.toJson<String?>(loginCheckJs),
      'lastUpdateTime': serializer.toJson<int>(lastUpdateTime),
    };
  }

  HttpTTSData copyWith({
    int? id,
    String? name,
    String? url,
    Value<String?> contentType = const Value.absent(),
    Value<String?> concurrentRate = const Value.absent(),
    Value<String?> loginUrl = const Value.absent(),
    Value<String?> loginUi = const Value.absent(),
    Value<String?> header = const Value.absent(),
    Value<String?> jsLib = const Value.absent(),
    Value<int?> enabledCookieJar = const Value.absent(),
    Value<String?> loginCheckJs = const Value.absent(),
    int? lastUpdateTime,
  }) => HttpTTSData(
    id: id ?? this.id,
    name: name ?? this.name,
    url: url ?? this.url,
    contentType: contentType.present ? contentType.value : this.contentType,
    concurrentRate: concurrentRate.present
        ? concurrentRate.value
        : this.concurrentRate,
    loginUrl: loginUrl.present ? loginUrl.value : this.loginUrl,
    loginUi: loginUi.present ? loginUi.value : this.loginUi,
    header: header.present ? header.value : this.header,
    jsLib: jsLib.present ? jsLib.value : this.jsLib,
    enabledCookieJar: enabledCookieJar.present
        ? enabledCookieJar.value
        : this.enabledCookieJar,
    loginCheckJs: loginCheckJs.present ? loginCheckJs.value : this.loginCheckJs,
    lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
  );
  HttpTTSData copyWithCompanion(HttpTTSCompanion data) {
    return HttpTTSData(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      url: data.url.present ? data.url.value : this.url,
      contentType: data.contentType.present
          ? data.contentType.value
          : this.contentType,
      concurrentRate: data.concurrentRate.present
          ? data.concurrentRate.value
          : this.concurrentRate,
      loginUrl: data.loginUrl.present ? data.loginUrl.value : this.loginUrl,
      loginUi: data.loginUi.present ? data.loginUi.value : this.loginUi,
      header: data.header.present ? data.header.value : this.header,
      jsLib: data.jsLib.present ? data.jsLib.value : this.jsLib,
      enabledCookieJar: data.enabledCookieJar.present
          ? data.enabledCookieJar.value
          : this.enabledCookieJar,
      loginCheckJs: data.loginCheckJs.present
          ? data.loginCheckJs.value
          : this.loginCheckJs,
      lastUpdateTime: data.lastUpdateTime.present
          ? data.lastUpdateTime.value
          : this.lastUpdateTime,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HttpTTSData(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('url: $url, ')
          ..write('contentType: $contentType, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('loginUi: $loginUi, ')
          ..write('header: $header, ')
          ..write('jsLib: $jsLib, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('loginCheckJs: $loginCheckJs, ')
          ..write('lastUpdateTime: $lastUpdateTime')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    url,
    contentType,
    concurrentRate,
    loginUrl,
    loginUi,
    header,
    jsLib,
    enabledCookieJar,
    loginCheckJs,
    lastUpdateTime,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HttpTTSData &&
          other.id == this.id &&
          other.name == this.name &&
          other.url == this.url &&
          other.contentType == this.contentType &&
          other.concurrentRate == this.concurrentRate &&
          other.loginUrl == this.loginUrl &&
          other.loginUi == this.loginUi &&
          other.header == this.header &&
          other.jsLib == this.jsLib &&
          other.enabledCookieJar == this.enabledCookieJar &&
          other.loginCheckJs == this.loginCheckJs &&
          other.lastUpdateTime == this.lastUpdateTime);
}

class HttpTTSCompanion extends UpdateCompanion<HttpTTSData> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> url;
  final Value<String?> contentType;
  final Value<String?> concurrentRate;
  final Value<String?> loginUrl;
  final Value<String?> loginUi;
  final Value<String?> header;
  final Value<String?> jsLib;
  final Value<int?> enabledCookieJar;
  final Value<String?> loginCheckJs;
  final Value<int> lastUpdateTime;
  const HttpTTSCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.url = const Value.absent(),
    this.contentType = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.loginUi = const Value.absent(),
    this.header = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.loginCheckJs = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
  });
  HttpTTSCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required String url,
    this.contentType = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.loginUi = const Value.absent(),
    this.header = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.loginCheckJs = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
  }) : name = Value(name),
       url = Value(url);
  static Insertable<HttpTTSData> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? url,
    Expression<String>? contentType,
    Expression<String>? concurrentRate,
    Expression<String>? loginUrl,
    Expression<String>? loginUi,
    Expression<String>? header,
    Expression<String>? jsLib,
    Expression<int>? enabledCookieJar,
    Expression<String>? loginCheckJs,
    Expression<int>? lastUpdateTime,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (url != null) 'url': url,
      if (contentType != null) 'content_type': contentType,
      if (concurrentRate != null) 'concurrent_rate': concurrentRate,
      if (loginUrl != null) 'login_url': loginUrl,
      if (loginUi != null) 'login_ui': loginUi,
      if (header != null) 'header': header,
      if (jsLib != null) 'js_lib': jsLib,
      if (enabledCookieJar != null) 'enabled_cookie_jar': enabledCookieJar,
      if (loginCheckJs != null) 'login_check_js': loginCheckJs,
      if (lastUpdateTime != null) 'last_update_time': lastUpdateTime,
    });
  }

  HttpTTSCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? url,
    Value<String?>? contentType,
    Value<String?>? concurrentRate,
    Value<String?>? loginUrl,
    Value<String?>? loginUi,
    Value<String?>? header,
    Value<String?>? jsLib,
    Value<int?>? enabledCookieJar,
    Value<String?>? loginCheckJs,
    Value<int>? lastUpdateTime,
  }) {
    return HttpTTSCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      url: url ?? this.url,
      contentType: contentType ?? this.contentType,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      loginUrl: loginUrl ?? this.loginUrl,
      loginUi: loginUi ?? this.loginUi,
      header: header ?? this.header,
      jsLib: jsLib ?? this.jsLib,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      loginCheckJs: loginCheckJs ?? this.loginCheckJs,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (contentType.present) {
      map['content_type'] = Variable<String>(contentType.value);
    }
    if (concurrentRate.present) {
      map['concurrent_rate'] = Variable<String>(concurrentRate.value);
    }
    if (loginUrl.present) {
      map['login_url'] = Variable<String>(loginUrl.value);
    }
    if (loginUi.present) {
      map['login_ui'] = Variable<String>(loginUi.value);
    }
    if (header.present) {
      map['header'] = Variable<String>(header.value);
    }
    if (jsLib.present) {
      map['js_lib'] = Variable<String>(jsLib.value);
    }
    if (enabledCookieJar.present) {
      map['enabled_cookie_jar'] = Variable<int>(enabledCookieJar.value);
    }
    if (loginCheckJs.present) {
      map['login_check_js'] = Variable<String>(loginCheckJs.value);
    }
    if (lastUpdateTime.present) {
      map['last_update_time'] = Variable<int>(lastUpdateTime.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HttpTTSCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('url: $url, ')
          ..write('contentType: $contentType, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('loginUi: $loginUi, ')
          ..write('header: $header, ')
          ..write('jsLib: $jsLib, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('loginCheckJs: $loginCheckJs, ')
          ..write('lastUpdateTime: $lastUpdateTime')
          ..write(')'))
        .toString();
  }
}

class $CachesTable extends Caches with TableInfo<$CachesTable, Cache> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deadlineMeta = const VerificationMeta(
    'deadline',
  );
  @override
  late final GeneratedColumn<int> deadline = GeneratedColumn<int>(
    'deadline',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value, deadline];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'caches';
  @override
  VerificationContext validateIntegrity(
    Insertable<Cache> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    }
    if (data.containsKey('deadline')) {
      context.handle(
        _deadlineMeta,
        deadline.isAcceptableOrUnknown(data['deadline']!, _deadlineMeta),
      );
    } else if (isInserting) {
      context.missing(_deadlineMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  Cache map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Cache(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      ),
      deadline: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deadline'],
      )!,
    );
  }

  @override
  $CachesTable createAlias(String alias) {
    return $CachesTable(attachedDatabase, alias);
  }
}

class Cache extends DataClass implements Insertable<Cache> {
  final String key;
  final String? value;
  final int deadline;
  const Cache({required this.key, this.value, required this.deadline});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    if (!nullToAbsent || value != null) {
      map['value'] = Variable<String>(value);
    }
    map['deadline'] = Variable<int>(deadline);
    return map;
  }

  CachesCompanion toCompanion(bool nullToAbsent) {
    return CachesCompanion(
      key: Value(key),
      value: value == null && nullToAbsent
          ? const Value.absent()
          : Value(value),
      deadline: Value(deadline),
    );
  }

  factory Cache.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Cache(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String?>(json['value']),
      deadline: serializer.fromJson<int>(json['deadline']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String?>(value),
      'deadline': serializer.toJson<int>(deadline),
    };
  }

  Cache copyWith({
    String? key,
    Value<String?> value = const Value.absent(),
    int? deadline,
  }) => Cache(
    key: key ?? this.key,
    value: value.present ? value.value : this.value,
    deadline: deadline ?? this.deadline,
  );
  Cache copyWithCompanion(CachesCompanion data) {
    return Cache(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      deadline: data.deadline.present ? data.deadline.value : this.deadline,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Cache(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('deadline: $deadline')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value, deadline);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Cache &&
          other.key == this.key &&
          other.value == this.value &&
          other.deadline == this.deadline);
}

class CachesCompanion extends UpdateCompanion<Cache> {
  final Value<String> key;
  final Value<String?> value;
  final Value<int> deadline;
  final Value<int> rowid;
  const CachesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.deadline = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachesCompanion.insert({
    required String key,
    this.value = const Value.absent(),
    required int deadline,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       deadline = Value(deadline);
  static Insertable<Cache> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? deadline,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (deadline != null) 'deadline': deadline,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachesCompanion copyWith({
    Value<String>? key,
    Value<String?>? value,
    Value<int>? deadline,
    Value<int>? rowid,
  }) {
    return CachesCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      deadline: deadline ?? this.deadline,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (deadline.present) {
      map['deadline'] = Variable<int>(deadline.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('deadline: $deadline, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RuleSubsTable extends RuleSubs with TableInfo<$RuleSubsTable, RuleSub> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RuleSubsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<int> type = GeneratedColumn<int>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _customOrderMeta = const VerificationMeta(
    'customOrder',
  );
  @override
  late final GeneratedColumn<int> customOrder = GeneratedColumn<int>(
    'custom_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _autoUpdateMeta = const VerificationMeta(
    'autoUpdate',
  );
  @override
  late final GeneratedColumn<int> autoUpdate = GeneratedColumn<int>(
    'auto_update',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updateMeta = const VerificationMeta('update');
  @override
  late final GeneratedColumn<int> update = GeneratedColumn<int>(
    'update',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updateIntervalMeta = const VerificationMeta(
    'updateInterval',
  );
  @override
  late final GeneratedColumn<int> updateInterval = GeneratedColumn<int>(
    'update_interval',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _silentUpdateMeta = const VerificationMeta(
    'silentUpdate',
  );
  @override
  late final GeneratedColumn<int> silentUpdate = GeneratedColumn<int>(
    'silent_update',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _jsMeta = const VerificationMeta('js');
  @override
  late final GeneratedColumn<String> js = GeneratedColumn<String>(
    'js',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _showRuleMeta = const VerificationMeta(
    'showRule',
  );
  @override
  late final GeneratedColumn<String> showRule = GeneratedColumn<String>(
    'show_rule',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceUrlMeta = const VerificationMeta(
    'sourceUrl',
  );
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
    'source_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    url,
    type,
    customOrder,
    autoUpdate,
    update,
    updateInterval,
    silentUpdate,
    js,
    showRule,
    sourceUrl,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rule_subs';
  @override
  VerificationContext validateIntegrity(
    Insertable<RuleSub> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('custom_order')) {
      context.handle(
        _customOrderMeta,
        customOrder.isAcceptableOrUnknown(
          data['custom_order']!,
          _customOrderMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_customOrderMeta);
    }
    if (data.containsKey('auto_update')) {
      context.handle(
        _autoUpdateMeta,
        autoUpdate.isAcceptableOrUnknown(data['auto_update']!, _autoUpdateMeta),
      );
    } else if (isInserting) {
      context.missing(_autoUpdateMeta);
    }
    if (data.containsKey('update')) {
      context.handle(
        _updateMeta,
        update.isAcceptableOrUnknown(data['update']!, _updateMeta),
      );
    } else if (isInserting) {
      context.missing(_updateMeta);
    }
    if (data.containsKey('update_interval')) {
      context.handle(
        _updateIntervalMeta,
        updateInterval.isAcceptableOrUnknown(
          data['update_interval']!,
          _updateIntervalMeta,
        ),
      );
    }
    if (data.containsKey('silent_update')) {
      context.handle(
        _silentUpdateMeta,
        silentUpdate.isAcceptableOrUnknown(
          data['silent_update']!,
          _silentUpdateMeta,
        ),
      );
    }
    if (data.containsKey('js')) {
      context.handle(_jsMeta, js.isAcceptableOrUnknown(data['js']!, _jsMeta));
    }
    if (data.containsKey('show_rule')) {
      context.handle(
        _showRuleMeta,
        showRule.isAcceptableOrUnknown(data['show_rule']!, _showRuleMeta),
      );
    }
    if (data.containsKey('source_url')) {
      context.handle(
        _sourceUrlMeta,
        sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RuleSub map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RuleSub(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}type'],
      )!,
      customOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_order'],
      )!,
      autoUpdate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}auto_update'],
      )!,
      update: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}update'],
      )!,
      updateInterval: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}update_interval'],
      )!,
      silentUpdate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}silent_update'],
      )!,
      js: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}js'],
      )!,
      showRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}show_rule'],
      ),
      sourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_url'],
      )!,
    );
  }

  @override
  $RuleSubsTable createAlias(String alias) {
    return $RuleSubsTable(attachedDatabase, alias);
  }
}

class RuleSub extends DataClass implements Insertable<RuleSub> {
  final int id;
  final String name;
  final String url;
  final int type;
  final int customOrder;
  final int autoUpdate;
  final int update;

  /// 更新间隔
  final int updateInterval;

  /// 静默更新（不弹导入界面）
  final int silentUpdate;
  final String js;
  final String? showRule;
  final String sourceUrl;
  const RuleSub({
    required this.id,
    required this.name,
    required this.url,
    required this.type,
    required this.customOrder,
    required this.autoUpdate,
    required this.update,
    required this.updateInterval,
    required this.silentUpdate,
    required this.js,
    this.showRule,
    required this.sourceUrl,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['url'] = Variable<String>(url);
    map['type'] = Variable<int>(type);
    map['custom_order'] = Variable<int>(customOrder);
    map['auto_update'] = Variable<int>(autoUpdate);
    map['update'] = Variable<int>(update);
    map['update_interval'] = Variable<int>(updateInterval);
    map['silent_update'] = Variable<int>(silentUpdate);
    map['js'] = Variable<String>(js);
    if (!nullToAbsent || showRule != null) {
      map['show_rule'] = Variable<String>(showRule);
    }
    map['source_url'] = Variable<String>(sourceUrl);
    return map;
  }

  RuleSubsCompanion toCompanion(bool nullToAbsent) {
    return RuleSubsCompanion(
      id: Value(id),
      name: Value(name),
      url: Value(url),
      type: Value(type),
      customOrder: Value(customOrder),
      autoUpdate: Value(autoUpdate),
      update: Value(update),
      updateInterval: Value(updateInterval),
      silentUpdate: Value(silentUpdate),
      js: Value(js),
      showRule: showRule == null && nullToAbsent
          ? const Value.absent()
          : Value(showRule),
      sourceUrl: Value(sourceUrl),
    );
  }

  factory RuleSub.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RuleSub(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      url: serializer.fromJson<String>(json['url']),
      type: serializer.fromJson<int>(json['type']),
      customOrder: serializer.fromJson<int>(json['customOrder']),
      autoUpdate: serializer.fromJson<int>(json['autoUpdate']),
      update: serializer.fromJson<int>(json['update']),
      updateInterval: serializer.fromJson<int>(json['updateInterval']),
      silentUpdate: serializer.fromJson<int>(json['silentUpdate']),
      js: serializer.fromJson<String>(json['js']),
      showRule: serializer.fromJson<String?>(json['showRule']),
      sourceUrl: serializer.fromJson<String>(json['sourceUrl']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'url': serializer.toJson<String>(url),
      'type': serializer.toJson<int>(type),
      'customOrder': serializer.toJson<int>(customOrder),
      'autoUpdate': serializer.toJson<int>(autoUpdate),
      'update': serializer.toJson<int>(update),
      'updateInterval': serializer.toJson<int>(updateInterval),
      'silentUpdate': serializer.toJson<int>(silentUpdate),
      'js': serializer.toJson<String>(js),
      'showRule': serializer.toJson<String?>(showRule),
      'sourceUrl': serializer.toJson<String>(sourceUrl),
    };
  }

  RuleSub copyWith({
    int? id,
    String? name,
    String? url,
    int? type,
    int? customOrder,
    int? autoUpdate,
    int? update,
    int? updateInterval,
    int? silentUpdate,
    String? js,
    Value<String?> showRule = const Value.absent(),
    String? sourceUrl,
  }) => RuleSub(
    id: id ?? this.id,
    name: name ?? this.name,
    url: url ?? this.url,
    type: type ?? this.type,
    customOrder: customOrder ?? this.customOrder,
    autoUpdate: autoUpdate ?? this.autoUpdate,
    update: update ?? this.update,
    updateInterval: updateInterval ?? this.updateInterval,
    silentUpdate: silentUpdate ?? this.silentUpdate,
    js: js ?? this.js,
    showRule: showRule.present ? showRule.value : this.showRule,
    sourceUrl: sourceUrl ?? this.sourceUrl,
  );
  RuleSub copyWithCompanion(RuleSubsCompanion data) {
    return RuleSub(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      url: data.url.present ? data.url.value : this.url,
      type: data.type.present ? data.type.value : this.type,
      customOrder: data.customOrder.present
          ? data.customOrder.value
          : this.customOrder,
      autoUpdate: data.autoUpdate.present
          ? data.autoUpdate.value
          : this.autoUpdate,
      update: data.update.present ? data.update.value : this.update,
      updateInterval: data.updateInterval.present
          ? data.updateInterval.value
          : this.updateInterval,
      silentUpdate: data.silentUpdate.present
          ? data.silentUpdate.value
          : this.silentUpdate,
      js: data.js.present ? data.js.value : this.js,
      showRule: data.showRule.present ? data.showRule.value : this.showRule,
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RuleSub(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('url: $url, ')
          ..write('type: $type, ')
          ..write('customOrder: $customOrder, ')
          ..write('autoUpdate: $autoUpdate, ')
          ..write('update: $update, ')
          ..write('updateInterval: $updateInterval, ')
          ..write('silentUpdate: $silentUpdate, ')
          ..write('js: $js, ')
          ..write('showRule: $showRule, ')
          ..write('sourceUrl: $sourceUrl')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    url,
    type,
    customOrder,
    autoUpdate,
    update,
    updateInterval,
    silentUpdate,
    js,
    showRule,
    sourceUrl,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RuleSub &&
          other.id == this.id &&
          other.name == this.name &&
          other.url == this.url &&
          other.type == this.type &&
          other.customOrder == this.customOrder &&
          other.autoUpdate == this.autoUpdate &&
          other.update == this.update &&
          other.updateInterval == this.updateInterval &&
          other.silentUpdate == this.silentUpdate &&
          other.js == this.js &&
          other.showRule == this.showRule &&
          other.sourceUrl == this.sourceUrl);
}

class RuleSubsCompanion extends UpdateCompanion<RuleSub> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> url;
  final Value<int> type;
  final Value<int> customOrder;
  final Value<int> autoUpdate;
  final Value<int> update;
  final Value<int> updateInterval;
  final Value<int> silentUpdate;
  final Value<String> js;
  final Value<String?> showRule;
  final Value<String> sourceUrl;
  const RuleSubsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.url = const Value.absent(),
    this.type = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.autoUpdate = const Value.absent(),
    this.update = const Value.absent(),
    this.updateInterval = const Value.absent(),
    this.silentUpdate = const Value.absent(),
    this.js = const Value.absent(),
    this.showRule = const Value.absent(),
    this.sourceUrl = const Value.absent(),
  });
  RuleSubsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required String url,
    required int type,
    required int customOrder,
    required int autoUpdate,
    required int update,
    this.updateInterval = const Value.absent(),
    this.silentUpdate = const Value.absent(),
    this.js = const Value.absent(),
    this.showRule = const Value.absent(),
    this.sourceUrl = const Value.absent(),
  }) : name = Value(name),
       url = Value(url),
       type = Value(type),
       customOrder = Value(customOrder),
       autoUpdate = Value(autoUpdate),
       update = Value(update);
  static Insertable<RuleSub> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? url,
    Expression<int>? type,
    Expression<int>? customOrder,
    Expression<int>? autoUpdate,
    Expression<int>? update,
    Expression<int>? updateInterval,
    Expression<int>? silentUpdate,
    Expression<String>? js,
    Expression<String>? showRule,
    Expression<String>? sourceUrl,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (url != null) 'url': url,
      if (type != null) 'type': type,
      if (customOrder != null) 'custom_order': customOrder,
      if (autoUpdate != null) 'auto_update': autoUpdate,
      if (update != null) 'update': update,
      if (updateInterval != null) 'update_interval': updateInterval,
      if (silentUpdate != null) 'silent_update': silentUpdate,
      if (js != null) 'js': js,
      if (showRule != null) 'show_rule': showRule,
      if (sourceUrl != null) 'source_url': sourceUrl,
    });
  }

  RuleSubsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? url,
    Value<int>? type,
    Value<int>? customOrder,
    Value<int>? autoUpdate,
    Value<int>? update,
    Value<int>? updateInterval,
    Value<int>? silentUpdate,
    Value<String>? js,
    Value<String?>? showRule,
    Value<String>? sourceUrl,
  }) {
    return RuleSubsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      url: url ?? this.url,
      type: type ?? this.type,
      customOrder: customOrder ?? this.customOrder,
      autoUpdate: autoUpdate ?? this.autoUpdate,
      update: update ?? this.update,
      updateInterval: updateInterval ?? this.updateInterval,
      silentUpdate: silentUpdate ?? this.silentUpdate,
      js: js ?? this.js,
      showRule: showRule ?? this.showRule,
      sourceUrl: sourceUrl ?? this.sourceUrl,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (type.present) {
      map['type'] = Variable<int>(type.value);
    }
    if (customOrder.present) {
      map['custom_order'] = Variable<int>(customOrder.value);
    }
    if (autoUpdate.present) {
      map['auto_update'] = Variable<int>(autoUpdate.value);
    }
    if (update.present) {
      map['update'] = Variable<int>(update.value);
    }
    if (updateInterval.present) {
      map['update_interval'] = Variable<int>(updateInterval.value);
    }
    if (silentUpdate.present) {
      map['silent_update'] = Variable<int>(silentUpdate.value);
    }
    if (js.present) {
      map['js'] = Variable<String>(js.value);
    }
    if (showRule.present) {
      map['show_rule'] = Variable<String>(showRule.value);
    }
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RuleSubsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('url: $url, ')
          ..write('type: $type, ')
          ..write('customOrder: $customOrder, ')
          ..write('autoUpdate: $autoUpdate, ')
          ..write('update: $update, ')
          ..write('updateInterval: $updateInterval, ')
          ..write('silentUpdate: $silentUpdate, ')
          ..write('js: $js, ')
          ..write('showRule: $showRule, ')
          ..write('sourceUrl: $sourceUrl')
          ..write(')'))
        .toString();
  }
}

class $DictRulesTable extends DictRules
    with TableInfo<$DictRulesTable, DictRule> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DictRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _urlRuleMeta = const VerificationMeta(
    'urlRule',
  );
  @override
  late final GeneratedColumn<String> urlRule = GeneratedColumn<String>(
    'url_rule',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _showRuleMeta = const VerificationMeta(
    'showRule',
  );
  @override
  late final GeneratedColumn<String> showRule = GeneratedColumn<String>(
    'show_rule',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<int> enabled = GeneratedColumn<int>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _sortNumberMeta = const VerificationMeta(
    'sortNumber',
  );
  @override
  late final GeneratedColumn<int> sortNumber = GeneratedColumn<int>(
    'sort_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    name,
    urlRule,
    showRule,
    enabled,
    sortNumber,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dict_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<DictRule> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('url_rule')) {
      context.handle(
        _urlRuleMeta,
        urlRule.isAcceptableOrUnknown(data['url_rule']!, _urlRuleMeta),
      );
    } else if (isInserting) {
      context.missing(_urlRuleMeta);
    }
    if (data.containsKey('show_rule')) {
      context.handle(
        _showRuleMeta,
        showRule.isAcceptableOrUnknown(data['show_rule']!, _showRuleMeta),
      );
    } else if (isInserting) {
      context.missing(_showRuleMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('sort_number')) {
      context.handle(
        _sortNumberMeta,
        sortNumber.isAcceptableOrUnknown(data['sort_number']!, _sortNumberMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {name};
  @override
  DictRule map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DictRule(
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      urlRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url_rule'],
      )!,
      showRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}show_rule'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enabled'],
      )!,
      sortNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_number'],
      )!,
    );
  }

  @override
  $DictRulesTable createAlias(String alias) {
    return $DictRulesTable(attachedDatabase, alias);
  }
}

class DictRule extends DataClass implements Insertable<DictRule> {
  final String name;
  final String urlRule;
  final String showRule;
  final int enabled;
  final int sortNumber;
  const DictRule({
    required this.name,
    required this.urlRule,
    required this.showRule,
    required this.enabled,
    required this.sortNumber,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['name'] = Variable<String>(name);
    map['url_rule'] = Variable<String>(urlRule);
    map['show_rule'] = Variable<String>(showRule);
    map['enabled'] = Variable<int>(enabled);
    map['sort_number'] = Variable<int>(sortNumber);
    return map;
  }

  DictRulesCompanion toCompanion(bool nullToAbsent) {
    return DictRulesCompanion(
      name: Value(name),
      urlRule: Value(urlRule),
      showRule: Value(showRule),
      enabled: Value(enabled),
      sortNumber: Value(sortNumber),
    );
  }

  factory DictRule.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DictRule(
      name: serializer.fromJson<String>(json['name']),
      urlRule: serializer.fromJson<String>(json['urlRule']),
      showRule: serializer.fromJson<String>(json['showRule']),
      enabled: serializer.fromJson<int>(json['enabled']),
      sortNumber: serializer.fromJson<int>(json['sortNumber']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'name': serializer.toJson<String>(name),
      'urlRule': serializer.toJson<String>(urlRule),
      'showRule': serializer.toJson<String>(showRule),
      'enabled': serializer.toJson<int>(enabled),
      'sortNumber': serializer.toJson<int>(sortNumber),
    };
  }

  DictRule copyWith({
    String? name,
    String? urlRule,
    String? showRule,
    int? enabled,
    int? sortNumber,
  }) => DictRule(
    name: name ?? this.name,
    urlRule: urlRule ?? this.urlRule,
    showRule: showRule ?? this.showRule,
    enabled: enabled ?? this.enabled,
    sortNumber: sortNumber ?? this.sortNumber,
  );
  DictRule copyWithCompanion(DictRulesCompanion data) {
    return DictRule(
      name: data.name.present ? data.name.value : this.name,
      urlRule: data.urlRule.present ? data.urlRule.value : this.urlRule,
      showRule: data.showRule.present ? data.showRule.value : this.showRule,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      sortNumber: data.sortNumber.present
          ? data.sortNumber.value
          : this.sortNumber,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DictRule(')
          ..write('name: $name, ')
          ..write('urlRule: $urlRule, ')
          ..write('showRule: $showRule, ')
          ..write('enabled: $enabled, ')
          ..write('sortNumber: $sortNumber')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(name, urlRule, showRule, enabled, sortNumber);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DictRule &&
          other.name == this.name &&
          other.urlRule == this.urlRule &&
          other.showRule == this.showRule &&
          other.enabled == this.enabled &&
          other.sortNumber == this.sortNumber);
}

class DictRulesCompanion extends UpdateCompanion<DictRule> {
  final Value<String> name;
  final Value<String> urlRule;
  final Value<String> showRule;
  final Value<int> enabled;
  final Value<int> sortNumber;
  final Value<int> rowid;
  const DictRulesCompanion({
    this.name = const Value.absent(),
    this.urlRule = const Value.absent(),
    this.showRule = const Value.absent(),
    this.enabled = const Value.absent(),
    this.sortNumber = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DictRulesCompanion.insert({
    required String name,
    required String urlRule,
    required String showRule,
    this.enabled = const Value.absent(),
    this.sortNumber = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : name = Value(name),
       urlRule = Value(urlRule),
       showRule = Value(showRule);
  static Insertable<DictRule> custom({
    Expression<String>? name,
    Expression<String>? urlRule,
    Expression<String>? showRule,
    Expression<int>? enabled,
    Expression<int>? sortNumber,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (name != null) 'name': name,
      if (urlRule != null) 'url_rule': urlRule,
      if (showRule != null) 'show_rule': showRule,
      if (enabled != null) 'enabled': enabled,
      if (sortNumber != null) 'sort_number': sortNumber,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DictRulesCompanion copyWith({
    Value<String>? name,
    Value<String>? urlRule,
    Value<String>? showRule,
    Value<int>? enabled,
    Value<int>? sortNumber,
    Value<int>? rowid,
  }) {
    return DictRulesCompanion(
      name: name ?? this.name,
      urlRule: urlRule ?? this.urlRule,
      showRule: showRule ?? this.showRule,
      enabled: enabled ?? this.enabled,
      sortNumber: sortNumber ?? this.sortNumber,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (urlRule.present) {
      map['url_rule'] = Variable<String>(urlRule.value);
    }
    if (showRule.present) {
      map['show_rule'] = Variable<String>(showRule.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<int>(enabled.value);
    }
    if (sortNumber.present) {
      map['sort_number'] = Variable<int>(sortNumber.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DictRulesCompanion(')
          ..write('name: $name, ')
          ..write('urlRule: $urlRule, ')
          ..write('showRule: $showRule, ')
          ..write('enabled: $enabled, ')
          ..write('sortNumber: $sortNumber, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $KeyboardAssistsTable extends KeyboardAssists
    with TableInfo<$KeyboardAssistsTable, KeyboardAssist> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyboardAssistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<int> type = GeneratedColumn<int>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _serialNoMeta = const VerificationMeta(
    'serialNo',
  );
  @override
  late final GeneratedColumn<int> serialNo = GeneratedColumn<int>(
    'serial_no',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [type, key, value, serialNo];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'keyboard_assists';
  @override
  VerificationContext validateIntegrity(
    Insertable<KeyboardAssist> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    }
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    }
    if (data.containsKey('serial_no')) {
      context.handle(
        _serialNoMeta,
        serialNo.isAcceptableOrUnknown(data['serial_no']!, _serialNoMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {type, key};
  @override
  KeyboardAssist map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KeyboardAssist(
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}type'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      serialNo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}serial_no'],
      )!,
    );
  }

  @override
  $KeyboardAssistsTable createAlias(String alias) {
    return $KeyboardAssistsTable(attachedDatabase, alias);
  }
}

class KeyboardAssist extends DataClass implements Insertable<KeyboardAssist> {
  final int type;
  final String key;
  final String value;
  final int serialNo;
  const KeyboardAssist({
    required this.type,
    required this.key,
    required this.value,
    required this.serialNo,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['type'] = Variable<int>(type);
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    map['serial_no'] = Variable<int>(serialNo);
    return map;
  }

  KeyboardAssistsCompanion toCompanion(bool nullToAbsent) {
    return KeyboardAssistsCompanion(
      type: Value(type),
      key: Value(key),
      value: Value(value),
      serialNo: Value(serialNo),
    );
  }

  factory KeyboardAssist.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KeyboardAssist(
      type: serializer.fromJson<int>(json['type']),
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
      serialNo: serializer.fromJson<int>(json['serialNo']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'type': serializer.toJson<int>(type),
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
      'serialNo': serializer.toJson<int>(serialNo),
    };
  }

  KeyboardAssist copyWith({
    int? type,
    String? key,
    String? value,
    int? serialNo,
  }) => KeyboardAssist(
    type: type ?? this.type,
    key: key ?? this.key,
    value: value ?? this.value,
    serialNo: serialNo ?? this.serialNo,
  );
  KeyboardAssist copyWithCompanion(KeyboardAssistsCompanion data) {
    return KeyboardAssist(
      type: data.type.present ? data.type.value : this.type,
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      serialNo: data.serialNo.present ? data.serialNo.value : this.serialNo,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KeyboardAssist(')
          ..write('type: $type, ')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('serialNo: $serialNo')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(type, key, value, serialNo);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KeyboardAssist &&
          other.type == this.type &&
          other.key == this.key &&
          other.value == this.value &&
          other.serialNo == this.serialNo);
}

class KeyboardAssistsCompanion extends UpdateCompanion<KeyboardAssist> {
  final Value<int> type;
  final Value<String> key;
  final Value<String> value;
  final Value<int> serialNo;
  final Value<int> rowid;
  const KeyboardAssistsCompanion({
    this.type = const Value.absent(),
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.serialNo = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KeyboardAssistsCompanion.insert({
    this.type = const Value.absent(),
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.serialNo = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  static Insertable<KeyboardAssist> custom({
    Expression<int>? type,
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? serialNo,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (type != null) 'type': type,
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (serialNo != null) 'serial_no': serialNo,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KeyboardAssistsCompanion copyWith({
    Value<int>? type,
    Value<String>? key,
    Value<String>? value,
    Value<int>? serialNo,
    Value<int>? rowid,
  }) {
    return KeyboardAssistsCompanion(
      type: type ?? this.type,
      key: key ?? this.key,
      value: value ?? this.value,
      serialNo: serialNo ?? this.serialNo,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (type.present) {
      map['type'] = Variable<int>(type.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (serialNo.present) {
      map['serial_no'] = Variable<int>(serialNo.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KeyboardAssistsCompanion(')
          ..write('type: $type, ')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('serialNo: $serialNo, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ServersTable extends Servers with TableInfo<$ServersTable, Server> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ServersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _configMeta = const VerificationMeta('config');
  @override
  late final GeneratedColumn<String> config = GeneratedColumn<String>(
    'config',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortNumberMeta = const VerificationMeta(
    'sortNumber',
  );
  @override
  late final GeneratedColumn<int> sortNumber = GeneratedColumn<int>(
    'sort_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, type, config, sortNumber];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'servers';
  @override
  VerificationContext validateIntegrity(
    Insertable<Server> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('config')) {
      context.handle(
        _configMeta,
        config.isAcceptableOrUnknown(data['config']!, _configMeta),
      );
    }
    if (data.containsKey('sort_number')) {
      context.handle(
        _sortNumberMeta,
        sortNumber.isAcceptableOrUnknown(data['sort_number']!, _sortNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_sortNumberMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Server map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Server(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      config: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}config'],
      ),
      sortNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_number'],
      )!,
    );
  }

  @override
  $ServersTable createAlias(String alias) {
    return $ServersTable(attachedDatabase, alias);
  }
}

class Server extends DataClass implements Insertable<Server> {
  final int id;
  final String name;
  final String type;
  final String? config;
  final int sortNumber;
  const Server({
    required this.id,
    required this.name,
    required this.type,
    this.config,
    required this.sortNumber,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['type'] = Variable<String>(type);
    if (!nullToAbsent || config != null) {
      map['config'] = Variable<String>(config);
    }
    map['sort_number'] = Variable<int>(sortNumber);
    return map;
  }

  ServersCompanion toCompanion(bool nullToAbsent) {
    return ServersCompanion(
      id: Value(id),
      name: Value(name),
      type: Value(type),
      config: config == null && nullToAbsent
          ? const Value.absent()
          : Value(config),
      sortNumber: Value(sortNumber),
    );
  }

  factory Server.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Server(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      type: serializer.fromJson<String>(json['type']),
      config: serializer.fromJson<String?>(json['config']),
      sortNumber: serializer.fromJson<int>(json['sortNumber']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'type': serializer.toJson<String>(type),
      'config': serializer.toJson<String?>(config),
      'sortNumber': serializer.toJson<int>(sortNumber),
    };
  }

  Server copyWith({
    int? id,
    String? name,
    String? type,
    Value<String?> config = const Value.absent(),
    int? sortNumber,
  }) => Server(
    id: id ?? this.id,
    name: name ?? this.name,
    type: type ?? this.type,
    config: config.present ? config.value : this.config,
    sortNumber: sortNumber ?? this.sortNumber,
  );
  Server copyWithCompanion(ServersCompanion data) {
    return Server(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      type: data.type.present ? data.type.value : this.type,
      config: data.config.present ? data.config.value : this.config,
      sortNumber: data.sortNumber.present
          ? data.sortNumber.value
          : this.sortNumber,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Server(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('config: $config, ')
          ..write('sortNumber: $sortNumber')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, type, config, sortNumber);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Server &&
          other.id == this.id &&
          other.name == this.name &&
          other.type == this.type &&
          other.config == this.config &&
          other.sortNumber == this.sortNumber);
}

class ServersCompanion extends UpdateCompanion<Server> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> type;
  final Value<String?> config;
  final Value<int> sortNumber;
  const ServersCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.type = const Value.absent(),
    this.config = const Value.absent(),
    this.sortNumber = const Value.absent(),
  });
  ServersCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required String type,
    this.config = const Value.absent(),
    required int sortNumber,
  }) : name = Value(name),
       type = Value(type),
       sortNumber = Value(sortNumber);
  static Insertable<Server> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? type,
    Expression<String>? config,
    Expression<int>? sortNumber,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (type != null) 'type': type,
      if (config != null) 'config': config,
      if (sortNumber != null) 'sort_number': sortNumber,
    });
  }

  ServersCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? type,
    Value<String?>? config,
    Value<int>? sortNumber,
  }) {
    return ServersCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      config: config ?? this.config,
      sortNumber: sortNumber ?? this.sortNumber,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (config.present) {
      map['config'] = Variable<String>(config.value);
    }
    if (sortNumber.present) {
      map['sort_number'] = Variable<int>(sortNumber.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ServersCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('config: $config, ')
          ..write('sortNumber: $sortNumber')
          ..write(')'))
        .toString();
  }
}

class $HighlightRulesTable extends HighlightRules
    with TableInfo<$HighlightRulesTable, HighlightRuleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HighlightRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _uuidMeta = const VerificationMeta('uuid');
  @override
  late final GeneratedColumn<String> uuid = GeneratedColumn<String>(
    'uuid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _patternMeta = const VerificationMeta(
    'pattern',
  );
  @override
  late final GeneratedColumn<String> pattern = GeneratedColumn<String>(
    'pattern',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _isRegexMeta = const VerificationMeta(
    'isRegex',
  );
  @override
  late final GeneratedColumn<bool> isRegex = GeneratedColumn<bool>(
    'is_regex',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_regex" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isEnabledMeta = const VerificationMeta(
    'isEnabled',
  );
  @override
  late final GeneratedColumn<bool> isEnabled = GeneratedColumn<bool>(
    'is_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _styleMeta = const VerificationMeta('style');
  @override
  late final GeneratedColumn<String> style = GeneratedColumn<String>(
    'style',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(-2147483648),
  );
  static const VerificationMeta _timeoutMillisecondMeta =
      const VerificationMeta('timeoutMillisecond');
  @override
  late final GeneratedColumn<int> timeoutMillisecond = GeneratedColumn<int>(
    'timeout_millisecond',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(3000),
  );
  static const VerificationMeta _groupMeta = const VerificationMeta('group');
  @override
  late final GeneratedColumn<String> group = GeneratedColumn<String>(
    'group',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _applyToTitleMeta = const VerificationMeta(
    'applyToTitle',
  );
  @override
  late final GeneratedColumn<bool> applyToTitle = GeneratedColumn<bool>(
    'apply_to_title',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("apply_to_title" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _applyToBodyMeta = const VerificationMeta(
    'applyToBody',
  );
  @override
  late final GeneratedColumn<bool> applyToBody = GeneratedColumn<bool>(
    'apply_to_body',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("apply_to_body" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    uuid,
    name,
    pattern,
    isRegex,
    scope,
    isEnabled,
    style,
    sortOrder,
    timeoutMillisecond,
    group,
    applyToTitle,
    applyToBody,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'highlightRules';
  @override
  VerificationContext validateIntegrity(
    Insertable<HighlightRuleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('uuid')) {
      context.handle(
        _uuidMeta,
        uuid.isAcceptableOrUnknown(data['uuid']!, _uuidMeta),
      );
    } else if (isInserting) {
      context.missing(_uuidMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('pattern')) {
      context.handle(
        _patternMeta,
        pattern.isAcceptableOrUnknown(data['pattern']!, _patternMeta),
      );
    }
    if (data.containsKey('is_regex')) {
      context.handle(
        _isRegexMeta,
        isRegex.isAcceptableOrUnknown(data['is_regex']!, _isRegexMeta),
      );
    }
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    }
    if (data.containsKey('is_enabled')) {
      context.handle(
        _isEnabledMeta,
        isEnabled.isAcceptableOrUnknown(data['is_enabled']!, _isEnabledMeta),
      );
    }
    if (data.containsKey('style')) {
      context.handle(
        _styleMeta,
        style.isAcceptableOrUnknown(data['style']!, _styleMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('timeout_millisecond')) {
      context.handle(
        _timeoutMillisecondMeta,
        timeoutMillisecond.isAcceptableOrUnknown(
          data['timeout_millisecond']!,
          _timeoutMillisecondMeta,
        ),
      );
    }
    if (data.containsKey('group')) {
      context.handle(
        _groupMeta,
        group.isAcceptableOrUnknown(data['group']!, _groupMeta),
      );
    }
    if (data.containsKey('apply_to_title')) {
      context.handle(
        _applyToTitleMeta,
        applyToTitle.isAcceptableOrUnknown(
          data['apply_to_title']!,
          _applyToTitleMeta,
        ),
      );
    }
    if (data.containsKey('apply_to_body')) {
      context.handle(
        _applyToBodyMeta,
        applyToBody.isAcceptableOrUnknown(
          data['apply_to_body']!,
          _applyToBodyMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  HighlightRuleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HighlightRuleRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      uuid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}uuid'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      pattern: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pattern'],
      )!,
      isRegex: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_regex'],
      )!,
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      ),
      isEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_enabled'],
      )!,
      style: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}style'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      timeoutMillisecond: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timeout_millisecond'],
      )!,
      group: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group'],
      ),
      applyToTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}apply_to_title'],
      )!,
      applyToBody: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}apply_to_body'],
      )!,
    );
  }

  @override
  $HighlightRulesTable createAlias(String alias) {
    return $HighlightRulesTable(attachedDatabase, alias);
  }
}

class HighlightRuleRow extends DataClass
    implements Insertable<HighlightRuleRow> {
  final int id;
  final String uuid;
  final String name;
  final String pattern;
  final bool isRegex;
  final String? scope;
  final bool isEnabled;
  final String style;

  /// 排序；默认取 Int.MIN_VALUE，未显式排序的规则排在最后
  final int sortOrder;
  final int timeoutMillisecond;
  final String? group;
  final bool applyToTitle;
  final bool applyToBody;
  const HighlightRuleRow({
    required this.id,
    required this.uuid,
    required this.name,
    required this.pattern,
    required this.isRegex,
    this.scope,
    required this.isEnabled,
    required this.style,
    required this.sortOrder,
    required this.timeoutMillisecond,
    this.group,
    required this.applyToTitle,
    required this.applyToBody,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['uuid'] = Variable<String>(uuid);
    map['name'] = Variable<String>(name);
    map['pattern'] = Variable<String>(pattern);
    map['is_regex'] = Variable<bool>(isRegex);
    if (!nullToAbsent || scope != null) {
      map['scope'] = Variable<String>(scope);
    }
    map['is_enabled'] = Variable<bool>(isEnabled);
    map['style'] = Variable<String>(style);
    map['sort_order'] = Variable<int>(sortOrder);
    map['timeout_millisecond'] = Variable<int>(timeoutMillisecond);
    if (!nullToAbsent || group != null) {
      map['group'] = Variable<String>(group);
    }
    map['apply_to_title'] = Variable<bool>(applyToTitle);
    map['apply_to_body'] = Variable<bool>(applyToBody);
    return map;
  }

  HighlightRulesCompanion toCompanion(bool nullToAbsent) {
    return HighlightRulesCompanion(
      id: Value(id),
      uuid: Value(uuid),
      name: Value(name),
      pattern: Value(pattern),
      isRegex: Value(isRegex),
      scope: scope == null && nullToAbsent
          ? const Value.absent()
          : Value(scope),
      isEnabled: Value(isEnabled),
      style: Value(style),
      sortOrder: Value(sortOrder),
      timeoutMillisecond: Value(timeoutMillisecond),
      group: group == null && nullToAbsent
          ? const Value.absent()
          : Value(group),
      applyToTitle: Value(applyToTitle),
      applyToBody: Value(applyToBody),
    );
  }

  factory HighlightRuleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HighlightRuleRow(
      id: serializer.fromJson<int>(json['id']),
      uuid: serializer.fromJson<String>(json['uuid']),
      name: serializer.fromJson<String>(json['name']),
      pattern: serializer.fromJson<String>(json['pattern']),
      isRegex: serializer.fromJson<bool>(json['isRegex']),
      scope: serializer.fromJson<String?>(json['scope']),
      isEnabled: serializer.fromJson<bool>(json['isEnabled']),
      style: serializer.fromJson<String>(json['style']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      timeoutMillisecond: serializer.fromJson<int>(json['timeoutMillisecond']),
      group: serializer.fromJson<String?>(json['group']),
      applyToTitle: serializer.fromJson<bool>(json['applyToTitle']),
      applyToBody: serializer.fromJson<bool>(json['applyToBody']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'uuid': serializer.toJson<String>(uuid),
      'name': serializer.toJson<String>(name),
      'pattern': serializer.toJson<String>(pattern),
      'isRegex': serializer.toJson<bool>(isRegex),
      'scope': serializer.toJson<String?>(scope),
      'isEnabled': serializer.toJson<bool>(isEnabled),
      'style': serializer.toJson<String>(style),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'timeoutMillisecond': serializer.toJson<int>(timeoutMillisecond),
      'group': serializer.toJson<String?>(group),
      'applyToTitle': serializer.toJson<bool>(applyToTitle),
      'applyToBody': serializer.toJson<bool>(applyToBody),
    };
  }

  HighlightRuleRow copyWith({
    int? id,
    String? uuid,
    String? name,
    String? pattern,
    bool? isRegex,
    Value<String?> scope = const Value.absent(),
    bool? isEnabled,
    String? style,
    int? sortOrder,
    int? timeoutMillisecond,
    Value<String?> group = const Value.absent(),
    bool? applyToTitle,
    bool? applyToBody,
  }) => HighlightRuleRow(
    id: id ?? this.id,
    uuid: uuid ?? this.uuid,
    name: name ?? this.name,
    pattern: pattern ?? this.pattern,
    isRegex: isRegex ?? this.isRegex,
    scope: scope.present ? scope.value : this.scope,
    isEnabled: isEnabled ?? this.isEnabled,
    style: style ?? this.style,
    sortOrder: sortOrder ?? this.sortOrder,
    timeoutMillisecond: timeoutMillisecond ?? this.timeoutMillisecond,
    group: group.present ? group.value : this.group,
    applyToTitle: applyToTitle ?? this.applyToTitle,
    applyToBody: applyToBody ?? this.applyToBody,
  );
  HighlightRuleRow copyWithCompanion(HighlightRulesCompanion data) {
    return HighlightRuleRow(
      id: data.id.present ? data.id.value : this.id,
      uuid: data.uuid.present ? data.uuid.value : this.uuid,
      name: data.name.present ? data.name.value : this.name,
      pattern: data.pattern.present ? data.pattern.value : this.pattern,
      isRegex: data.isRegex.present ? data.isRegex.value : this.isRegex,
      scope: data.scope.present ? data.scope.value : this.scope,
      isEnabled: data.isEnabled.present ? data.isEnabled.value : this.isEnabled,
      style: data.style.present ? data.style.value : this.style,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      timeoutMillisecond: data.timeoutMillisecond.present
          ? data.timeoutMillisecond.value
          : this.timeoutMillisecond,
      group: data.group.present ? data.group.value : this.group,
      applyToTitle: data.applyToTitle.present
          ? data.applyToTitle.value
          : this.applyToTitle,
      applyToBody: data.applyToBody.present
          ? data.applyToBody.value
          : this.applyToBody,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HighlightRuleRow(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('name: $name, ')
          ..write('pattern: $pattern, ')
          ..write('isRegex: $isRegex, ')
          ..write('scope: $scope, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('style: $style, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('timeoutMillisecond: $timeoutMillisecond, ')
          ..write('group: $group, ')
          ..write('applyToTitle: $applyToTitle, ')
          ..write('applyToBody: $applyToBody')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    uuid,
    name,
    pattern,
    isRegex,
    scope,
    isEnabled,
    style,
    sortOrder,
    timeoutMillisecond,
    group,
    applyToTitle,
    applyToBody,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HighlightRuleRow &&
          other.id == this.id &&
          other.uuid == this.uuid &&
          other.name == this.name &&
          other.pattern == this.pattern &&
          other.isRegex == this.isRegex &&
          other.scope == this.scope &&
          other.isEnabled == this.isEnabled &&
          other.style == this.style &&
          other.sortOrder == this.sortOrder &&
          other.timeoutMillisecond == this.timeoutMillisecond &&
          other.group == this.group &&
          other.applyToTitle == this.applyToTitle &&
          other.applyToBody == this.applyToBody);
}

class HighlightRulesCompanion extends UpdateCompanion<HighlightRuleRow> {
  final Value<int> id;
  final Value<String> uuid;
  final Value<String> name;
  final Value<String> pattern;
  final Value<bool> isRegex;
  final Value<String?> scope;
  final Value<bool> isEnabled;
  final Value<String> style;
  final Value<int> sortOrder;
  final Value<int> timeoutMillisecond;
  final Value<String?> group;
  final Value<bool> applyToTitle;
  final Value<bool> applyToBody;
  const HighlightRulesCompanion({
    this.id = const Value.absent(),
    this.uuid = const Value.absent(),
    this.name = const Value.absent(),
    this.pattern = const Value.absent(),
    this.isRegex = const Value.absent(),
    this.scope = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.style = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.timeoutMillisecond = const Value.absent(),
    this.group = const Value.absent(),
    this.applyToTitle = const Value.absent(),
    this.applyToBody = const Value.absent(),
  });
  HighlightRulesCompanion.insert({
    this.id = const Value.absent(),
    required String uuid,
    this.name = const Value.absent(),
    this.pattern = const Value.absent(),
    this.isRegex = const Value.absent(),
    this.scope = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.style = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.timeoutMillisecond = const Value.absent(),
    this.group = const Value.absent(),
    this.applyToTitle = const Value.absent(),
    this.applyToBody = const Value.absent(),
  }) : uuid = Value(uuid);
  static Insertable<HighlightRuleRow> custom({
    Expression<int>? id,
    Expression<String>? uuid,
    Expression<String>? name,
    Expression<String>? pattern,
    Expression<bool>? isRegex,
    Expression<String>? scope,
    Expression<bool>? isEnabled,
    Expression<String>? style,
    Expression<int>? sortOrder,
    Expression<int>? timeoutMillisecond,
    Expression<String>? group,
    Expression<bool>? applyToTitle,
    Expression<bool>? applyToBody,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uuid != null) 'uuid': uuid,
      if (name != null) 'name': name,
      if (pattern != null) 'pattern': pattern,
      if (isRegex != null) 'is_regex': isRegex,
      if (scope != null) 'scope': scope,
      if (isEnabled != null) 'is_enabled': isEnabled,
      if (style != null) 'style': style,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (timeoutMillisecond != null) 'timeout_millisecond': timeoutMillisecond,
      if (group != null) 'group': group,
      if (applyToTitle != null) 'apply_to_title': applyToTitle,
      if (applyToBody != null) 'apply_to_body': applyToBody,
    });
  }

  HighlightRulesCompanion copyWith({
    Value<int>? id,
    Value<String>? uuid,
    Value<String>? name,
    Value<String>? pattern,
    Value<bool>? isRegex,
    Value<String?>? scope,
    Value<bool>? isEnabled,
    Value<String>? style,
    Value<int>? sortOrder,
    Value<int>? timeoutMillisecond,
    Value<String?>? group,
    Value<bool>? applyToTitle,
    Value<bool>? applyToBody,
  }) {
    return HighlightRulesCompanion(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      name: name ?? this.name,
      pattern: pattern ?? this.pattern,
      isRegex: isRegex ?? this.isRegex,
      scope: scope ?? this.scope,
      isEnabled: isEnabled ?? this.isEnabled,
      style: style ?? this.style,
      sortOrder: sortOrder ?? this.sortOrder,
      timeoutMillisecond: timeoutMillisecond ?? this.timeoutMillisecond,
      group: group ?? this.group,
      applyToTitle: applyToTitle ?? this.applyToTitle,
      applyToBody: applyToBody ?? this.applyToBody,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (uuid.present) {
      map['uuid'] = Variable<String>(uuid.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (pattern.present) {
      map['pattern'] = Variable<String>(pattern.value);
    }
    if (isRegex.present) {
      map['is_regex'] = Variable<bool>(isRegex.value);
    }
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (isEnabled.present) {
      map['is_enabled'] = Variable<bool>(isEnabled.value);
    }
    if (style.present) {
      map['style'] = Variable<String>(style.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (timeoutMillisecond.present) {
      map['timeout_millisecond'] = Variable<int>(timeoutMillisecond.value);
    }
    if (group.present) {
      map['group'] = Variable<String>(group.value);
    }
    if (applyToTitle.present) {
      map['apply_to_title'] = Variable<bool>(applyToTitle.value);
    }
    if (applyToBody.present) {
      map['apply_to_body'] = Variable<bool>(applyToBody.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HighlightRulesCompanion(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('name: $name, ')
          ..write('pattern: $pattern, ')
          ..write('isRegex: $isRegex, ')
          ..write('scope: $scope, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('style: $style, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('timeoutMillisecond: $timeoutMillisecond, ')
          ..write('group: $group, ')
          ..write('applyToTitle: $applyToTitle, ')
          ..write('applyToBody: $applyToBody')
          ..write(')'))
        .toString();
  }
}

class $HighlightsTable extends Highlights
    with TableInfo<$HighlightsTable, BookHighlightRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HighlightsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _timeMeta = const VerificationMeta('time');
  @override
  late final GeneratedColumn<int> time = GeneratedColumn<int>(
    'time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bookUrlMeta = const VerificationMeta(
    'bookUrl',
  );
  @override
  late final GeneratedColumn<String> bookUrl = GeneratedColumn<String>(
    'book_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _chapterUrlMeta = const VerificationMeta(
    'chapterUrl',
  );
  @override
  late final GeneratedColumn<String> chapterUrl = GeneratedColumn<String>(
    'chapter_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _bookNameMeta = const VerificationMeta(
    'bookName',
  );
  @override
  late final GeneratedColumn<String> bookName = GeneratedColumn<String>(
    'book_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _bookAuthorMeta = const VerificationMeta(
    'bookAuthor',
  );
  @override
  late final GeneratedColumn<String> bookAuthor = GeneratedColumn<String>(
    'book_author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _chapterIndexMeta = const VerificationMeta(
    'chapterIndex',
  );
  @override
  late final GeneratedColumn<int> chapterIndex = GeneratedColumn<int>(
    'chapter_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _chapterPosMeta = const VerificationMeta(
    'chapterPos',
  );
  @override
  late final GeneratedColumn<int> chapterPos = GeneratedColumn<int>(
    'chapter_pos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _chapterPosEndMeta = const VerificationMeta(
    'chapterPosEnd',
  );
  @override
  late final GeneratedColumn<int> chapterPosEnd = GeneratedColumn<int>(
    'chapter_pos_end',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _layoutTitleLengthMeta = const VerificationMeta(
    'layoutTitleLength',
  );
  @override
  late final GeneratedColumn<int> layoutTitleLength = GeneratedColumn<int>(
    'layout_title_length',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(-1),
  );
  static const VerificationMeta _chapterNameMeta = const VerificationMeta(
    'chapterName',
  );
  @override
  late final GeneratedColumn<String> chapterName = GeneratedColumn<String>(
    'chapter_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _bookTextMeta = const VerificationMeta(
    'bookText',
  );
  @override
  late final GeneratedColumn<String> bookText = GeneratedColumn<String>(
    'book_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _styleMeta = const VerificationMeta('style');
  @override
  late final GeneratedColumn<String> style = GeneratedColumn<String>(
    'style',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    time,
    bookUrl,
    chapterUrl,
    bookName,
    bookAuthor,
    chapterIndex,
    chapterPos,
    chapterPosEnd,
    layoutTitleLength,
    chapterName,
    bookText,
    style,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'highlights';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookHighlightRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('time')) {
      context.handle(
        _timeMeta,
        time.isAcceptableOrUnknown(data['time']!, _timeMeta),
      );
    }
    if (data.containsKey('book_url')) {
      context.handle(
        _bookUrlMeta,
        bookUrl.isAcceptableOrUnknown(data['book_url']!, _bookUrlMeta),
      );
    }
    if (data.containsKey('chapter_url')) {
      context.handle(
        _chapterUrlMeta,
        chapterUrl.isAcceptableOrUnknown(data['chapter_url']!, _chapterUrlMeta),
      );
    }
    if (data.containsKey('book_name')) {
      context.handle(
        _bookNameMeta,
        bookName.isAcceptableOrUnknown(data['book_name']!, _bookNameMeta),
      );
    }
    if (data.containsKey('book_author')) {
      context.handle(
        _bookAuthorMeta,
        bookAuthor.isAcceptableOrUnknown(data['book_author']!, _bookAuthorMeta),
      );
    }
    if (data.containsKey('chapter_index')) {
      context.handle(
        _chapterIndexMeta,
        chapterIndex.isAcceptableOrUnknown(
          data['chapter_index']!,
          _chapterIndexMeta,
        ),
      );
    }
    if (data.containsKey('chapter_pos')) {
      context.handle(
        _chapterPosMeta,
        chapterPos.isAcceptableOrUnknown(data['chapter_pos']!, _chapterPosMeta),
      );
    }
    if (data.containsKey('chapter_pos_end')) {
      context.handle(
        _chapterPosEndMeta,
        chapterPosEnd.isAcceptableOrUnknown(
          data['chapter_pos_end']!,
          _chapterPosEndMeta,
        ),
      );
    }
    if (data.containsKey('layout_title_length')) {
      context.handle(
        _layoutTitleLengthMeta,
        layoutTitleLength.isAcceptableOrUnknown(
          data['layout_title_length']!,
          _layoutTitleLengthMeta,
        ),
      );
    }
    if (data.containsKey('chapter_name')) {
      context.handle(
        _chapterNameMeta,
        chapterName.isAcceptableOrUnknown(
          data['chapter_name']!,
          _chapterNameMeta,
        ),
      );
    }
    if (data.containsKey('book_text')) {
      context.handle(
        _bookTextMeta,
        bookText.isAcceptableOrUnknown(data['book_text']!, _bookTextMeta),
      );
    }
    if (data.containsKey('style')) {
      context.handle(
        _styleMeta,
        style.isAcceptableOrUnknown(data['style']!, _styleMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {time};
  @override
  BookHighlightRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookHighlightRow(
      time: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time'],
      )!,
      bookUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url'],
      )!,
      chapterUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_url'],
      )!,
      bookName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_name'],
      )!,
      bookAuthor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_author'],
      )!,
      chapterIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter_index'],
      )!,
      chapterPos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter_pos'],
      )!,
      chapterPosEnd: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter_pos_end'],
      )!,
      layoutTitleLength: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}layout_title_length'],
      )!,
      chapterName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_name'],
      )!,
      bookText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_text'],
      )!,
      style: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}style'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
    );
  }

  @override
  $HighlightsTable createAlias(String alias) {
    return $HighlightsTable(attachedDatabase, alias);
  }
}

class BookHighlightRow extends DataClass
    implements Insertable<BookHighlightRow> {
  final int time;
  final String bookUrl;
  final String chapterUrl;
  final String bookName;
  final String bookAuthor;
  final int chapterIndex;
  final int chapterPos;
  final int chapterPosEnd;
  final int layoutTitleLength;
  final String chapterName;
  final String bookText;
  final String style;
  final String note;
  const BookHighlightRow({
    required this.time,
    required this.bookUrl,
    required this.chapterUrl,
    required this.bookName,
    required this.bookAuthor,
    required this.chapterIndex,
    required this.chapterPos,
    required this.chapterPosEnd,
    required this.layoutTitleLength,
    required this.chapterName,
    required this.bookText,
    required this.style,
    required this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['time'] = Variable<int>(time);
    map['book_url'] = Variable<String>(bookUrl);
    map['chapter_url'] = Variable<String>(chapterUrl);
    map['book_name'] = Variable<String>(bookName);
    map['book_author'] = Variable<String>(bookAuthor);
    map['chapter_index'] = Variable<int>(chapterIndex);
    map['chapter_pos'] = Variable<int>(chapterPos);
    map['chapter_pos_end'] = Variable<int>(chapterPosEnd);
    map['layout_title_length'] = Variable<int>(layoutTitleLength);
    map['chapter_name'] = Variable<String>(chapterName);
    map['book_text'] = Variable<String>(bookText);
    map['style'] = Variable<String>(style);
    map['note'] = Variable<String>(note);
    return map;
  }

  HighlightsCompanion toCompanion(bool nullToAbsent) {
    return HighlightsCompanion(
      time: Value(time),
      bookUrl: Value(bookUrl),
      chapterUrl: Value(chapterUrl),
      bookName: Value(bookName),
      bookAuthor: Value(bookAuthor),
      chapterIndex: Value(chapterIndex),
      chapterPos: Value(chapterPos),
      chapterPosEnd: Value(chapterPosEnd),
      layoutTitleLength: Value(layoutTitleLength),
      chapterName: Value(chapterName),
      bookText: Value(bookText),
      style: Value(style),
      note: Value(note),
    );
  }

  factory BookHighlightRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookHighlightRow(
      time: serializer.fromJson<int>(json['time']),
      bookUrl: serializer.fromJson<String>(json['bookUrl']),
      chapterUrl: serializer.fromJson<String>(json['chapterUrl']),
      bookName: serializer.fromJson<String>(json['bookName']),
      bookAuthor: serializer.fromJson<String>(json['bookAuthor']),
      chapterIndex: serializer.fromJson<int>(json['chapterIndex']),
      chapterPos: serializer.fromJson<int>(json['chapterPos']),
      chapterPosEnd: serializer.fromJson<int>(json['chapterPosEnd']),
      layoutTitleLength: serializer.fromJson<int>(json['layoutTitleLength']),
      chapterName: serializer.fromJson<String>(json['chapterName']),
      bookText: serializer.fromJson<String>(json['bookText']),
      style: serializer.fromJson<String>(json['style']),
      note: serializer.fromJson<String>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'time': serializer.toJson<int>(time),
      'bookUrl': serializer.toJson<String>(bookUrl),
      'chapterUrl': serializer.toJson<String>(chapterUrl),
      'bookName': serializer.toJson<String>(bookName),
      'bookAuthor': serializer.toJson<String>(bookAuthor),
      'chapterIndex': serializer.toJson<int>(chapterIndex),
      'chapterPos': serializer.toJson<int>(chapterPos),
      'chapterPosEnd': serializer.toJson<int>(chapterPosEnd),
      'layoutTitleLength': serializer.toJson<int>(layoutTitleLength),
      'chapterName': serializer.toJson<String>(chapterName),
      'bookText': serializer.toJson<String>(bookText),
      'style': serializer.toJson<String>(style),
      'note': serializer.toJson<String>(note),
    };
  }

  BookHighlightRow copyWith({
    int? time,
    String? bookUrl,
    String? chapterUrl,
    String? bookName,
    String? bookAuthor,
    int? chapterIndex,
    int? chapterPos,
    int? chapterPosEnd,
    int? layoutTitleLength,
    String? chapterName,
    String? bookText,
    String? style,
    String? note,
  }) => BookHighlightRow(
    time: time ?? this.time,
    bookUrl: bookUrl ?? this.bookUrl,
    chapterUrl: chapterUrl ?? this.chapterUrl,
    bookName: bookName ?? this.bookName,
    bookAuthor: bookAuthor ?? this.bookAuthor,
    chapterIndex: chapterIndex ?? this.chapterIndex,
    chapterPos: chapterPos ?? this.chapterPos,
    chapterPosEnd: chapterPosEnd ?? this.chapterPosEnd,
    layoutTitleLength: layoutTitleLength ?? this.layoutTitleLength,
    chapterName: chapterName ?? this.chapterName,
    bookText: bookText ?? this.bookText,
    style: style ?? this.style,
    note: note ?? this.note,
  );
  BookHighlightRow copyWithCompanion(HighlightsCompanion data) {
    return BookHighlightRow(
      time: data.time.present ? data.time.value : this.time,
      bookUrl: data.bookUrl.present ? data.bookUrl.value : this.bookUrl,
      chapterUrl: data.chapterUrl.present
          ? data.chapterUrl.value
          : this.chapterUrl,
      bookName: data.bookName.present ? data.bookName.value : this.bookName,
      bookAuthor: data.bookAuthor.present
          ? data.bookAuthor.value
          : this.bookAuthor,
      chapterIndex: data.chapterIndex.present
          ? data.chapterIndex.value
          : this.chapterIndex,
      chapterPos: data.chapterPos.present
          ? data.chapterPos.value
          : this.chapterPos,
      chapterPosEnd: data.chapterPosEnd.present
          ? data.chapterPosEnd.value
          : this.chapterPosEnd,
      layoutTitleLength: data.layoutTitleLength.present
          ? data.layoutTitleLength.value
          : this.layoutTitleLength,
      chapterName: data.chapterName.present
          ? data.chapterName.value
          : this.chapterName,
      bookText: data.bookText.present ? data.bookText.value : this.bookText,
      style: data.style.present ? data.style.value : this.style,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookHighlightRow(')
          ..write('time: $time, ')
          ..write('bookUrl: $bookUrl, ')
          ..write('chapterUrl: $chapterUrl, ')
          ..write('bookName: $bookName, ')
          ..write('bookAuthor: $bookAuthor, ')
          ..write('chapterIndex: $chapterIndex, ')
          ..write('chapterPos: $chapterPos, ')
          ..write('chapterPosEnd: $chapterPosEnd, ')
          ..write('layoutTitleLength: $layoutTitleLength, ')
          ..write('chapterName: $chapterName, ')
          ..write('bookText: $bookText, ')
          ..write('style: $style, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    time,
    bookUrl,
    chapterUrl,
    bookName,
    bookAuthor,
    chapterIndex,
    chapterPos,
    chapterPosEnd,
    layoutTitleLength,
    chapterName,
    bookText,
    style,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookHighlightRow &&
          other.time == this.time &&
          other.bookUrl == this.bookUrl &&
          other.chapterUrl == this.chapterUrl &&
          other.bookName == this.bookName &&
          other.bookAuthor == this.bookAuthor &&
          other.chapterIndex == this.chapterIndex &&
          other.chapterPos == this.chapterPos &&
          other.chapterPosEnd == this.chapterPosEnd &&
          other.layoutTitleLength == this.layoutTitleLength &&
          other.chapterName == this.chapterName &&
          other.bookText == this.bookText &&
          other.style == this.style &&
          other.note == this.note);
}

class HighlightsCompanion extends UpdateCompanion<BookHighlightRow> {
  final Value<int> time;
  final Value<String> bookUrl;
  final Value<String> chapterUrl;
  final Value<String> bookName;
  final Value<String> bookAuthor;
  final Value<int> chapterIndex;
  final Value<int> chapterPos;
  final Value<int> chapterPosEnd;
  final Value<int> layoutTitleLength;
  final Value<String> chapterName;
  final Value<String> bookText;
  final Value<String> style;
  final Value<String> note;
  const HighlightsCompanion({
    this.time = const Value.absent(),
    this.bookUrl = const Value.absent(),
    this.chapterUrl = const Value.absent(),
    this.bookName = const Value.absent(),
    this.bookAuthor = const Value.absent(),
    this.chapterIndex = const Value.absent(),
    this.chapterPos = const Value.absent(),
    this.chapterPosEnd = const Value.absent(),
    this.layoutTitleLength = const Value.absent(),
    this.chapterName = const Value.absent(),
    this.bookText = const Value.absent(),
    this.style = const Value.absent(),
    this.note = const Value.absent(),
  });
  HighlightsCompanion.insert({
    this.time = const Value.absent(),
    this.bookUrl = const Value.absent(),
    this.chapterUrl = const Value.absent(),
    this.bookName = const Value.absent(),
    this.bookAuthor = const Value.absent(),
    this.chapterIndex = const Value.absent(),
    this.chapterPos = const Value.absent(),
    this.chapterPosEnd = const Value.absent(),
    this.layoutTitleLength = const Value.absent(),
    this.chapterName = const Value.absent(),
    this.bookText = const Value.absent(),
    this.style = const Value.absent(),
    this.note = const Value.absent(),
  });
  static Insertable<BookHighlightRow> custom({
    Expression<int>? time,
    Expression<String>? bookUrl,
    Expression<String>? chapterUrl,
    Expression<String>? bookName,
    Expression<String>? bookAuthor,
    Expression<int>? chapterIndex,
    Expression<int>? chapterPos,
    Expression<int>? chapterPosEnd,
    Expression<int>? layoutTitleLength,
    Expression<String>? chapterName,
    Expression<String>? bookText,
    Expression<String>? style,
    Expression<String>? note,
  }) {
    return RawValuesInsertable({
      if (time != null) 'time': time,
      if (bookUrl != null) 'book_url': bookUrl,
      if (chapterUrl != null) 'chapter_url': chapterUrl,
      if (bookName != null) 'book_name': bookName,
      if (bookAuthor != null) 'book_author': bookAuthor,
      if (chapterIndex != null) 'chapter_index': chapterIndex,
      if (chapterPos != null) 'chapter_pos': chapterPos,
      if (chapterPosEnd != null) 'chapter_pos_end': chapterPosEnd,
      if (layoutTitleLength != null) 'layout_title_length': layoutTitleLength,
      if (chapterName != null) 'chapter_name': chapterName,
      if (bookText != null) 'book_text': bookText,
      if (style != null) 'style': style,
      if (note != null) 'note': note,
    });
  }

  HighlightsCompanion copyWith({
    Value<int>? time,
    Value<String>? bookUrl,
    Value<String>? chapterUrl,
    Value<String>? bookName,
    Value<String>? bookAuthor,
    Value<int>? chapterIndex,
    Value<int>? chapterPos,
    Value<int>? chapterPosEnd,
    Value<int>? layoutTitleLength,
    Value<String>? chapterName,
    Value<String>? bookText,
    Value<String>? style,
    Value<String>? note,
  }) {
    return HighlightsCompanion(
      time: time ?? this.time,
      bookUrl: bookUrl ?? this.bookUrl,
      chapterUrl: chapterUrl ?? this.chapterUrl,
      bookName: bookName ?? this.bookName,
      bookAuthor: bookAuthor ?? this.bookAuthor,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      chapterPos: chapterPos ?? this.chapterPos,
      chapterPosEnd: chapterPosEnd ?? this.chapterPosEnd,
      layoutTitleLength: layoutTitleLength ?? this.layoutTitleLength,
      chapterName: chapterName ?? this.chapterName,
      bookText: bookText ?? this.bookText,
      style: style ?? this.style,
      note: note ?? this.note,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (time.present) {
      map['time'] = Variable<int>(time.value);
    }
    if (bookUrl.present) {
      map['book_url'] = Variable<String>(bookUrl.value);
    }
    if (chapterUrl.present) {
      map['chapter_url'] = Variable<String>(chapterUrl.value);
    }
    if (bookName.present) {
      map['book_name'] = Variable<String>(bookName.value);
    }
    if (bookAuthor.present) {
      map['book_author'] = Variable<String>(bookAuthor.value);
    }
    if (chapterIndex.present) {
      map['chapter_index'] = Variable<int>(chapterIndex.value);
    }
    if (chapterPos.present) {
      map['chapter_pos'] = Variable<int>(chapterPos.value);
    }
    if (chapterPosEnd.present) {
      map['chapter_pos_end'] = Variable<int>(chapterPosEnd.value);
    }
    if (layoutTitleLength.present) {
      map['layout_title_length'] = Variable<int>(layoutTitleLength.value);
    }
    if (chapterName.present) {
      map['chapter_name'] = Variable<String>(chapterName.value);
    }
    if (bookText.present) {
      map['book_text'] = Variable<String>(bookText.value);
    }
    if (style.present) {
      map['style'] = Variable<String>(style.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HighlightsCompanion(')
          ..write('time: $time, ')
          ..write('bookUrl: $bookUrl, ')
          ..write('chapterUrl: $chapterUrl, ')
          ..write('bookName: $bookName, ')
          ..write('bookAuthor: $bookAuthor, ')
          ..write('chapterIndex: $chapterIndex, ')
          ..write('chapterPos: $chapterPos, ')
          ..write('chapterPosEnd: $chapterPosEnd, ')
          ..write('layoutTitleLength: $layoutTitleLength, ')
          ..write('chapterName: $chapterName, ')
          ..write('bookText: $bookText, ')
          ..write('style: $style, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }
}

class $AutoTaskRulesTable extends AutoTaskRules
    with TableInfo<$AutoTaskRulesTable, AutoTaskRuleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AutoTaskRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _enableMeta = const VerificationMeta('enable');
  @override
  late final GeneratedColumn<bool> enable = GeneratedColumn<bool>(
    'enable',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enable" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _cronMeta = const VerificationMeta('cron');
  @override
  late final GeneratedColumn<String> cron = GeneratedColumn<String>(
    'cron',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('*/30 * * * *'),
  );
  static const VerificationMeta _loginUrlMeta = const VerificationMeta(
    'loginUrl',
  );
  @override
  late final GeneratedColumn<String> loginUrl = GeneratedColumn<String>(
    'login_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginUiMeta = const VerificationMeta(
    'loginUi',
  );
  @override
  late final GeneratedColumn<String> loginUi = GeneratedColumn<String>(
    'login_ui',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginCheckJsMeta = const VerificationMeta(
    'loginCheckJs',
  );
  @override
  late final GeneratedColumn<String> loginCheckJs = GeneratedColumn<String>(
    'login_check_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _commentMeta = const VerificationMeta(
    'comment',
  );
  @override
  late final GeneratedColumn<String> comment = GeneratedColumn<String>(
    'comment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scriptMeta = const VerificationMeta('script');
  @override
  late final GeneratedColumn<String> script = GeneratedColumn<String>(
    'script',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _headerMeta = const VerificationMeta('header');
  @override
  late final GeneratedColumn<String> header = GeneratedColumn<String>(
    'header',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _jsLibMeta = const VerificationMeta('jsLib');
  @override
  late final GeneratedColumn<String> jsLib = GeneratedColumn<String>(
    'js_lib',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _concurrentRateMeta = const VerificationMeta(
    'concurrentRate',
  );
  @override
  late final GeneratedColumn<String> concurrentRate = GeneratedColumn<String>(
    'concurrent_rate',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledCookieJarMeta = const VerificationMeta(
    'enabledCookieJar',
  );
  @override
  late final GeneratedColumn<bool> enabledCookieJar = GeneratedColumn<bool>(
    'enabled_cookie_jar',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled_cookie_jar" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _customOrderMeta = const VerificationMeta(
    'customOrder',
  );
  @override
  late final GeneratedColumn<int> customOrder = GeneratedColumn<int>(
    'custom_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastRunAtMeta = const VerificationMeta(
    'lastRunAt',
  );
  @override
  late final GeneratedColumn<int> lastRunAt = GeneratedColumn<int>(
    'last_run_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastResultMeta = const VerificationMeta(
    'lastResult',
  );
  @override
  late final GeneratedColumn<String> lastResult = GeneratedColumn<String>(
    'last_result',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastLogMeta = const VerificationMeta(
    'lastLog',
  );
  @override
  late final GeneratedColumn<String> lastLog = GeneratedColumn<String>(
    'last_log',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    enable,
    cron,
    loginUrl,
    loginUi,
    loginCheckJs,
    comment,
    script,
    header,
    jsLib,
    concurrentRate,
    enabledCookieJar,
    customOrder,
    lastRunAt,
    lastResult,
    lastError,
    lastLog,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'auto_task_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<AutoTaskRuleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('enable')) {
      context.handle(
        _enableMeta,
        enable.isAcceptableOrUnknown(data['enable']!, _enableMeta),
      );
    }
    if (data.containsKey('cron')) {
      context.handle(
        _cronMeta,
        cron.isAcceptableOrUnknown(data['cron']!, _cronMeta),
      );
    }
    if (data.containsKey('login_url')) {
      context.handle(
        _loginUrlMeta,
        loginUrl.isAcceptableOrUnknown(data['login_url']!, _loginUrlMeta),
      );
    }
    if (data.containsKey('login_ui')) {
      context.handle(
        _loginUiMeta,
        loginUi.isAcceptableOrUnknown(data['login_ui']!, _loginUiMeta),
      );
    }
    if (data.containsKey('login_check_js')) {
      context.handle(
        _loginCheckJsMeta,
        loginCheckJs.isAcceptableOrUnknown(
          data['login_check_js']!,
          _loginCheckJsMeta,
        ),
      );
    }
    if (data.containsKey('comment')) {
      context.handle(
        _commentMeta,
        comment.isAcceptableOrUnknown(data['comment']!, _commentMeta),
      );
    }
    if (data.containsKey('script')) {
      context.handle(
        _scriptMeta,
        script.isAcceptableOrUnknown(data['script']!, _scriptMeta),
      );
    }
    if (data.containsKey('header')) {
      context.handle(
        _headerMeta,
        header.isAcceptableOrUnknown(data['header']!, _headerMeta),
      );
    }
    if (data.containsKey('js_lib')) {
      context.handle(
        _jsLibMeta,
        jsLib.isAcceptableOrUnknown(data['js_lib']!, _jsLibMeta),
      );
    }
    if (data.containsKey('concurrent_rate')) {
      context.handle(
        _concurrentRateMeta,
        concurrentRate.isAcceptableOrUnknown(
          data['concurrent_rate']!,
          _concurrentRateMeta,
        ),
      );
    }
    if (data.containsKey('enabled_cookie_jar')) {
      context.handle(
        _enabledCookieJarMeta,
        enabledCookieJar.isAcceptableOrUnknown(
          data['enabled_cookie_jar']!,
          _enabledCookieJarMeta,
        ),
      );
    }
    if (data.containsKey('custom_order')) {
      context.handle(
        _customOrderMeta,
        customOrder.isAcceptableOrUnknown(
          data['custom_order']!,
          _customOrderMeta,
        ),
      );
    }
    if (data.containsKey('last_run_at')) {
      context.handle(
        _lastRunAtMeta,
        lastRunAt.isAcceptableOrUnknown(data['last_run_at']!, _lastRunAtMeta),
      );
    }
    if (data.containsKey('last_result')) {
      context.handle(
        _lastResultMeta,
        lastResult.isAcceptableOrUnknown(data['last_result']!, _lastResultMeta),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('last_log')) {
      context.handle(
        _lastLogMeta,
        lastLog.isAcceptableOrUnknown(data['last_log']!, _lastLogMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AutoTaskRuleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AutoTaskRuleRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      enable: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enable'],
      )!,
      cron: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cron'],
      ),
      loginUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_url'],
      ),
      loginUi: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_ui'],
      ),
      loginCheckJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_check_js'],
      ),
      comment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}comment'],
      ),
      script: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}script'],
      )!,
      header: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}header'],
      ),
      jsLib: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}js_lib'],
      ),
      concurrentRate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}concurrent_rate'],
      ),
      enabledCookieJar: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled_cookie_jar'],
      )!,
      customOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_order'],
      )!,
      lastRunAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_run_at'],
      )!,
      lastResult: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_result'],
      ),
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      lastLog: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_log'],
      ),
    );
  }

  @override
  $AutoTaskRulesTable createAlias(String alias) {
    return $AutoTaskRulesTable(attachedDatabase, alias);
  }
}

class AutoTaskRuleRow extends DataClass implements Insertable<AutoTaskRuleRow> {
  final String id;
  final String name;
  final bool enable;
  final String? cron;
  final String? loginUrl;
  final String? loginUi;
  final String? loginCheckJs;
  final String? comment;
  final String script;
  final String? header;
  final String? jsLib;
  final String? concurrentRate;
  final bool enabledCookieJar;
  final int customOrder;
  final int lastRunAt;
  final String? lastResult;
  final String? lastError;
  final String? lastLog;
  const AutoTaskRuleRow({
    required this.id,
    required this.name,
    required this.enable,
    this.cron,
    this.loginUrl,
    this.loginUi,
    this.loginCheckJs,
    this.comment,
    required this.script,
    this.header,
    this.jsLib,
    this.concurrentRate,
    required this.enabledCookieJar,
    required this.customOrder,
    required this.lastRunAt,
    this.lastResult,
    this.lastError,
    this.lastLog,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['enable'] = Variable<bool>(enable);
    if (!nullToAbsent || cron != null) {
      map['cron'] = Variable<String>(cron);
    }
    if (!nullToAbsent || loginUrl != null) {
      map['login_url'] = Variable<String>(loginUrl);
    }
    if (!nullToAbsent || loginUi != null) {
      map['login_ui'] = Variable<String>(loginUi);
    }
    if (!nullToAbsent || loginCheckJs != null) {
      map['login_check_js'] = Variable<String>(loginCheckJs);
    }
    if (!nullToAbsent || comment != null) {
      map['comment'] = Variable<String>(comment);
    }
    map['script'] = Variable<String>(script);
    if (!nullToAbsent || header != null) {
      map['header'] = Variable<String>(header);
    }
    if (!nullToAbsent || jsLib != null) {
      map['js_lib'] = Variable<String>(jsLib);
    }
    if (!nullToAbsent || concurrentRate != null) {
      map['concurrent_rate'] = Variable<String>(concurrentRate);
    }
    map['enabled_cookie_jar'] = Variable<bool>(enabledCookieJar);
    map['custom_order'] = Variable<int>(customOrder);
    map['last_run_at'] = Variable<int>(lastRunAt);
    if (!nullToAbsent || lastResult != null) {
      map['last_result'] = Variable<String>(lastResult);
    }
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    if (!nullToAbsent || lastLog != null) {
      map['last_log'] = Variable<String>(lastLog);
    }
    return map;
  }

  AutoTaskRulesCompanion toCompanion(bool nullToAbsent) {
    return AutoTaskRulesCompanion(
      id: Value(id),
      name: Value(name),
      enable: Value(enable),
      cron: cron == null && nullToAbsent ? const Value.absent() : Value(cron),
      loginUrl: loginUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUrl),
      loginUi: loginUi == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUi),
      loginCheckJs: loginCheckJs == null && nullToAbsent
          ? const Value.absent()
          : Value(loginCheckJs),
      comment: comment == null && nullToAbsent
          ? const Value.absent()
          : Value(comment),
      script: Value(script),
      header: header == null && nullToAbsent
          ? const Value.absent()
          : Value(header),
      jsLib: jsLib == null && nullToAbsent
          ? const Value.absent()
          : Value(jsLib),
      concurrentRate: concurrentRate == null && nullToAbsent
          ? const Value.absent()
          : Value(concurrentRate),
      enabledCookieJar: Value(enabledCookieJar),
      customOrder: Value(customOrder),
      lastRunAt: Value(lastRunAt),
      lastResult: lastResult == null && nullToAbsent
          ? const Value.absent()
          : Value(lastResult),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      lastLog: lastLog == null && nullToAbsent
          ? const Value.absent()
          : Value(lastLog),
    );
  }

  factory AutoTaskRuleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AutoTaskRuleRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      enable: serializer.fromJson<bool>(json['enable']),
      cron: serializer.fromJson<String?>(json['cron']),
      loginUrl: serializer.fromJson<String?>(json['loginUrl']),
      loginUi: serializer.fromJson<String?>(json['loginUi']),
      loginCheckJs: serializer.fromJson<String?>(json['loginCheckJs']),
      comment: serializer.fromJson<String?>(json['comment']),
      script: serializer.fromJson<String>(json['script']),
      header: serializer.fromJson<String?>(json['header']),
      jsLib: serializer.fromJson<String?>(json['jsLib']),
      concurrentRate: serializer.fromJson<String?>(json['concurrentRate']),
      enabledCookieJar: serializer.fromJson<bool>(json['enabledCookieJar']),
      customOrder: serializer.fromJson<int>(json['customOrder']),
      lastRunAt: serializer.fromJson<int>(json['lastRunAt']),
      lastResult: serializer.fromJson<String?>(json['lastResult']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      lastLog: serializer.fromJson<String?>(json['lastLog']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'enable': serializer.toJson<bool>(enable),
      'cron': serializer.toJson<String?>(cron),
      'loginUrl': serializer.toJson<String?>(loginUrl),
      'loginUi': serializer.toJson<String?>(loginUi),
      'loginCheckJs': serializer.toJson<String?>(loginCheckJs),
      'comment': serializer.toJson<String?>(comment),
      'script': serializer.toJson<String>(script),
      'header': serializer.toJson<String?>(header),
      'jsLib': serializer.toJson<String?>(jsLib),
      'concurrentRate': serializer.toJson<String?>(concurrentRate),
      'enabledCookieJar': serializer.toJson<bool>(enabledCookieJar),
      'customOrder': serializer.toJson<int>(customOrder),
      'lastRunAt': serializer.toJson<int>(lastRunAt),
      'lastResult': serializer.toJson<String?>(lastResult),
      'lastError': serializer.toJson<String?>(lastError),
      'lastLog': serializer.toJson<String?>(lastLog),
    };
  }

  AutoTaskRuleRow copyWith({
    String? id,
    String? name,
    bool? enable,
    Value<String?> cron = const Value.absent(),
    Value<String?> loginUrl = const Value.absent(),
    Value<String?> loginUi = const Value.absent(),
    Value<String?> loginCheckJs = const Value.absent(),
    Value<String?> comment = const Value.absent(),
    String? script,
    Value<String?> header = const Value.absent(),
    Value<String?> jsLib = const Value.absent(),
    Value<String?> concurrentRate = const Value.absent(),
    bool? enabledCookieJar,
    int? customOrder,
    int? lastRunAt,
    Value<String?> lastResult = const Value.absent(),
    Value<String?> lastError = const Value.absent(),
    Value<String?> lastLog = const Value.absent(),
  }) => AutoTaskRuleRow(
    id: id ?? this.id,
    name: name ?? this.name,
    enable: enable ?? this.enable,
    cron: cron.present ? cron.value : this.cron,
    loginUrl: loginUrl.present ? loginUrl.value : this.loginUrl,
    loginUi: loginUi.present ? loginUi.value : this.loginUi,
    loginCheckJs: loginCheckJs.present ? loginCheckJs.value : this.loginCheckJs,
    comment: comment.present ? comment.value : this.comment,
    script: script ?? this.script,
    header: header.present ? header.value : this.header,
    jsLib: jsLib.present ? jsLib.value : this.jsLib,
    concurrentRate: concurrentRate.present
        ? concurrentRate.value
        : this.concurrentRate,
    enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
    customOrder: customOrder ?? this.customOrder,
    lastRunAt: lastRunAt ?? this.lastRunAt,
    lastResult: lastResult.present ? lastResult.value : this.lastResult,
    lastError: lastError.present ? lastError.value : this.lastError,
    lastLog: lastLog.present ? lastLog.value : this.lastLog,
  );
  AutoTaskRuleRow copyWithCompanion(AutoTaskRulesCompanion data) {
    return AutoTaskRuleRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      enable: data.enable.present ? data.enable.value : this.enable,
      cron: data.cron.present ? data.cron.value : this.cron,
      loginUrl: data.loginUrl.present ? data.loginUrl.value : this.loginUrl,
      loginUi: data.loginUi.present ? data.loginUi.value : this.loginUi,
      loginCheckJs: data.loginCheckJs.present
          ? data.loginCheckJs.value
          : this.loginCheckJs,
      comment: data.comment.present ? data.comment.value : this.comment,
      script: data.script.present ? data.script.value : this.script,
      header: data.header.present ? data.header.value : this.header,
      jsLib: data.jsLib.present ? data.jsLib.value : this.jsLib,
      concurrentRate: data.concurrentRate.present
          ? data.concurrentRate.value
          : this.concurrentRate,
      enabledCookieJar: data.enabledCookieJar.present
          ? data.enabledCookieJar.value
          : this.enabledCookieJar,
      customOrder: data.customOrder.present
          ? data.customOrder.value
          : this.customOrder,
      lastRunAt: data.lastRunAt.present ? data.lastRunAt.value : this.lastRunAt,
      lastResult: data.lastResult.present
          ? data.lastResult.value
          : this.lastResult,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      lastLog: data.lastLog.present ? data.lastLog.value : this.lastLog,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AutoTaskRuleRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('enable: $enable, ')
          ..write('cron: $cron, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('loginUi: $loginUi, ')
          ..write('loginCheckJs: $loginCheckJs, ')
          ..write('comment: $comment, ')
          ..write('script: $script, ')
          ..write('header: $header, ')
          ..write('jsLib: $jsLib, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('customOrder: $customOrder, ')
          ..write('lastRunAt: $lastRunAt, ')
          ..write('lastResult: $lastResult, ')
          ..write('lastError: $lastError, ')
          ..write('lastLog: $lastLog')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    enable,
    cron,
    loginUrl,
    loginUi,
    loginCheckJs,
    comment,
    script,
    header,
    jsLib,
    concurrentRate,
    enabledCookieJar,
    customOrder,
    lastRunAt,
    lastResult,
    lastError,
    lastLog,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AutoTaskRuleRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.enable == this.enable &&
          other.cron == this.cron &&
          other.loginUrl == this.loginUrl &&
          other.loginUi == this.loginUi &&
          other.loginCheckJs == this.loginCheckJs &&
          other.comment == this.comment &&
          other.script == this.script &&
          other.header == this.header &&
          other.jsLib == this.jsLib &&
          other.concurrentRate == this.concurrentRate &&
          other.enabledCookieJar == this.enabledCookieJar &&
          other.customOrder == this.customOrder &&
          other.lastRunAt == this.lastRunAt &&
          other.lastResult == this.lastResult &&
          other.lastError == this.lastError &&
          other.lastLog == this.lastLog);
}

class AutoTaskRulesCompanion extends UpdateCompanion<AutoTaskRuleRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<bool> enable;
  final Value<String?> cron;
  final Value<String?> loginUrl;
  final Value<String?> loginUi;
  final Value<String?> loginCheckJs;
  final Value<String?> comment;
  final Value<String> script;
  final Value<String?> header;
  final Value<String?> jsLib;
  final Value<String?> concurrentRate;
  final Value<bool> enabledCookieJar;
  final Value<int> customOrder;
  final Value<int> lastRunAt;
  final Value<String?> lastResult;
  final Value<String?> lastError;
  final Value<String?> lastLog;
  final Value<int> rowid;
  const AutoTaskRulesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.enable = const Value.absent(),
    this.cron = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.loginUi = const Value.absent(),
    this.loginCheckJs = const Value.absent(),
    this.comment = const Value.absent(),
    this.script = const Value.absent(),
    this.header = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.lastRunAt = const Value.absent(),
    this.lastResult = const Value.absent(),
    this.lastError = const Value.absent(),
    this.lastLog = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AutoTaskRulesCompanion.insert({
    required String id,
    this.name = const Value.absent(),
    this.enable = const Value.absent(),
    this.cron = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.loginUi = const Value.absent(),
    this.loginCheckJs = const Value.absent(),
    this.comment = const Value.absent(),
    this.script = const Value.absent(),
    this.header = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.lastRunAt = const Value.absent(),
    this.lastResult = const Value.absent(),
    this.lastError = const Value.absent(),
    this.lastLog = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id);
  static Insertable<AutoTaskRuleRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<bool>? enable,
    Expression<String>? cron,
    Expression<String>? loginUrl,
    Expression<String>? loginUi,
    Expression<String>? loginCheckJs,
    Expression<String>? comment,
    Expression<String>? script,
    Expression<String>? header,
    Expression<String>? jsLib,
    Expression<String>? concurrentRate,
    Expression<bool>? enabledCookieJar,
    Expression<int>? customOrder,
    Expression<int>? lastRunAt,
    Expression<String>? lastResult,
    Expression<String>? lastError,
    Expression<String>? lastLog,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (enable != null) 'enable': enable,
      if (cron != null) 'cron': cron,
      if (loginUrl != null) 'login_url': loginUrl,
      if (loginUi != null) 'login_ui': loginUi,
      if (loginCheckJs != null) 'login_check_js': loginCheckJs,
      if (comment != null) 'comment': comment,
      if (script != null) 'script': script,
      if (header != null) 'header': header,
      if (jsLib != null) 'js_lib': jsLib,
      if (concurrentRate != null) 'concurrent_rate': concurrentRate,
      if (enabledCookieJar != null) 'enabled_cookie_jar': enabledCookieJar,
      if (customOrder != null) 'custom_order': customOrder,
      if (lastRunAt != null) 'last_run_at': lastRunAt,
      if (lastResult != null) 'last_result': lastResult,
      if (lastError != null) 'last_error': lastError,
      if (lastLog != null) 'last_log': lastLog,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AutoTaskRulesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<bool>? enable,
    Value<String?>? cron,
    Value<String?>? loginUrl,
    Value<String?>? loginUi,
    Value<String?>? loginCheckJs,
    Value<String?>? comment,
    Value<String>? script,
    Value<String?>? header,
    Value<String?>? jsLib,
    Value<String?>? concurrentRate,
    Value<bool>? enabledCookieJar,
    Value<int>? customOrder,
    Value<int>? lastRunAt,
    Value<String?>? lastResult,
    Value<String?>? lastError,
    Value<String?>? lastLog,
    Value<int>? rowid,
  }) {
    return AutoTaskRulesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      enable: enable ?? this.enable,
      cron: cron ?? this.cron,
      loginUrl: loginUrl ?? this.loginUrl,
      loginUi: loginUi ?? this.loginUi,
      loginCheckJs: loginCheckJs ?? this.loginCheckJs,
      comment: comment ?? this.comment,
      script: script ?? this.script,
      header: header ?? this.header,
      jsLib: jsLib ?? this.jsLib,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      customOrder: customOrder ?? this.customOrder,
      lastRunAt: lastRunAt ?? this.lastRunAt,
      lastResult: lastResult ?? this.lastResult,
      lastError: lastError ?? this.lastError,
      lastLog: lastLog ?? this.lastLog,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (enable.present) {
      map['enable'] = Variable<bool>(enable.value);
    }
    if (cron.present) {
      map['cron'] = Variable<String>(cron.value);
    }
    if (loginUrl.present) {
      map['login_url'] = Variable<String>(loginUrl.value);
    }
    if (loginUi.present) {
      map['login_ui'] = Variable<String>(loginUi.value);
    }
    if (loginCheckJs.present) {
      map['login_check_js'] = Variable<String>(loginCheckJs.value);
    }
    if (comment.present) {
      map['comment'] = Variable<String>(comment.value);
    }
    if (script.present) {
      map['script'] = Variable<String>(script.value);
    }
    if (header.present) {
      map['header'] = Variable<String>(header.value);
    }
    if (jsLib.present) {
      map['js_lib'] = Variable<String>(jsLib.value);
    }
    if (concurrentRate.present) {
      map['concurrent_rate'] = Variable<String>(concurrentRate.value);
    }
    if (enabledCookieJar.present) {
      map['enabled_cookie_jar'] = Variable<bool>(enabledCookieJar.value);
    }
    if (customOrder.present) {
      map['custom_order'] = Variable<int>(customOrder.value);
    }
    if (lastRunAt.present) {
      map['last_run_at'] = Variable<int>(lastRunAt.value);
    }
    if (lastResult.present) {
      map['last_result'] = Variable<String>(lastResult.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (lastLog.present) {
      map['last_log'] = Variable<String>(lastLog.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AutoTaskRulesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('enable: $enable, ')
          ..write('cron: $cron, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('loginUi: $loginUi, ')
          ..write('loginCheckJs: $loginCheckJs, ')
          ..write('comment: $comment, ')
          ..write('script: $script, ')
          ..write('header: $header, ')
          ..write('jsLib: $jsLib, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('customOrder: $customOrder, ')
          ..write('lastRunAt: $lastRunAt, ')
          ..write('lastResult: $lastResult, ')
          ..write('lastError: $lastError, ')
          ..write('lastLog: $lastLog, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BookMemosTable extends BookMemos
    with TableInfo<$BookMemosTable, BookMemoRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookMemosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookUrlMeta = const VerificationMeta(
    'bookUrl',
  );
  @override
  late final GeneratedColumn<String> bookUrl = GeneratedColumn<String>(
    'book_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [bookUrl, content, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'book_memos';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookMemoRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_url')) {
      context.handle(
        _bookUrlMeta,
        bookUrl.isAcceptableOrUnknown(data['book_url']!, _bookUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_bookUrlMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookUrl};
  @override
  BookMemoRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookMemoRow(
      bookUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $BookMemosTable createAlias(String alias) {
    return $BookMemosTable(attachedDatabase, alias);
  }
}

class BookMemoRow extends DataClass implements Insertable<BookMemoRow> {
  final String bookUrl;
  final String content;

  /// 毫秒时间戳，恢复时用于判定版本新旧
  final int updatedAt;
  const BookMemoRow({
    required this.bookUrl,
    required this.content,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_url'] = Variable<String>(bookUrl);
    map['content'] = Variable<String>(content);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  BookMemosCompanion toCompanion(bool nullToAbsent) {
    return BookMemosCompanion(
      bookUrl: Value(bookUrl),
      content: Value(content),
      updatedAt: Value(updatedAt),
    );
  }

  factory BookMemoRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookMemoRow(
      bookUrl: serializer.fromJson<String>(json['bookUrl']),
      content: serializer.fromJson<String>(json['content']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookUrl': serializer.toJson<String>(bookUrl),
      'content': serializer.toJson<String>(content),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  BookMemoRow copyWith({String? bookUrl, String? content, int? updatedAt}) =>
      BookMemoRow(
        bookUrl: bookUrl ?? this.bookUrl,
        content: content ?? this.content,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  BookMemoRow copyWithCompanion(BookMemosCompanion data) {
    return BookMemoRow(
      bookUrl: data.bookUrl.present ? data.bookUrl.value : this.bookUrl,
      content: data.content.present ? data.content.value : this.content,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookMemoRow(')
          ..write('bookUrl: $bookUrl, ')
          ..write('content: $content, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(bookUrl, content, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookMemoRow &&
          other.bookUrl == this.bookUrl &&
          other.content == this.content &&
          other.updatedAt == this.updatedAt);
}

class BookMemosCompanion extends UpdateCompanion<BookMemoRow> {
  final Value<String> bookUrl;
  final Value<String> content;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const BookMemosCompanion({
    this.bookUrl = const Value.absent(),
    this.content = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookMemosCompanion.insert({
    required String bookUrl,
    this.content = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : bookUrl = Value(bookUrl),
       updatedAt = Value(updatedAt);
  static Insertable<BookMemoRow> custom({
    Expression<String>? bookUrl,
    Expression<String>? content,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookUrl != null) 'book_url': bookUrl,
      if (content != null) 'content': content,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookMemosCompanion copyWith({
    Value<String>? bookUrl,
    Value<String>? content,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return BookMemosCompanion(
      bookUrl: bookUrl ?? this.bookUrl,
      content: content ?? this.content,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookUrl.present) {
      map['book_url'] = Variable<String>(bookUrl.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookMemosCompanion(')
          ..write('bookUrl: $bookUrl, ')
          ..write('content: $content, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BookSourceCheckStatesTable extends BookSourceCheckStates
    with TableInfo<$BookSourceCheckStatesTable, BookSourceCheckState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookSourceCheckStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookSourceUrlMeta = const VerificationMeta(
    'bookSourceUrl',
  );
  @override
  late final GeneratedColumn<String> bookSourceUrl = GeneratedColumn<String>(
    'book_source_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<String> revision = GeneratedColumn<String>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sourceRevisionMeta = const VerificationMeta(
    'sourceRevision',
  );
  @override
  late final GeneratedColumn<String> sourceRevision = GeneratedColumn<String>(
    'source_revision',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('NEEDS_CHECK'),
  );
  static const VerificationMeta _checkedAtMeta = const VerificationMeta(
    'checkedAt',
  );
  @override
  late final GeneratedColumn<int> checkedAt = GeneratedColumn<int>(
    'checked_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _detailMeta = const VerificationMeta('detail');
  @override
  late final GeneratedColumn<String> detail = GeneratedColumn<String>(
    'detail',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    bookSourceUrl,
    revision,
    sourceRevision,
    status,
    checkedAt,
    detail,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'book_source_check_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookSourceCheckState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_source_url')) {
      context.handle(
        _bookSourceUrlMeta,
        bookSourceUrl.isAcceptableOrUnknown(
          data['book_source_url']!,
          _bookSourceUrlMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_bookSourceUrlMeta);
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    if (data.containsKey('source_revision')) {
      context.handle(
        _sourceRevisionMeta,
        sourceRevision.isAcceptableOrUnknown(
          data['source_revision']!,
          _sourceRevisionMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('checked_at')) {
      context.handle(
        _checkedAtMeta,
        checkedAt.isAcceptableOrUnknown(data['checked_at']!, _checkedAtMeta),
      );
    }
    if (data.containsKey('detail')) {
      context.handle(
        _detailMeta,
        detail.isAcceptableOrUnknown(data['detail']!, _detailMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookSourceUrl};
  @override
  BookSourceCheckState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookSourceCheckState(
      bookSourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_source_url'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}revision'],
      )!,
      sourceRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_revision'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      checkedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}checked_at'],
      )!,
      detail: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}detail'],
      )!,
    );
  }

  @override
  $BookSourceCheckStatesTable createAlias(String alias) {
    return $BookSourceCheckStatesTable(attachedDatabase, alias);
  }
}

class BookSourceCheckState extends DataClass
    implements Insertable<BookSourceCheckState> {
  final String bookSourceUrl;
  final String revision;
  final String sourceRevision;
  final String status;
  final int checkedAt;
  final String detail;
  const BookSourceCheckState({
    required this.bookSourceUrl,
    required this.revision,
    required this.sourceRevision,
    required this.status,
    required this.checkedAt,
    required this.detail,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_source_url'] = Variable<String>(bookSourceUrl);
    map['revision'] = Variable<String>(revision);
    map['source_revision'] = Variable<String>(sourceRevision);
    map['status'] = Variable<String>(status);
    map['checked_at'] = Variable<int>(checkedAt);
    map['detail'] = Variable<String>(detail);
    return map;
  }

  BookSourceCheckStatesCompanion toCompanion(bool nullToAbsent) {
    return BookSourceCheckStatesCompanion(
      bookSourceUrl: Value(bookSourceUrl),
      revision: Value(revision),
      sourceRevision: Value(sourceRevision),
      status: Value(status),
      checkedAt: Value(checkedAt),
      detail: Value(detail),
    );
  }

  factory BookSourceCheckState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookSourceCheckState(
      bookSourceUrl: serializer.fromJson<String>(json['bookSourceUrl']),
      revision: serializer.fromJson<String>(json['revision']),
      sourceRevision: serializer.fromJson<String>(json['sourceRevision']),
      status: serializer.fromJson<String>(json['status']),
      checkedAt: serializer.fromJson<int>(json['checkedAt']),
      detail: serializer.fromJson<String>(json['detail']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookSourceUrl': serializer.toJson<String>(bookSourceUrl),
      'revision': serializer.toJson<String>(revision),
      'sourceRevision': serializer.toJson<String>(sourceRevision),
      'status': serializer.toJson<String>(status),
      'checkedAt': serializer.toJson<int>(checkedAt),
      'detail': serializer.toJson<String>(detail),
    };
  }

  BookSourceCheckState copyWith({
    String? bookSourceUrl,
    String? revision,
    String? sourceRevision,
    String? status,
    int? checkedAt,
    String? detail,
  }) => BookSourceCheckState(
    bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
    revision: revision ?? this.revision,
    sourceRevision: sourceRevision ?? this.sourceRevision,
    status: status ?? this.status,
    checkedAt: checkedAt ?? this.checkedAt,
    detail: detail ?? this.detail,
  );
  BookSourceCheckState copyWithCompanion(BookSourceCheckStatesCompanion data) {
    return BookSourceCheckState(
      bookSourceUrl: data.bookSourceUrl.present
          ? data.bookSourceUrl.value
          : this.bookSourceUrl,
      revision: data.revision.present ? data.revision.value : this.revision,
      sourceRevision: data.sourceRevision.present
          ? data.sourceRevision.value
          : this.sourceRevision,
      status: data.status.present ? data.status.value : this.status,
      checkedAt: data.checkedAt.present ? data.checkedAt.value : this.checkedAt,
      detail: data.detail.present ? data.detail.value : this.detail,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookSourceCheckState(')
          ..write('bookSourceUrl: $bookSourceUrl, ')
          ..write('revision: $revision, ')
          ..write('sourceRevision: $sourceRevision, ')
          ..write('status: $status, ')
          ..write('checkedAt: $checkedAt, ')
          ..write('detail: $detail')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    bookSourceUrl,
    revision,
    sourceRevision,
    status,
    checkedAt,
    detail,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookSourceCheckState &&
          other.bookSourceUrl == this.bookSourceUrl &&
          other.revision == this.revision &&
          other.sourceRevision == this.sourceRevision &&
          other.status == this.status &&
          other.checkedAt == this.checkedAt &&
          other.detail == this.detail);
}

class BookSourceCheckStatesCompanion
    extends UpdateCompanion<BookSourceCheckState> {
  final Value<String> bookSourceUrl;
  final Value<String> revision;
  final Value<String> sourceRevision;
  final Value<String> status;
  final Value<int> checkedAt;
  final Value<String> detail;
  final Value<int> rowid;
  const BookSourceCheckStatesCompanion({
    this.bookSourceUrl = const Value.absent(),
    this.revision = const Value.absent(),
    this.sourceRevision = const Value.absent(),
    this.status = const Value.absent(),
    this.checkedAt = const Value.absent(),
    this.detail = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookSourceCheckStatesCompanion.insert({
    required String bookSourceUrl,
    this.revision = const Value.absent(),
    this.sourceRevision = const Value.absent(),
    this.status = const Value.absent(),
    this.checkedAt = const Value.absent(),
    this.detail = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : bookSourceUrl = Value(bookSourceUrl);
  static Insertable<BookSourceCheckState> custom({
    Expression<String>? bookSourceUrl,
    Expression<String>? revision,
    Expression<String>? sourceRevision,
    Expression<String>? status,
    Expression<int>? checkedAt,
    Expression<String>? detail,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookSourceUrl != null) 'book_source_url': bookSourceUrl,
      if (revision != null) 'revision': revision,
      if (sourceRevision != null) 'source_revision': sourceRevision,
      if (status != null) 'status': status,
      if (checkedAt != null) 'checked_at': checkedAt,
      if (detail != null) 'detail': detail,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookSourceCheckStatesCompanion copyWith({
    Value<String>? bookSourceUrl,
    Value<String>? revision,
    Value<String>? sourceRevision,
    Value<String>? status,
    Value<int>? checkedAt,
    Value<String>? detail,
    Value<int>? rowid,
  }) {
    return BookSourceCheckStatesCompanion(
      bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
      revision: revision ?? this.revision,
      sourceRevision: sourceRevision ?? this.sourceRevision,
      status: status ?? this.status,
      checkedAt: checkedAt ?? this.checkedAt,
      detail: detail ?? this.detail,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookSourceUrl.present) {
      map['book_source_url'] = Variable<String>(bookSourceUrl.value);
    }
    if (revision.present) {
      map['revision'] = Variable<String>(revision.value);
    }
    if (sourceRevision.present) {
      map['source_revision'] = Variable<String>(sourceRevision.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (checkedAt.present) {
      map['checked_at'] = Variable<int>(checkedAt.value);
    }
    if (detail.present) {
      map['detail'] = Variable<String>(detail.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookSourceCheckStatesCompanion(')
          ..write('bookSourceUrl: $bookSourceUrl, ')
          ..write('revision: $revision, ')
          ..write('sourceRevision: $sourceRevision, ')
          ..write('status: $status, ')
          ..write('checkedAt: $checkedAt, ')
          ..write('detail: $detail, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $BooksTable books = $BooksTable(this);
  late final $BookGroupsTable bookGroups = $BookGroupsTable(this);
  late final $BookSourcesTable bookSources = $BookSourcesTable(this);
  late final $ChaptersTable chapters = $ChaptersTable(this);
  late final $ReplaceRulesTable replaceRules = $ReplaceRulesTable(this);
  late final $SearchBooksTable searchBooks = $SearchBooksTable(this);
  late final $SearchKeywordsTable searchKeywords = $SearchKeywordsTable(this);
  late final $CookiesTable cookies = $CookiesTable(this);
  late final $RssSourcesTable rssSources = $RssSourcesTable(this);
  late final $BookmarksTable bookmarks = $BookmarksTable(this);
  late final $RssArticlesTable rssArticles = $RssArticlesTable(this);
  late final $RssReadRecordsTable rssReadRecords = $RssReadRecordsTable(this);
  late final $RssStarsTable rssStars = $RssStarsTable(this);
  late final $TxtTocRulesTable txtTocRules = $TxtTocRulesTable(this);
  late final $ReadRecordsTable readRecords = $ReadRecordsTable(this);
  late final $HttpTTSTable httpTTS = $HttpTTSTable(this);
  late final $CachesTable caches = $CachesTable(this);
  late final $RuleSubsTable ruleSubs = $RuleSubsTable(this);
  late final $DictRulesTable dictRules = $DictRulesTable(this);
  late final $KeyboardAssistsTable keyboardAssists = $KeyboardAssistsTable(
    this,
  );
  late final $ServersTable servers = $ServersTable(this);
  late final $HighlightRulesTable highlightRules = $HighlightRulesTable(this);
  late final $HighlightsTable highlights = $HighlightsTable(this);
  late final $AutoTaskRulesTable autoTaskRules = $AutoTaskRulesTable(this);
  late final $BookMemosTable bookMemos = $BookMemosTable(this);
  late final $BookSourceCheckStatesTable bookSourceCheckStates =
      $BookSourceCheckStatesTable(this);
  late final Index indexBooksNameAuthor = Index(
    'index_books_name_author',
    'CREATE UNIQUE INDEX index_books_name_author ON books (name, author)',
  );
  late final Index indexBooksDurChapterTime = Index(
    'index_books_dur_chapter_time',
    'CREATE INDEX index_books_dur_chapter_time ON books (dur_chapter_time)',
  );
  late final Index indexBooksOrigin = Index(
    'index_books_origin',
    'CREATE INDEX index_books_origin ON books (origin)',
  );
  late final Index indexBookSourcesBookSourceUrl = Index(
    'index_book_sources_bookSourceUrl',
    'CREATE INDEX index_book_sources_bookSourceUrl ON book_sources (book_source_url)',
  );
  late final Index indexChaptersBookUrl = Index(
    'index_chapters_bookUrl',
    'CREATE INDEX index_chapters_bookUrl ON chapters (book_url)',
  );
  late final Index indexChaptersBookUrlIndex = Index(
    'index_chapters_bookUrl_index',
    'CREATE UNIQUE INDEX index_chapters_bookUrl_index ON chapters (book_url, "index")',
  );
  late final Index indexReplaceRulesId = Index(
    'index_replace_rules_id',
    'CREATE INDEX index_replace_rules_id ON replace_rules (id)',
  );
  late final Index indexSearchBooksBookUrl = Index(
    'index_search_books_bookUrl',
    'CREATE UNIQUE INDEX index_search_books_bookUrl ON search_books (book_url)',
  );
  late final Index indexSearchBooksOrigin = Index(
    'index_search_books_origin',
    'CREATE INDEX index_search_books_origin ON search_books (origin)',
  );
  late final Index indexSearchBooksNameAuthor = Index(
    'index_search_books_name_author',
    'CREATE INDEX index_search_books_name_author ON search_books (name, author)',
  );
  late final Index indexSearchKeywordsWord = Index(
    'index_search_keywords_word',
    'CREATE UNIQUE INDEX index_search_keywords_word ON search_keywords (word)',
  );
  late final Index indexCookiesUrl = Index(
    'index_cookies_url',
    'CREATE UNIQUE INDEX index_cookies_url ON cookies (url)',
  );
  late final Index indexRssSourcesSourceUrl = Index(
    'index_rss_sources_sourceUrl',
    'CREATE INDEX index_rss_sources_sourceUrl ON rssSources (source_url)',
  );
  late final Index indexBookmarksBookNameBookAuthor = Index(
    'index_bookmarks_bookName_bookAuthor',
    'CREATE INDEX index_bookmarks_bookName_bookAuthor ON bookmarks (book_name, book_author)',
  );
  late final Index indexRssArticlesOriginSortOrder = Index(
    'index_rss_articles_origin_sort_order',
    'CREATE INDEX index_rss_articles_origin_sort_order ON rssArticles (origin, sort, "order")',
  );
  late final Index indexRssStarsGroupStarTime = Index(
    'index_rss_stars_group_star_time',
    'CREATE INDEX index_rss_stars_group_star_time ON rssStars ("group", star_time)',
  );
  late final Index indexReadRecordsBookName = Index(
    'index_read_records_book_name',
    'CREATE INDEX index_read_records_book_name ON read_records (book_name)',
  );
  late final Index indexReadRecordsSnapshot = Index(
    'index_read_records_snapshot',
    'CREATE INDEX index_read_records_snapshot ON read_records (book_name, author, last_read)',
  );
  late final Index indexReadRecordsSnapshotOrder = Index(
    'index_read_records_snapshot_order',
    'CREATE INDEX index_read_records_snapshot_order ON read_records (book_name, last_read, device_id, author)',
  );
  late final Index indexCachesKey = Index(
    'index_caches_key',
    'CREATE UNIQUE INDEX index_caches_key ON caches ("key")',
  );
  late final Index indexHighlightRulesUuid = Index(
    'index_highlightRules_uuid',
    'CREATE UNIQUE INDEX index_highlightRules_uuid ON highlightRules (uuid)',
  );
  late final Index indexHighlightsBookUrl = Index(
    'index_highlights_bookUrl',
    'CREATE INDEX index_highlights_bookUrl ON highlights (book_url)',
  );
  late final Index indexAutoTaskRulesEnableOrder = Index(
    'index_auto_task_rules_enable_order',
    'CREATE INDEX index_auto_task_rules_enable_order ON auto_task_rules (enable, custom_order)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    books,
    bookGroups,
    bookSources,
    chapters,
    replaceRules,
    searchBooks,
    searchKeywords,
    cookies,
    rssSources,
    bookmarks,
    rssArticles,
    rssReadRecords,
    rssStars,
    txtTocRules,
    readRecords,
    httpTTS,
    caches,
    ruleSubs,
    dictRules,
    keyboardAssists,
    servers,
    highlightRules,
    highlights,
    autoTaskRules,
    bookMemos,
    bookSourceCheckStates,
    indexBooksNameAuthor,
    indexBooksDurChapterTime,
    indexBooksOrigin,
    indexBookSourcesBookSourceUrl,
    indexChaptersBookUrl,
    indexChaptersBookUrlIndex,
    indexReplaceRulesId,
    indexSearchBooksBookUrl,
    indexSearchBooksOrigin,
    indexSearchBooksNameAuthor,
    indexSearchKeywordsWord,
    indexCookiesUrl,
    indexRssSourcesSourceUrl,
    indexBookmarksBookNameBookAuthor,
    indexRssArticlesOriginSortOrder,
    indexRssStarsGroupStarTime,
    indexReadRecordsBookName,
    indexReadRecordsSnapshot,
    indexReadRecordsSnapshotOrder,
    indexCachesKey,
    indexHighlightRulesUuid,
    indexHighlightsBookUrl,
    indexAutoTaskRulesEnableOrder,
  ];
}

typedef $$BooksTableCreateCompanionBuilder = BooksCompanion Function({
  required String bookUrl,
  Value<String> tocUrl,
  Value<String> origin,
  Value<String> originName,
  Value<String> name,
  Value<String> author,
  Value<String?> kind,
  Value<String?> customTag,
  Value<String?> coverUrl,
  Value<String?> customCoverUrl,
  Value<String?> intro,
  Value<String?> customIntro,
  Value<String?> charset,
  Value<int> type,
  Value<int> group,
  Value<String?> latestChapterTitle,
  Value<int> latestChapterTime,
  Value<int> lastCheckTime,
  Value<int> lastCheckCount,
  Value<int> totalChapterNum,
  Value<String?> durChapterTitle,
  Value<int> durChapterIndex,
  Value<int> durChapterPos,
  Value<int> durChapterTime,
  Value<String?> wordCount,
  Value<int> canUpdate,
  Value<int> order,
  Value<int> originOrder,
  Value<String?> variable,
  Value<String?> readConfig,
  Value<int> syncTime,
  Value<String?> persistedCoverUrl,
  Value<int> durVolumeIndex,
  Value<int> chapterInVolumeIndex,
  Value<int> rowid,
});
typedef $$BooksTableUpdateCompanionBuilder = BooksCompanion Function({
  Value<String> bookUrl,
  Value<String> tocUrl,
  Value<String> origin,
  Value<String> originName,
  Value<String> name,
  Value<String> author,
  Value<String?> kind,
  Value<String?> customTag,
  Value<String?> coverUrl,
  Value<String?> customCoverUrl,
  Value<String?> intro,
  Value<String?> customIntro,
  Value<String?> charset,
  Value<int> type,
  Value<int> group,
  Value<String?> latestChapterTitle,
  Value<int> latestChapterTime,
  Value<int> lastCheckTime,
  Value<int> lastCheckCount,
  Value<int> totalChapterNum,
  Value<String?> durChapterTitle,
  Value<int> durChapterIndex,
  Value<int> durChapterPos,
  Value<int> durChapterTime,
  Value<String?> wordCount,
  Value<int> canUpdate,
  Value<int> order,
  Value<int> originOrder,
  Value<String?> variable,
  Value<String?> readConfig,
  Value<int> syncTime,
  Value<String?> persistedCoverUrl,
  Value<int> durVolumeIndex,
  Value<int> chapterInVolumeIndex,
  Value<int> rowid,
});

class $$BooksTableFilterComposer extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tocUrl => $composableBuilder(
    column: $table.tocUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originName => $composableBuilder(
    column: $table.originName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customTag => $composableBuilder(
    column: $table.customTag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customCoverUrl => $composableBuilder(
    column: $table.customCoverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get intro => $composableBuilder(
    column: $table.intro,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customIntro => $composableBuilder(
    column: $table.customIntro,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get charset => $composableBuilder(
    column: $table.charset,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get latestChapterTitle => $composableBuilder(
    column: $table.latestChapterTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get latestChapterTime => $composableBuilder(
    column: $table.latestChapterTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastCheckTime => $composableBuilder(
    column: $table.lastCheckTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastCheckCount => $composableBuilder(
    column: $table.lastCheckCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalChapterNum => $composableBuilder(
    column: $table.totalChapterNum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get durChapterTitle => $composableBuilder(
    column: $table.durChapterTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durChapterIndex => $composableBuilder(
    column: $table.durChapterIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durChapterPos => $composableBuilder(
    column: $table.durChapterPos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durChapterTime => $composableBuilder(
    column: $table.durChapterTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get wordCount => $composableBuilder(
    column: $table.wordCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get canUpdate => $composableBuilder(
    column: $table.canUpdate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get originOrder => $composableBuilder(
    column: $table.originOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get readConfig => $composableBuilder(
    column: $table.readConfig,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get syncTime => $composableBuilder(
    column: $table.syncTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get persistedCoverUrl => $composableBuilder(
    column: $table.persistedCoverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durVolumeIndex => $composableBuilder(
    column: $table.durVolumeIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chapterInVolumeIndex => $composableBuilder(
    column: $table.chapterInVolumeIndex,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BooksTableOrderingComposer
    extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tocUrl => $composableBuilder(
    column: $table.tocUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originName => $composableBuilder(
    column: $table.originName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customTag => $composableBuilder(
    column: $table.customTag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customCoverUrl => $composableBuilder(
    column: $table.customCoverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get intro => $composableBuilder(
    column: $table.intro,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customIntro => $composableBuilder(
    column: $table.customIntro,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get charset => $composableBuilder(
    column: $table.charset,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get latestChapterTitle => $composableBuilder(
    column: $table.latestChapterTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get latestChapterTime => $composableBuilder(
    column: $table.latestChapterTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastCheckTime => $composableBuilder(
    column: $table.lastCheckTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastCheckCount => $composableBuilder(
    column: $table.lastCheckCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalChapterNum => $composableBuilder(
    column: $table.totalChapterNum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get durChapterTitle => $composableBuilder(
    column: $table.durChapterTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durChapterIndex => $composableBuilder(
    column: $table.durChapterIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durChapterPos => $composableBuilder(
    column: $table.durChapterPos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durChapterTime => $composableBuilder(
    column: $table.durChapterTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get wordCount => $composableBuilder(
    column: $table.wordCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get canUpdate => $composableBuilder(
    column: $table.canUpdate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get originOrder => $composableBuilder(
    column: $table.originOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get readConfig => $composableBuilder(
    column: $table.readConfig,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get syncTime => $composableBuilder(
    column: $table.syncTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get persistedCoverUrl => $composableBuilder(
    column: $table.persistedCoverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durVolumeIndex => $composableBuilder(
    column: $table.durVolumeIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chapterInVolumeIndex => $composableBuilder(
    column: $table.chapterInVolumeIndex,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BooksTableAnnotationComposer
    extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get bookUrl =>
      $composableBuilder(column: $table.bookUrl, builder: (column) => column);

  GeneratedColumn<String> get tocUrl =>
      $composableBuilder(column: $table.tocUrl, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<String> get originName => $composableBuilder(
    column: $table.originName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get customTag =>
      $composableBuilder(column: $table.customTag, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get customCoverUrl => $composableBuilder(
    column: $table.customCoverUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get intro =>
      $composableBuilder(column: $table.intro, builder: (column) => column);

  GeneratedColumn<String> get customIntro => $composableBuilder(
    column: $table.customIntro,
    builder: (column) => column,
  );

  GeneratedColumn<String> get charset =>
      $composableBuilder(column: $table.charset, builder: (column) => column);

  GeneratedColumn<int> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get group =>
      $composableBuilder(column: $table.group, builder: (column) => column);

  GeneratedColumn<String> get latestChapterTitle => $composableBuilder(
    column: $table.latestChapterTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get latestChapterTime => $composableBuilder(
    column: $table.latestChapterTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastCheckTime => $composableBuilder(
    column: $table.lastCheckTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastCheckCount => $composableBuilder(
    column: $table.lastCheckCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalChapterNum => $composableBuilder(
    column: $table.totalChapterNum,
    builder: (column) => column,
  );

  GeneratedColumn<String> get durChapterTitle => $composableBuilder(
    column: $table.durChapterTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durChapterIndex => $composableBuilder(
    column: $table.durChapterIndex,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durChapterPos => $composableBuilder(
    column: $table.durChapterPos,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durChapterTime => $composableBuilder(
    column: $table.durChapterTime,
    builder: (column) => column,
  );

  GeneratedColumn<String> get wordCount =>
      $composableBuilder(column: $table.wordCount, builder: (column) => column);

  GeneratedColumn<int> get canUpdate =>
      $composableBuilder(column: $table.canUpdate, builder: (column) => column);

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);

  GeneratedColumn<int> get originOrder => $composableBuilder(
    column: $table.originOrder,
    builder: (column) => column,
  );

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<String> get readConfig => $composableBuilder(
    column: $table.readConfig,
    builder: (column) => column,
  );

  GeneratedColumn<int> get syncTime =>
      $composableBuilder(column: $table.syncTime, builder: (column) => column);

  GeneratedColumn<String> get persistedCoverUrl => $composableBuilder(
    column: $table.persistedCoverUrl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durVolumeIndex => $composableBuilder(
    column: $table.durVolumeIndex,
    builder: (column) => column,
  );

  GeneratedColumn<int> get chapterInVolumeIndex => $composableBuilder(
    column: $table.chapterInVolumeIndex,
    builder: (column) => column,
  );
}

class $$BooksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BooksTable,
          Book,
          $$BooksTableFilterComposer,
          $$BooksTableOrderingComposer,
          $$BooksTableAnnotationComposer,
          $$BooksTableCreateCompanionBuilder,
          $$BooksTableUpdateCompanionBuilder,
          (Book, BaseReferences<_$AppDatabase, $BooksTable, Book>),
          Book,
          PrefetchHooks Function()
        > {
  $$BooksTableTableManager(_$AppDatabase db, $BooksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BooksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BooksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BooksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> bookUrl = const Value.absent(),
                Value<String> tocUrl = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<String> originName = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> author = const Value.absent(),
                Value<String?> kind = const Value.absent(),
                Value<String?> customTag = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> customCoverUrl = const Value.absent(),
                Value<String?> intro = const Value.absent(),
                Value<String?> customIntro = const Value.absent(),
                Value<String?> charset = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<int> group = const Value.absent(),
                Value<String?> latestChapterTitle = const Value.absent(),
                Value<int> latestChapterTime = const Value.absent(),
                Value<int> lastCheckTime = const Value.absent(),
                Value<int> lastCheckCount = const Value.absent(),
                Value<int> totalChapterNum = const Value.absent(),
                Value<String?> durChapterTitle = const Value.absent(),
                Value<int> durChapterIndex = const Value.absent(),
                Value<int> durChapterPos = const Value.absent(),
                Value<int> durChapterTime = const Value.absent(),
                Value<String?> wordCount = const Value.absent(),
                Value<int> canUpdate = const Value.absent(),
                Value<int> order = const Value.absent(),
                Value<int> originOrder = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<String?> readConfig = const Value.absent(),
                Value<int> syncTime = const Value.absent(),
                Value<String?> persistedCoverUrl = const Value.absent(),
                Value<int> durVolumeIndex = const Value.absent(),
                Value<int> chapterInVolumeIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BooksCompanion(
                bookUrl: bookUrl,
                tocUrl: tocUrl,
                origin: origin,
                originName: originName,
                name: name,
                author: author,
                kind: kind,
                customTag: customTag,
                coverUrl: coverUrl,
                customCoverUrl: customCoverUrl,
                intro: intro,
                customIntro: customIntro,
                charset: charset,
                type: type,
                group: group,
                latestChapterTitle: latestChapterTitle,
                latestChapterTime: latestChapterTime,
                lastCheckTime: lastCheckTime,
                lastCheckCount: lastCheckCount,
                totalChapterNum: totalChapterNum,
                durChapterTitle: durChapterTitle,
                durChapterIndex: durChapterIndex,
                durChapterPos: durChapterPos,
                durChapterTime: durChapterTime,
                wordCount: wordCount,
                canUpdate: canUpdate,
                order: order,
                originOrder: originOrder,
                variable: variable,
                readConfig: readConfig,
                syncTime: syncTime,
                persistedCoverUrl: persistedCoverUrl,
                durVolumeIndex: durVolumeIndex,
                chapterInVolumeIndex: chapterInVolumeIndex,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bookUrl,
                Value<String> tocUrl = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<String> originName = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> author = const Value.absent(),
                Value<String?> kind = const Value.absent(),
                Value<String?> customTag = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> customCoverUrl = const Value.absent(),
                Value<String?> intro = const Value.absent(),
                Value<String?> customIntro = const Value.absent(),
                Value<String?> charset = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<int> group = const Value.absent(),
                Value<String?> latestChapterTitle = const Value.absent(),
                Value<int> latestChapterTime = const Value.absent(),
                Value<int> lastCheckTime = const Value.absent(),
                Value<int> lastCheckCount = const Value.absent(),
                Value<int> totalChapterNum = const Value.absent(),
                Value<String?> durChapterTitle = const Value.absent(),
                Value<int> durChapterIndex = const Value.absent(),
                Value<int> durChapterPos = const Value.absent(),
                Value<int> durChapterTime = const Value.absent(),
                Value<String?> wordCount = const Value.absent(),
                Value<int> canUpdate = const Value.absent(),
                Value<int> order = const Value.absent(),
                Value<int> originOrder = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<String?> readConfig = const Value.absent(),
                Value<int> syncTime = const Value.absent(),
                Value<String?> persistedCoverUrl = const Value.absent(),
                Value<int> durVolumeIndex = const Value.absent(),
                Value<int> chapterInVolumeIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BooksCompanion.insert(
                bookUrl: bookUrl,
                tocUrl: tocUrl,
                origin: origin,
                originName: originName,
                name: name,
                author: author,
                kind: kind,
                customTag: customTag,
                coverUrl: coverUrl,
                customCoverUrl: customCoverUrl,
                intro: intro,
                customIntro: customIntro,
                charset: charset,
                type: type,
                group: group,
                latestChapterTitle: latestChapterTitle,
                latestChapterTime: latestChapterTime,
                lastCheckTime: lastCheckTime,
                lastCheckCount: lastCheckCount,
                totalChapterNum: totalChapterNum,
                durChapterTitle: durChapterTitle,
                durChapterIndex: durChapterIndex,
                durChapterPos: durChapterPos,
                durChapterTime: durChapterTime,
                wordCount: wordCount,
                canUpdate: canUpdate,
                order: order,
                originOrder: originOrder,
                variable: variable,
                readConfig: readConfig,
                syncTime: syncTime,
                persistedCoverUrl: persistedCoverUrl,
                durVolumeIndex: durVolumeIndex,
                chapterInVolumeIndex: chapterInVolumeIndex,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BooksTable, Book>(table),
                  BaseReferences<_$AppDatabase, $BooksTable, Book>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BooksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BooksTable,
      Book,
      $$BooksTableFilterComposer,
      $$BooksTableOrderingComposer,
      $$BooksTableAnnotationComposer,
      $$BooksTableCreateCompanionBuilder,
      $$BooksTableUpdateCompanionBuilder,
      (Book, BaseReferences<_$AppDatabase, $BooksTable, Book>),
      Book,
      PrefetchHooks Function()
    >;
typedef $$BookGroupsTableCreateCompanionBuilder = BookGroupsCompanion Function({
  Value<int> groupId,
  required String groupName,
  Value<String?> cover,
  required int order,
  Value<int> enableRefresh,
  Value<int> show,
  Value<int> bookSort,
  Value<int> onlyUpdateRead,
});
typedef $$BookGroupsTableUpdateCompanionBuilder = BookGroupsCompanion Function({
  Value<int> groupId,
  Value<String> groupName,
  Value<String?> cover,
  Value<int> order,
  Value<int> enableRefresh,
  Value<int> show,
  Value<int> bookSort,
  Value<int> onlyUpdateRead,
});

class $$BookGroupsTableFilterComposer
    extends Composer<_$AppDatabase, $BookGroupsTable> {
  $$BookGroupsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get groupId => $composableBuilder(
    column: $table.groupId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get groupName => $composableBuilder(
    column: $table.groupName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cover => $composableBuilder(
    column: $table.cover,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enableRefresh => $composableBuilder(
    column: $table.enableRefresh,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get show => $composableBuilder(
    column: $table.show,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bookSort => $composableBuilder(
    column: $table.bookSort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get onlyUpdateRead => $composableBuilder(
    column: $table.onlyUpdateRead,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookGroupsTableOrderingComposer
    extends Composer<_$AppDatabase, $BookGroupsTable> {
  $$BookGroupsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get groupId => $composableBuilder(
    column: $table.groupId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get groupName => $composableBuilder(
    column: $table.groupName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cover => $composableBuilder(
    column: $table.cover,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enableRefresh => $composableBuilder(
    column: $table.enableRefresh,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get show => $composableBuilder(
    column: $table.show,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bookSort => $composableBuilder(
    column: $table.bookSort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get onlyUpdateRead => $composableBuilder(
    column: $table.onlyUpdateRead,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookGroupsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookGroupsTable> {
  $$BookGroupsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => column);

  GeneratedColumn<String> get groupName =>
      $composableBuilder(column: $table.groupName, builder: (column) => column);

  GeneratedColumn<String> get cover =>
      $composableBuilder(column: $table.cover, builder: (column) => column);

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);

  GeneratedColumn<int> get enableRefresh => $composableBuilder(
    column: $table.enableRefresh,
    builder: (column) => column,
  );

  GeneratedColumn<int> get show =>
      $composableBuilder(column: $table.show, builder: (column) => column);

  GeneratedColumn<int> get bookSort =>
      $composableBuilder(column: $table.bookSort, builder: (column) => column);

  GeneratedColumn<int> get onlyUpdateRead => $composableBuilder(
    column: $table.onlyUpdateRead,
    builder: (column) => column,
  );
}

class $$BookGroupsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookGroupsTable,
          BookGroup,
          $$BookGroupsTableFilterComposer,
          $$BookGroupsTableOrderingComposer,
          $$BookGroupsTableAnnotationComposer,
          $$BookGroupsTableCreateCompanionBuilder,
          $$BookGroupsTableUpdateCompanionBuilder,
          (
            BookGroup,
            BaseReferences<_$AppDatabase, $BookGroupsTable, BookGroup>,
          ),
          BookGroup,
          PrefetchHooks Function()
        > {
  $$BookGroupsTableTableManager(_$AppDatabase db, $BookGroupsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookGroupsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookGroupsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookGroupsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> groupId = const Value.absent(),
                Value<String> groupName = const Value.absent(),
                Value<String?> cover = const Value.absent(),
                Value<int> order = const Value.absent(),
                Value<int> enableRefresh = const Value.absent(),
                Value<int> show = const Value.absent(),
                Value<int> bookSort = const Value.absent(),
                Value<int> onlyUpdateRead = const Value.absent(),
              }) => BookGroupsCompanion(
                groupId: groupId,
                groupName: groupName,
                cover: cover,
                order: order,
                enableRefresh: enableRefresh,
                show: show,
                bookSort: bookSort,
                onlyUpdateRead: onlyUpdateRead,
              ),
          createCompanionCallback:
              ({
                Value<int> groupId = const Value.absent(),
                required String groupName,
                Value<String?> cover = const Value.absent(),
                required int order,
                Value<int> enableRefresh = const Value.absent(),
                Value<int> show = const Value.absent(),
                Value<int> bookSort = const Value.absent(),
                Value<int> onlyUpdateRead = const Value.absent(),
              }) => BookGroupsCompanion.insert(
                groupId: groupId,
                groupName: groupName,
                cover: cover,
                order: order,
                enableRefresh: enableRefresh,
                show: show,
                bookSort: bookSort,
                onlyUpdateRead: onlyUpdateRead,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BookGroupsTable, BookGroup>(table),
                  BaseReferences<_$AppDatabase, $BookGroupsTable, BookGroup>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BookGroupsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookGroupsTable,
      BookGroup,
      $$BookGroupsTableFilterComposer,
      $$BookGroupsTableOrderingComposer,
      $$BookGroupsTableAnnotationComposer,
      $$BookGroupsTableCreateCompanionBuilder,
      $$BookGroupsTableUpdateCompanionBuilder,
      (BookGroup, BaseReferences<_$AppDatabase, $BookGroupsTable, BookGroup>),
      BookGroup,
      PrefetchHooks Function()
    >;
typedef $$BookSourcesTableCreateCompanionBuilder =
    BookSourcesCompanion Function({
      required String bookSourceUrl,
      required String bookSourceName,
      Value<String?> bookSourceGroup,
      required int bookSourceType,
      Value<String?> bookUrlPattern,
      Value<int> customOrder,
      Value<int> enabled,
      Value<int> enabledExplore,
      Value<String?> jsLib,
      Value<int?> enabledCookieJar,
      Value<String?> concurrentRate,
      Value<String?> header,
      Value<String?> loginUrl,
      Value<String?> loginUi,
      Value<String?> loginCheckJs,
      Value<String?> coverDecodeJs,
      Value<String?> bookSourceComment,
      Value<String?> variableComment,
      required int lastUpdateTime,
      required int respondTime,
      required int weight,
      Value<String?> exploreUrl,
      Value<String?> exploreScreen,
      Value<String?> ruleExplore,
      Value<String?> searchUrl,
      Value<String?> ruleSearch,
      Value<String?> ruleBookInfo,
      Value<String?> ruleToc,
      Value<String?> ruleContent,
      Value<String?> ruleReview,
      Value<String?> mainJs,
      Value<int> eventListener,
      Value<int> customButton,
      Value<int> rowid,
    });
typedef $$BookSourcesTableUpdateCompanionBuilder =
    BookSourcesCompanion Function({
      Value<String> bookSourceUrl,
      Value<String> bookSourceName,
      Value<String?> bookSourceGroup,
      Value<int> bookSourceType,
      Value<String?> bookUrlPattern,
      Value<int> customOrder,
      Value<int> enabled,
      Value<int> enabledExplore,
      Value<String?> jsLib,
      Value<int?> enabledCookieJar,
      Value<String?> concurrentRate,
      Value<String?> header,
      Value<String?> loginUrl,
      Value<String?> loginUi,
      Value<String?> loginCheckJs,
      Value<String?> coverDecodeJs,
      Value<String?> bookSourceComment,
      Value<String?> variableComment,
      Value<int> lastUpdateTime,
      Value<int> respondTime,
      Value<int> weight,
      Value<String?> exploreUrl,
      Value<String?> exploreScreen,
      Value<String?> ruleExplore,
      Value<String?> searchUrl,
      Value<String?> ruleSearch,
      Value<String?> ruleBookInfo,
      Value<String?> ruleToc,
      Value<String?> ruleContent,
      Value<String?> ruleReview,
      Value<String?> mainJs,
      Value<int> eventListener,
      Value<int> customButton,
      Value<int> rowid,
    });

class $$BookSourcesTableFilterComposer
    extends Composer<_$AppDatabase, $BookSourcesTable> {
  $$BookSourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get bookSourceUrl => $composableBuilder(
    column: $table.bookSourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookSourceName => $composableBuilder(
    column: $table.bookSourceName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookSourceGroup => $composableBuilder(
    column: $table.bookSourceGroup,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bookSourceType => $composableBuilder(
    column: $table.bookSourceType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookUrlPattern => $composableBuilder(
    column: $table.bookUrlPattern,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enabledExplore => $composableBuilder(
    column: $table.enabledExplore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUi => $composableBuilder(
    column: $table.loginUi,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverDecodeJs => $composableBuilder(
    column: $table.coverDecodeJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookSourceComment => $composableBuilder(
    column: $table.bookSourceComment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variableComment => $composableBuilder(
    column: $table.variableComment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get respondTime => $composableBuilder(
    column: $table.respondTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weight => $composableBuilder(
    column: $table.weight,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exploreUrl => $composableBuilder(
    column: $table.exploreUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exploreScreen => $composableBuilder(
    column: $table.exploreScreen,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleExplore => $composableBuilder(
    column: $table.ruleExplore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get searchUrl => $composableBuilder(
    column: $table.searchUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleSearch => $composableBuilder(
    column: $table.ruleSearch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleBookInfo => $composableBuilder(
    column: $table.ruleBookInfo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleToc => $composableBuilder(
    column: $table.ruleToc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleContent => $composableBuilder(
    column: $table.ruleContent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleReview => $composableBuilder(
    column: $table.ruleReview,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mainJs => $composableBuilder(
    column: $table.mainJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get eventListener => $composableBuilder(
    column: $table.eventListener,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get customButton => $composableBuilder(
    column: $table.customButton,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookSourcesTableOrderingComposer
    extends Composer<_$AppDatabase, $BookSourcesTable> {
  $$BookSourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get bookSourceUrl => $composableBuilder(
    column: $table.bookSourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookSourceName => $composableBuilder(
    column: $table.bookSourceName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookSourceGroup => $composableBuilder(
    column: $table.bookSourceGroup,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bookSourceType => $composableBuilder(
    column: $table.bookSourceType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookUrlPattern => $composableBuilder(
    column: $table.bookUrlPattern,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enabledExplore => $composableBuilder(
    column: $table.enabledExplore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUi => $composableBuilder(
    column: $table.loginUi,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverDecodeJs => $composableBuilder(
    column: $table.coverDecodeJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookSourceComment => $composableBuilder(
    column: $table.bookSourceComment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variableComment => $composableBuilder(
    column: $table.variableComment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get respondTime => $composableBuilder(
    column: $table.respondTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weight => $composableBuilder(
    column: $table.weight,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exploreUrl => $composableBuilder(
    column: $table.exploreUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exploreScreen => $composableBuilder(
    column: $table.exploreScreen,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleExplore => $composableBuilder(
    column: $table.ruleExplore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get searchUrl => $composableBuilder(
    column: $table.searchUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleSearch => $composableBuilder(
    column: $table.ruleSearch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleBookInfo => $composableBuilder(
    column: $table.ruleBookInfo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleToc => $composableBuilder(
    column: $table.ruleToc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleContent => $composableBuilder(
    column: $table.ruleContent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleReview => $composableBuilder(
    column: $table.ruleReview,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mainJs => $composableBuilder(
    column: $table.mainJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get eventListener => $composableBuilder(
    column: $table.eventListener,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customButton => $composableBuilder(
    column: $table.customButton,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookSourcesTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookSourcesTable> {
  $$BookSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get bookSourceUrl => $composableBuilder(
    column: $table.bookSourceUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookSourceName => $composableBuilder(
    column: $table.bookSourceName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookSourceGroup => $composableBuilder(
    column: $table.bookSourceGroup,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bookSourceType => $composableBuilder(
    column: $table.bookSourceType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookUrlPattern => $composableBuilder(
    column: $table.bookUrlPattern,
    builder: (column) => column,
  );

  GeneratedColumn<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => column,
  );

  GeneratedColumn<int> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get enabledExplore => $composableBuilder(
    column: $table.enabledExplore,
    builder: (column) => column,
  );

  GeneratedColumn<String> get jsLib =>
      $composableBuilder(column: $table.jsLib, builder: (column) => column);

  GeneratedColumn<int> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => column,
  );

  GeneratedColumn<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get header =>
      $composableBuilder(column: $table.header, builder: (column) => column);

  GeneratedColumn<String> get loginUrl =>
      $composableBuilder(column: $table.loginUrl, builder: (column) => column);

  GeneratedColumn<String> get loginUi =>
      $composableBuilder(column: $table.loginUi, builder: (column) => column);

  GeneratedColumn<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get coverDecodeJs => $composableBuilder(
    column: $table.coverDecodeJs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookSourceComment => $composableBuilder(
    column: $table.bookSourceComment,
    builder: (column) => column,
  );

  GeneratedColumn<String> get variableComment => $composableBuilder(
    column: $table.variableComment,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get respondTime => $composableBuilder(
    column: $table.respondTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get weight =>
      $composableBuilder(column: $table.weight, builder: (column) => column);

  GeneratedColumn<String> get exploreUrl => $composableBuilder(
    column: $table.exploreUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get exploreScreen => $composableBuilder(
    column: $table.exploreScreen,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleExplore => $composableBuilder(
    column: $table.ruleExplore,
    builder: (column) => column,
  );

  GeneratedColumn<String> get searchUrl =>
      $composableBuilder(column: $table.searchUrl, builder: (column) => column);

  GeneratedColumn<String> get ruleSearch => $composableBuilder(
    column: $table.ruleSearch,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleBookInfo => $composableBuilder(
    column: $table.ruleBookInfo,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleToc =>
      $composableBuilder(column: $table.ruleToc, builder: (column) => column);

  GeneratedColumn<String> get ruleContent => $composableBuilder(
    column: $table.ruleContent,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleReview => $composableBuilder(
    column: $table.ruleReview,
    builder: (column) => column,
  );

  GeneratedColumn<String> get mainJs =>
      $composableBuilder(column: $table.mainJs, builder: (column) => column);

  GeneratedColumn<int> get eventListener => $composableBuilder(
    column: $table.eventListener,
    builder: (column) => column,
  );

  GeneratedColumn<int> get customButton => $composableBuilder(
    column: $table.customButton,
    builder: (column) => column,
  );
}

class $$BookSourcesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookSourcesTable,
          BookSource,
          $$BookSourcesTableFilterComposer,
          $$BookSourcesTableOrderingComposer,
          $$BookSourcesTableAnnotationComposer,
          $$BookSourcesTableCreateCompanionBuilder,
          $$BookSourcesTableUpdateCompanionBuilder,
          (
            BookSource,
            BaseReferences<_$AppDatabase, $BookSourcesTable, BookSource>,
          ),
          BookSource,
          PrefetchHooks Function()
        > {
  $$BookSourcesTableTableManager(_$AppDatabase db, $BookSourcesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookSourcesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookSourcesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> bookSourceUrl = const Value.absent(),
                Value<String> bookSourceName = const Value.absent(),
                Value<String?> bookSourceGroup = const Value.absent(),
                Value<int> bookSourceType = const Value.absent(),
                Value<String?> bookUrlPattern = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<int> enabled = const Value.absent(),
                Value<int> enabledExplore = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<int?> enabledCookieJar = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> loginUi = const Value.absent(),
                Value<String?> loginCheckJs = const Value.absent(),
                Value<String?> coverDecodeJs = const Value.absent(),
                Value<String?> bookSourceComment = const Value.absent(),
                Value<String?> variableComment = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<int> respondTime = const Value.absent(),
                Value<int> weight = const Value.absent(),
                Value<String?> exploreUrl = const Value.absent(),
                Value<String?> exploreScreen = const Value.absent(),
                Value<String?> ruleExplore = const Value.absent(),
                Value<String?> searchUrl = const Value.absent(),
                Value<String?> ruleSearch = const Value.absent(),
                Value<String?> ruleBookInfo = const Value.absent(),
                Value<String?> ruleToc = const Value.absent(),
                Value<String?> ruleContent = const Value.absent(),
                Value<String?> ruleReview = const Value.absent(),
                Value<String?> mainJs = const Value.absent(),
                Value<int> eventListener = const Value.absent(),
                Value<int> customButton = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookSourcesCompanion(
                bookSourceUrl: bookSourceUrl,
                bookSourceName: bookSourceName,
                bookSourceGroup: bookSourceGroup,
                bookSourceType: bookSourceType,
                bookUrlPattern: bookUrlPattern,
                customOrder: customOrder,
                enabled: enabled,
                enabledExplore: enabledExplore,
                jsLib: jsLib,
                enabledCookieJar: enabledCookieJar,
                concurrentRate: concurrentRate,
                header: header,
                loginUrl: loginUrl,
                loginUi: loginUi,
                loginCheckJs: loginCheckJs,
                coverDecodeJs: coverDecodeJs,
                bookSourceComment: bookSourceComment,
                variableComment: variableComment,
                lastUpdateTime: lastUpdateTime,
                respondTime: respondTime,
                weight: weight,
                exploreUrl: exploreUrl,
                exploreScreen: exploreScreen,
                ruleExplore: ruleExplore,
                searchUrl: searchUrl,
                ruleSearch: ruleSearch,
                ruleBookInfo: ruleBookInfo,
                ruleToc: ruleToc,
                ruleContent: ruleContent,
                ruleReview: ruleReview,
                mainJs: mainJs,
                eventListener: eventListener,
                customButton: customButton,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bookSourceUrl,
                required String bookSourceName,
                Value<String?> bookSourceGroup = const Value.absent(),
                required int bookSourceType,
                Value<String?> bookUrlPattern = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<int> enabled = const Value.absent(),
                Value<int> enabledExplore = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<int?> enabledCookieJar = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> loginUi = const Value.absent(),
                Value<String?> loginCheckJs = const Value.absent(),
                Value<String?> coverDecodeJs = const Value.absent(),
                Value<String?> bookSourceComment = const Value.absent(),
                Value<String?> variableComment = const Value.absent(),
                required int lastUpdateTime,
                required int respondTime,
                required int weight,
                Value<String?> exploreUrl = const Value.absent(),
                Value<String?> exploreScreen = const Value.absent(),
                Value<String?> ruleExplore = const Value.absent(),
                Value<String?> searchUrl = const Value.absent(),
                Value<String?> ruleSearch = const Value.absent(),
                Value<String?> ruleBookInfo = const Value.absent(),
                Value<String?> ruleToc = const Value.absent(),
                Value<String?> ruleContent = const Value.absent(),
                Value<String?> ruleReview = const Value.absent(),
                Value<String?> mainJs = const Value.absent(),
                Value<int> eventListener = const Value.absent(),
                Value<int> customButton = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookSourcesCompanion.insert(
                bookSourceUrl: bookSourceUrl,
                bookSourceName: bookSourceName,
                bookSourceGroup: bookSourceGroup,
                bookSourceType: bookSourceType,
                bookUrlPattern: bookUrlPattern,
                customOrder: customOrder,
                enabled: enabled,
                enabledExplore: enabledExplore,
                jsLib: jsLib,
                enabledCookieJar: enabledCookieJar,
                concurrentRate: concurrentRate,
                header: header,
                loginUrl: loginUrl,
                loginUi: loginUi,
                loginCheckJs: loginCheckJs,
                coverDecodeJs: coverDecodeJs,
                bookSourceComment: bookSourceComment,
                variableComment: variableComment,
                lastUpdateTime: lastUpdateTime,
                respondTime: respondTime,
                weight: weight,
                exploreUrl: exploreUrl,
                exploreScreen: exploreScreen,
                ruleExplore: ruleExplore,
                searchUrl: searchUrl,
                ruleSearch: ruleSearch,
                ruleBookInfo: ruleBookInfo,
                ruleToc: ruleToc,
                ruleContent: ruleContent,
                ruleReview: ruleReview,
                mainJs: mainJs,
                eventListener: eventListener,
                customButton: customButton,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BookSourcesTable, BookSource>(table),
                  BaseReferences<_$AppDatabase, $BookSourcesTable, BookSource>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BookSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookSourcesTable,
      BookSource,
      $$BookSourcesTableFilterComposer,
      $$BookSourcesTableOrderingComposer,
      $$BookSourcesTableAnnotationComposer,
      $$BookSourcesTableCreateCompanionBuilder,
      $$BookSourcesTableUpdateCompanionBuilder,
      (
        BookSource,
        BaseReferences<_$AppDatabase, $BookSourcesTable, BookSource>,
      ),
      BookSource,
      PrefetchHooks Function()
    >;
typedef $$ChaptersTableCreateCompanionBuilder = ChaptersCompanion Function({
  required String url,
  required String title,
  required int isVolume,
  required String baseUrl,
  required String bookUrl,
  required int index,
  required int isVip,
  required int isPay,
  Value<String?> resourceUrl,
  Value<String?> tag,
  Value<String?> wordCount,
  Value<int?> start,
  Value<int?> end,
  Value<String?> startFragmentId,
  Value<String?> endFragmentId,
  Value<String?> variable,
  Value<String?> imgUrl,
  Value<int> rowid,
});
typedef $$ChaptersTableUpdateCompanionBuilder = ChaptersCompanion Function({
  Value<String> url,
  Value<String> title,
  Value<int> isVolume,
  Value<String> baseUrl,
  Value<String> bookUrl,
  Value<int> index,
  Value<int> isVip,
  Value<int> isPay,
  Value<String?> resourceUrl,
  Value<String?> tag,
  Value<String?> wordCount,
  Value<int?> start,
  Value<int?> end,
  Value<String?> startFragmentId,
  Value<String?> endFragmentId,
  Value<String?> variable,
  Value<String?> imgUrl,
  Value<int> rowid,
});

class $$ChaptersTableFilterComposer
    extends Composer<_$AppDatabase, $ChaptersTable> {
  $$ChaptersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isVolume => $composableBuilder(
    column: $table.isVolume,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get baseUrl => $composableBuilder(
    column: $table.baseUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get index => $composableBuilder(
    column: $table.index,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isVip => $composableBuilder(
    column: $table.isVip,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isPay => $composableBuilder(
    column: $table.isPay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resourceUrl => $composableBuilder(
    column: $table.resourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tag => $composableBuilder(
    column: $table.tag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get wordCount => $composableBuilder(
    column: $table.wordCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get start => $composableBuilder(
    column: $table.start,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get end => $composableBuilder(
    column: $table.end,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startFragmentId => $composableBuilder(
    column: $table.startFragmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endFragmentId => $composableBuilder(
    column: $table.endFragmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get imgUrl => $composableBuilder(
    column: $table.imgUrl,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ChaptersTableOrderingComposer
    extends Composer<_$AppDatabase, $ChaptersTable> {
  $$ChaptersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isVolume => $composableBuilder(
    column: $table.isVolume,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get baseUrl => $composableBuilder(
    column: $table.baseUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get index => $composableBuilder(
    column: $table.index,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isVip => $composableBuilder(
    column: $table.isVip,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isPay => $composableBuilder(
    column: $table.isPay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resourceUrl => $composableBuilder(
    column: $table.resourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tag => $composableBuilder(
    column: $table.tag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get wordCount => $composableBuilder(
    column: $table.wordCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get start => $composableBuilder(
    column: $table.start,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get end => $composableBuilder(
    column: $table.end,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startFragmentId => $composableBuilder(
    column: $table.startFragmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endFragmentId => $composableBuilder(
    column: $table.endFragmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get imgUrl => $composableBuilder(
    column: $table.imgUrl,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ChaptersTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChaptersTable> {
  $$ChaptersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get isVolume =>
      $composableBuilder(column: $table.isVolume, builder: (column) => column);

  GeneratedColumn<String> get baseUrl =>
      $composableBuilder(column: $table.baseUrl, builder: (column) => column);

  GeneratedColumn<String> get bookUrl =>
      $composableBuilder(column: $table.bookUrl, builder: (column) => column);

  GeneratedColumn<int> get index =>
      $composableBuilder(column: $table.index, builder: (column) => column);

  GeneratedColumn<int> get isVip =>
      $composableBuilder(column: $table.isVip, builder: (column) => column);

  GeneratedColumn<int> get isPay =>
      $composableBuilder(column: $table.isPay, builder: (column) => column);

  GeneratedColumn<String> get resourceUrl => $composableBuilder(
    column: $table.resourceUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tag =>
      $composableBuilder(column: $table.tag, builder: (column) => column);

  GeneratedColumn<String> get wordCount =>
      $composableBuilder(column: $table.wordCount, builder: (column) => column);

  GeneratedColumn<int> get start =>
      $composableBuilder(column: $table.start, builder: (column) => column);

  GeneratedColumn<int> get end =>
      $composableBuilder(column: $table.end, builder: (column) => column);

  GeneratedColumn<String> get startFragmentId => $composableBuilder(
    column: $table.startFragmentId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get endFragmentId => $composableBuilder(
    column: $table.endFragmentId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<String> get imgUrl =>
      $composableBuilder(column: $table.imgUrl, builder: (column) => column);
}

class $$ChaptersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChaptersTable,
          Chapter,
          $$ChaptersTableFilterComposer,
          $$ChaptersTableOrderingComposer,
          $$ChaptersTableAnnotationComposer,
          $$ChaptersTableCreateCompanionBuilder,
          $$ChaptersTableUpdateCompanionBuilder,
          (Chapter, BaseReferences<_$AppDatabase, $ChaptersTable, Chapter>),
          Chapter,
          PrefetchHooks Function()
        > {
  $$ChaptersTableTableManager(_$AppDatabase db, $ChaptersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChaptersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChaptersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChaptersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> url = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int> isVolume = const Value.absent(),
                Value<String> baseUrl = const Value.absent(),
                Value<String> bookUrl = const Value.absent(),
                Value<int> index = const Value.absent(),
                Value<int> isVip = const Value.absent(),
                Value<int> isPay = const Value.absent(),
                Value<String?> resourceUrl = const Value.absent(),
                Value<String?> tag = const Value.absent(),
                Value<String?> wordCount = const Value.absent(),
                Value<int?> start = const Value.absent(),
                Value<int?> end = const Value.absent(),
                Value<String?> startFragmentId = const Value.absent(),
                Value<String?> endFragmentId = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<String?> imgUrl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChaptersCompanion(
                url: url,
                title: title,
                isVolume: isVolume,
                baseUrl: baseUrl,
                bookUrl: bookUrl,
                index: index,
                isVip: isVip,
                isPay: isPay,
                resourceUrl: resourceUrl,
                tag: tag,
                wordCount: wordCount,
                start: start,
                end: end,
                startFragmentId: startFragmentId,
                endFragmentId: endFragmentId,
                variable: variable,
                imgUrl: imgUrl,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String url,
                required String title,
                required int isVolume,
                required String baseUrl,
                required String bookUrl,
                required int index,
                required int isVip,
                required int isPay,
                Value<String?> resourceUrl = const Value.absent(),
                Value<String?> tag = const Value.absent(),
                Value<String?> wordCount = const Value.absent(),
                Value<int?> start = const Value.absent(),
                Value<int?> end = const Value.absent(),
                Value<String?> startFragmentId = const Value.absent(),
                Value<String?> endFragmentId = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<String?> imgUrl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChaptersCompanion.insert(
                url: url,
                title: title,
                isVolume: isVolume,
                baseUrl: baseUrl,
                bookUrl: bookUrl,
                index: index,
                isVip: isVip,
                isPay: isPay,
                resourceUrl: resourceUrl,
                tag: tag,
                wordCount: wordCount,
                start: start,
                end: end,
                startFragmentId: startFragmentId,
                endFragmentId: endFragmentId,
                variable: variable,
                imgUrl: imgUrl,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChaptersTable, Chapter>(table),
                  BaseReferences<_$AppDatabase, $ChaptersTable, Chapter>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ChaptersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChaptersTable,
      Chapter,
      $$ChaptersTableFilterComposer,
      $$ChaptersTableOrderingComposer,
      $$ChaptersTableAnnotationComposer,
      $$ChaptersTableCreateCompanionBuilder,
      $$ChaptersTableUpdateCompanionBuilder,
      (Chapter, BaseReferences<_$AppDatabase, $ChaptersTable, Chapter>),
      Chapter,
      PrefetchHooks Function()
    >;
typedef $$ReplaceRulesTableCreateCompanionBuilder =
    ReplaceRulesCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<String?> group,
      Value<String> pattern,
      Value<String> replacement,
      Value<String?> scope,
      Value<int> scopeTitle,
      Value<int> scopeContent,
      Value<int> scopeSource,
      Value<String?> excludeScope,
      Value<int> isEnabled,
      Value<int> isRegex,
      Value<int> timeoutMillisecond,
      Value<int> sortOrder,
    });
typedef $$ReplaceRulesTableUpdateCompanionBuilder =
    ReplaceRulesCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<String?> group,
      Value<String> pattern,
      Value<String> replacement,
      Value<String?> scope,
      Value<int> scopeTitle,
      Value<int> scopeContent,
      Value<int> scopeSource,
      Value<String?> excludeScope,
      Value<int> isEnabled,
      Value<int> isRegex,
      Value<int> timeoutMillisecond,
      Value<int> sortOrder,
    });

class $$ReplaceRulesTableFilterComposer
    extends Composer<_$AppDatabase, $ReplaceRulesTable> {
  $$ReplaceRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replacement => $composableBuilder(
    column: $table.replacement,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scopeTitle => $composableBuilder(
    column: $table.scopeTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scopeContent => $composableBuilder(
    column: $table.scopeContent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scopeSource => $composableBuilder(
    column: $table.scopeSource,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get excludeScope => $composableBuilder(
    column: $table.excludeScope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isRegex => $composableBuilder(
    column: $table.isRegex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timeoutMillisecond => $composableBuilder(
    column: $table.timeoutMillisecond,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReplaceRulesTableOrderingComposer
    extends Composer<_$AppDatabase, $ReplaceRulesTable> {
  $$ReplaceRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replacement => $composableBuilder(
    column: $table.replacement,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scopeTitle => $composableBuilder(
    column: $table.scopeTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scopeContent => $composableBuilder(
    column: $table.scopeContent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scopeSource => $composableBuilder(
    column: $table.scopeSource,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get excludeScope => $composableBuilder(
    column: $table.excludeScope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isRegex => $composableBuilder(
    column: $table.isRegex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timeoutMillisecond => $composableBuilder(
    column: $table.timeoutMillisecond,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReplaceRulesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReplaceRulesTable> {
  $$ReplaceRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get group =>
      $composableBuilder(column: $table.group, builder: (column) => column);

  GeneratedColumn<String> get pattern =>
      $composableBuilder(column: $table.pattern, builder: (column) => column);

  GeneratedColumn<String> get replacement => $composableBuilder(
    column: $table.replacement,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<int> get scopeTitle => $composableBuilder(
    column: $table.scopeTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get scopeContent => $composableBuilder(
    column: $table.scopeContent,
    builder: (column) => column,
  );

  GeneratedColumn<int> get scopeSource => $composableBuilder(
    column: $table.scopeSource,
    builder: (column) => column,
  );

  GeneratedColumn<String> get excludeScope => $composableBuilder(
    column: $table.excludeScope,
    builder: (column) => column,
  );

  GeneratedColumn<int> get isEnabled =>
      $composableBuilder(column: $table.isEnabled, builder: (column) => column);

  GeneratedColumn<int> get isRegex =>
      $composableBuilder(column: $table.isRegex, builder: (column) => column);

  GeneratedColumn<int> get timeoutMillisecond => $composableBuilder(
    column: $table.timeoutMillisecond,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$ReplaceRulesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReplaceRulesTable,
          ReplaceRule,
          $$ReplaceRulesTableFilterComposer,
          $$ReplaceRulesTableOrderingComposer,
          $$ReplaceRulesTableAnnotationComposer,
          $$ReplaceRulesTableCreateCompanionBuilder,
          $$ReplaceRulesTableUpdateCompanionBuilder,
          (
            ReplaceRule,
            BaseReferences<_$AppDatabase, $ReplaceRulesTable, ReplaceRule>,
          ),
          ReplaceRule,
          PrefetchHooks Function()
        > {
  $$ReplaceRulesTableTableManager(_$AppDatabase db, $ReplaceRulesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReplaceRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReplaceRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReplaceRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> group = const Value.absent(),
                Value<String> pattern = const Value.absent(),
                Value<String> replacement = const Value.absent(),
                Value<String?> scope = const Value.absent(),
                Value<int> scopeTitle = const Value.absent(),
                Value<int> scopeContent = const Value.absent(),
                Value<int> scopeSource = const Value.absent(),
                Value<String?> excludeScope = const Value.absent(),
                Value<int> isEnabled = const Value.absent(),
                Value<int> isRegex = const Value.absent(),
                Value<int> timeoutMillisecond = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => ReplaceRulesCompanion(
                id: id,
                name: name,
                group: group,
                pattern: pattern,
                replacement: replacement,
                scope: scope,
                scopeTitle: scopeTitle,
                scopeContent: scopeContent,
                scopeSource: scopeSource,
                excludeScope: excludeScope,
                isEnabled: isEnabled,
                isRegex: isRegex,
                timeoutMillisecond: timeoutMillisecond,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> group = const Value.absent(),
                Value<String> pattern = const Value.absent(),
                Value<String> replacement = const Value.absent(),
                Value<String?> scope = const Value.absent(),
                Value<int> scopeTitle = const Value.absent(),
                Value<int> scopeContent = const Value.absent(),
                Value<int> scopeSource = const Value.absent(),
                Value<String?> excludeScope = const Value.absent(),
                Value<int> isEnabled = const Value.absent(),
                Value<int> isRegex = const Value.absent(),
                Value<int> timeoutMillisecond = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => ReplaceRulesCompanion.insert(
                id: id,
                name: name,
                group: group,
                pattern: pattern,
                replacement: replacement,
                scope: scope,
                scopeTitle: scopeTitle,
                scopeContent: scopeContent,
                scopeSource: scopeSource,
                excludeScope: excludeScope,
                isEnabled: isEnabled,
                isRegex: isRegex,
                timeoutMillisecond: timeoutMillisecond,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReplaceRulesTable, ReplaceRule>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ReplaceRulesTable,
                    ReplaceRule
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReplaceRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReplaceRulesTable,
      ReplaceRule,
      $$ReplaceRulesTableFilterComposer,
      $$ReplaceRulesTableOrderingComposer,
      $$ReplaceRulesTableAnnotationComposer,
      $$ReplaceRulesTableCreateCompanionBuilder,
      $$ReplaceRulesTableUpdateCompanionBuilder,
      (
        ReplaceRule,
        BaseReferences<_$AppDatabase, $ReplaceRulesTable, ReplaceRule>,
      ),
      ReplaceRule,
      PrefetchHooks Function()
    >;
typedef $$SearchBooksTableCreateCompanionBuilder =
    SearchBooksCompanion Function({
      required String bookUrl,
      required String origin,
      required String originName,
      required int type,
      required String name,
      required String author,
      Value<String?> kind,
      Value<String?> coverUrl,
      Value<String?> intro,
      Value<String?> wordCount,
      Value<String?> latestChapterTitle,
      required String tocUrl,
      required int time,
      Value<String?> variable,
      required int originOrder,
      Value<String?> chapterWordCountText,
      Value<int> chapterWordCount,
      Value<int> respondTime,
      Value<int> rowid,
    });
typedef $$SearchBooksTableUpdateCompanionBuilder =
    SearchBooksCompanion Function({
      Value<String> bookUrl,
      Value<String> origin,
      Value<String> originName,
      Value<int> type,
      Value<String> name,
      Value<String> author,
      Value<String?> kind,
      Value<String?> coverUrl,
      Value<String?> intro,
      Value<String?> wordCount,
      Value<String?> latestChapterTitle,
      Value<String> tocUrl,
      Value<int> time,
      Value<String?> variable,
      Value<int> originOrder,
      Value<String?> chapterWordCountText,
      Value<int> chapterWordCount,
      Value<int> respondTime,
      Value<int> rowid,
    });

class $$SearchBooksTableFilterComposer
    extends Composer<_$AppDatabase, $SearchBooksTable> {
  $$SearchBooksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originName => $composableBuilder(
    column: $table.originName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get intro => $composableBuilder(
    column: $table.intro,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get wordCount => $composableBuilder(
    column: $table.wordCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get latestChapterTitle => $composableBuilder(
    column: $table.latestChapterTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tocUrl => $composableBuilder(
    column: $table.tocUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get originOrder => $composableBuilder(
    column: $table.originOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterWordCountText => $composableBuilder(
    column: $table.chapterWordCountText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chapterWordCount => $composableBuilder(
    column: $table.chapterWordCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get respondTime => $composableBuilder(
    column: $table.respondTime,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SearchBooksTableOrderingComposer
    extends Composer<_$AppDatabase, $SearchBooksTable> {
  $$SearchBooksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originName => $composableBuilder(
    column: $table.originName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get intro => $composableBuilder(
    column: $table.intro,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get wordCount => $composableBuilder(
    column: $table.wordCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get latestChapterTitle => $composableBuilder(
    column: $table.latestChapterTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tocUrl => $composableBuilder(
    column: $table.tocUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get originOrder => $composableBuilder(
    column: $table.originOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterWordCountText => $composableBuilder(
    column: $table.chapterWordCountText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chapterWordCount => $composableBuilder(
    column: $table.chapterWordCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get respondTime => $composableBuilder(
    column: $table.respondTime,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SearchBooksTableAnnotationComposer
    extends Composer<_$AppDatabase, $SearchBooksTable> {
  $$SearchBooksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get bookUrl =>
      $composableBuilder(column: $table.bookUrl, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<String> get originName => $composableBuilder(
    column: $table.originName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get intro =>
      $composableBuilder(column: $table.intro, builder: (column) => column);

  GeneratedColumn<String> get wordCount =>
      $composableBuilder(column: $table.wordCount, builder: (column) => column);

  GeneratedColumn<String> get latestChapterTitle => $composableBuilder(
    column: $table.latestChapterTitle,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tocUrl =>
      $composableBuilder(column: $table.tocUrl, builder: (column) => column);

  GeneratedColumn<int> get time =>
      $composableBuilder(column: $table.time, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<int> get originOrder => $composableBuilder(
    column: $table.originOrder,
    builder: (column) => column,
  );

  GeneratedColumn<String> get chapterWordCountText => $composableBuilder(
    column: $table.chapterWordCountText,
    builder: (column) => column,
  );

  GeneratedColumn<int> get chapterWordCount => $composableBuilder(
    column: $table.chapterWordCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get respondTime => $composableBuilder(
    column: $table.respondTime,
    builder: (column) => column,
  );
}

class $$SearchBooksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SearchBooksTable,
          SearchBook,
          $$SearchBooksTableFilterComposer,
          $$SearchBooksTableOrderingComposer,
          $$SearchBooksTableAnnotationComposer,
          $$SearchBooksTableCreateCompanionBuilder,
          $$SearchBooksTableUpdateCompanionBuilder,
          (
            SearchBook,
            BaseReferences<_$AppDatabase, $SearchBooksTable, SearchBook>,
          ),
          SearchBook,
          PrefetchHooks Function()
        > {
  $$SearchBooksTableTableManager(_$AppDatabase db, $SearchBooksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SearchBooksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SearchBooksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SearchBooksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> bookUrl = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<String> originName = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> author = const Value.absent(),
                Value<String?> kind = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> intro = const Value.absent(),
                Value<String?> wordCount = const Value.absent(),
                Value<String?> latestChapterTitle = const Value.absent(),
                Value<String> tocUrl = const Value.absent(),
                Value<int> time = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> originOrder = const Value.absent(),
                Value<String?> chapterWordCountText = const Value.absent(),
                Value<int> chapterWordCount = const Value.absent(),
                Value<int> respondTime = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SearchBooksCompanion(
                bookUrl: bookUrl,
                origin: origin,
                originName: originName,
                type: type,
                name: name,
                author: author,
                kind: kind,
                coverUrl: coverUrl,
                intro: intro,
                wordCount: wordCount,
                latestChapterTitle: latestChapterTitle,
                tocUrl: tocUrl,
                time: time,
                variable: variable,
                originOrder: originOrder,
                chapterWordCountText: chapterWordCountText,
                chapterWordCount: chapterWordCount,
                respondTime: respondTime,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bookUrl,
                required String origin,
                required String originName,
                required int type,
                required String name,
                required String author,
                Value<String?> kind = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> intro = const Value.absent(),
                Value<String?> wordCount = const Value.absent(),
                Value<String?> latestChapterTitle = const Value.absent(),
                required String tocUrl,
                required int time,
                Value<String?> variable = const Value.absent(),
                required int originOrder,
                Value<String?> chapterWordCountText = const Value.absent(),
                Value<int> chapterWordCount = const Value.absent(),
                Value<int> respondTime = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SearchBooksCompanion.insert(
                bookUrl: bookUrl,
                origin: origin,
                originName: originName,
                type: type,
                name: name,
                author: author,
                kind: kind,
                coverUrl: coverUrl,
                intro: intro,
                wordCount: wordCount,
                latestChapterTitle: latestChapterTitle,
                tocUrl: tocUrl,
                time: time,
                variable: variable,
                originOrder: originOrder,
                chapterWordCountText: chapterWordCountText,
                chapterWordCount: chapterWordCount,
                respondTime: respondTime,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SearchBooksTable, SearchBook>(table),
                  BaseReferences<_$AppDatabase, $SearchBooksTable, SearchBook>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SearchBooksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SearchBooksTable,
      SearchBook,
      $$SearchBooksTableFilterComposer,
      $$SearchBooksTableOrderingComposer,
      $$SearchBooksTableAnnotationComposer,
      $$SearchBooksTableCreateCompanionBuilder,
      $$SearchBooksTableUpdateCompanionBuilder,
      (
        SearchBook,
        BaseReferences<_$AppDatabase, $SearchBooksTable, SearchBook>,
      ),
      SearchBook,
      PrefetchHooks Function()
    >;
typedef $$SearchKeywordsTableCreateCompanionBuilder =
    SearchKeywordsCompanion Function({
      required String word,
      required int usage,
      required int lastUseTime,
      Value<int> rowid,
    });
typedef $$SearchKeywordsTableUpdateCompanionBuilder =
    SearchKeywordsCompanion Function({
      Value<String> word,
      Value<int> usage,
      Value<int> lastUseTime,
      Value<int> rowid,
    });

class $$SearchKeywordsTableFilterComposer
    extends Composer<_$AppDatabase, $SearchKeywordsTable> {
  $$SearchKeywordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get word => $composableBuilder(
    column: $table.word,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get usage => $composableBuilder(
    column: $table.usage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastUseTime => $composableBuilder(
    column: $table.lastUseTime,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SearchKeywordsTableOrderingComposer
    extends Composer<_$AppDatabase, $SearchKeywordsTable> {
  $$SearchKeywordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get word => $composableBuilder(
    column: $table.word,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get usage => $composableBuilder(
    column: $table.usage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastUseTime => $composableBuilder(
    column: $table.lastUseTime,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SearchKeywordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SearchKeywordsTable> {
  $$SearchKeywordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get word =>
      $composableBuilder(column: $table.word, builder: (column) => column);

  GeneratedColumn<int> get usage =>
      $composableBuilder(column: $table.usage, builder: (column) => column);

  GeneratedColumn<int> get lastUseTime => $composableBuilder(
    column: $table.lastUseTime,
    builder: (column) => column,
  );
}

class $$SearchKeywordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SearchKeywordsTable,
          SearchKeyword,
          $$SearchKeywordsTableFilterComposer,
          $$SearchKeywordsTableOrderingComposer,
          $$SearchKeywordsTableAnnotationComposer,
          $$SearchKeywordsTableCreateCompanionBuilder,
          $$SearchKeywordsTableUpdateCompanionBuilder,
          (
            SearchKeyword,
            BaseReferences<_$AppDatabase, $SearchKeywordsTable, SearchKeyword>,
          ),
          SearchKeyword,
          PrefetchHooks Function()
        > {
  $$SearchKeywordsTableTableManager(
    _$AppDatabase db,
    $SearchKeywordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SearchKeywordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SearchKeywordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SearchKeywordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> word = const Value.absent(),
                Value<int> usage = const Value.absent(),
                Value<int> lastUseTime = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SearchKeywordsCompanion(
                word: word,
                usage: usage,
                lastUseTime: lastUseTime,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String word,
                required int usage,
                required int lastUseTime,
                Value<int> rowid = const Value.absent(),
              }) => SearchKeywordsCompanion.insert(
                word: word,
                usage: usage,
                lastUseTime: lastUseTime,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SearchKeywordsTable, SearchKeyword>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SearchKeywordsTable,
                    SearchKeyword
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SearchKeywordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SearchKeywordsTable,
      SearchKeyword,
      $$SearchKeywordsTableFilterComposer,
      $$SearchKeywordsTableOrderingComposer,
      $$SearchKeywordsTableAnnotationComposer,
      $$SearchKeywordsTableCreateCompanionBuilder,
      $$SearchKeywordsTableUpdateCompanionBuilder,
      (
        SearchKeyword,
        BaseReferences<_$AppDatabase, $SearchKeywordsTable, SearchKeyword>,
      ),
      SearchKeyword,
      PrefetchHooks Function()
    >;
typedef $$CookiesTableCreateCompanionBuilder = CookiesCompanion Function({
  required String url,
  required String cookie,
  Value<int> rowid,
});
typedef $$CookiesTableUpdateCompanionBuilder = CookiesCompanion Function({
  Value<String> url,
  Value<String> cookie,
  Value<int> rowid,
});

class $$CookiesTableFilterComposer
    extends Composer<_$AppDatabase, $CookiesTable> {
  $$CookiesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cookie => $composableBuilder(
    column: $table.cookie,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CookiesTableOrderingComposer
    extends Composer<_$AppDatabase, $CookiesTable> {
  $$CookiesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cookie => $composableBuilder(
    column: $table.cookie,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CookiesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CookiesTable> {
  $$CookiesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get cookie =>
      $composableBuilder(column: $table.cookie, builder: (column) => column);
}

class $$CookiesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CookiesTable,
          Cooky,
          $$CookiesTableFilterComposer,
          $$CookiesTableOrderingComposer,
          $$CookiesTableAnnotationComposer,
          $$CookiesTableCreateCompanionBuilder,
          $$CookiesTableUpdateCompanionBuilder,
          (Cooky, BaseReferences<_$AppDatabase, $CookiesTable, Cooky>),
          Cooky,
          PrefetchHooks Function()
        > {
  $$CookiesTableTableManager(_$AppDatabase db, $CookiesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CookiesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CookiesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CookiesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> url = const Value.absent(),
            Value<String> cookie = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => CookiesCompanion(url: url, cookie: cookie, rowid: rowid),
          createCompanionCallback: ({
            required String url,
            required String cookie,
            Value<int> rowid = const Value.absent(),
          }) => CookiesCompanion.insert(url: url, cookie: cookie, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CookiesTable, Cooky>(table),
                  BaseReferences<_$AppDatabase, $CookiesTable, Cooky>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CookiesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CookiesTable,
      Cooky,
      $$CookiesTableFilterComposer,
      $$CookiesTableOrderingComposer,
      $$CookiesTableAnnotationComposer,
      $$CookiesTableCreateCompanionBuilder,
      $$CookiesTableUpdateCompanionBuilder,
      (Cooky, BaseReferences<_$AppDatabase, $CookiesTable, Cooky>),
      Cooky,
      PrefetchHooks Function()
    >;
typedef $$RssSourcesTableCreateCompanionBuilder = RssSourcesCompanion Function({
  required String sourceUrl,
  required String sourceName,
  required String sourceIcon,
  Value<String?> sourceGroup,
  Value<String?> sourceComment,
  required int enabled,
  Value<String?> variableComment,
  Value<String?> jsLib,
  Value<int?> enabledCookieJar,
  Value<String?> concurrentRate,
  Value<String?> header,
  Value<String?> loginUrl,
  Value<String?> loginUi,
  Value<String?> loginCheckJs,
  Value<String?> coverDecodeJs,
  Value<String?> sortUrl,
  required int singleUrl,
  Value<int> articleStyle,
  Value<String?> ruleArticles,
  Value<String?> ruleNextPage,
  Value<String?> ruleTitle,
  Value<String?> rulePubDate,
  Value<String?> ruleDescription,
  Value<String?> ruleImage,
  Value<String?> ruleLink,
  Value<String?> ruleContent,
  Value<String?> contentWhitelist,
  Value<String?> contentBlacklist,
  Value<String?> shouldOverrideUrlLoading,
  Value<String?> style,
  Value<String?> startStyle,
  Value<String?> startHtml,
  Value<String?> startJs,
  Value<String?> preloadJs,
  Value<String?> searchUrl,
  Value<String?> nextContentUrl,
  Value<int> type,
  Value<int> cacheFirst,
  Value<int> enableJs,
  Value<int> loadWithBaseUrl,
  Value<String?> injectJs,
  Value<int> lastUpdateTime,
  Value<int> customOrder,
  Value<int> preload,
  Value<int> enableReadRecord,
  Value<int> showWebLog,
  Value<int> rowid,
});
typedef $$RssSourcesTableUpdateCompanionBuilder = RssSourcesCompanion Function({
  Value<String> sourceUrl,
  Value<String> sourceName,
  Value<String> sourceIcon,
  Value<String?> sourceGroup,
  Value<String?> sourceComment,
  Value<int> enabled,
  Value<String?> variableComment,
  Value<String?> jsLib,
  Value<int?> enabledCookieJar,
  Value<String?> concurrentRate,
  Value<String?> header,
  Value<String?> loginUrl,
  Value<String?> loginUi,
  Value<String?> loginCheckJs,
  Value<String?> coverDecodeJs,
  Value<String?> sortUrl,
  Value<int> singleUrl,
  Value<int> articleStyle,
  Value<String?> ruleArticles,
  Value<String?> ruleNextPage,
  Value<String?> ruleTitle,
  Value<String?> rulePubDate,
  Value<String?> ruleDescription,
  Value<String?> ruleImage,
  Value<String?> ruleLink,
  Value<String?> ruleContent,
  Value<String?> contentWhitelist,
  Value<String?> contentBlacklist,
  Value<String?> shouldOverrideUrlLoading,
  Value<String?> style,
  Value<String?> startStyle,
  Value<String?> startHtml,
  Value<String?> startJs,
  Value<String?> preloadJs,
  Value<String?> searchUrl,
  Value<String?> nextContentUrl,
  Value<int> type,
  Value<int> cacheFirst,
  Value<int> enableJs,
  Value<int> loadWithBaseUrl,
  Value<String?> injectJs,
  Value<int> lastUpdateTime,
  Value<int> customOrder,
  Value<int> preload,
  Value<int> enableReadRecord,
  Value<int> showWebLog,
  Value<int> rowid,
});

class $$RssSourcesTableFilterComposer
    extends Composer<_$AppDatabase, $RssSourcesTable> {
  $$RssSourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceIcon => $composableBuilder(
    column: $table.sourceIcon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceGroup => $composableBuilder(
    column: $table.sourceGroup,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceComment => $composableBuilder(
    column: $table.sourceComment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variableComment => $composableBuilder(
    column: $table.variableComment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUi => $composableBuilder(
    column: $table.loginUi,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverDecodeJs => $composableBuilder(
    column: $table.coverDecodeJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortUrl => $composableBuilder(
    column: $table.sortUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get singleUrl => $composableBuilder(
    column: $table.singleUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get articleStyle => $composableBuilder(
    column: $table.articleStyle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleArticles => $composableBuilder(
    column: $table.ruleArticles,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleNextPage => $composableBuilder(
    column: $table.ruleNextPage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleTitle => $composableBuilder(
    column: $table.ruleTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rulePubDate => $composableBuilder(
    column: $table.rulePubDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleDescription => $composableBuilder(
    column: $table.ruleDescription,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleImage => $composableBuilder(
    column: $table.ruleImage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleLink => $composableBuilder(
    column: $table.ruleLink,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleContent => $composableBuilder(
    column: $table.ruleContent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentWhitelist => $composableBuilder(
    column: $table.contentWhitelist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentBlacklist => $composableBuilder(
    column: $table.contentBlacklist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get shouldOverrideUrlLoading => $composableBuilder(
    column: $table.shouldOverrideUrlLoading,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get style => $composableBuilder(
    column: $table.style,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startStyle => $composableBuilder(
    column: $table.startStyle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startHtml => $composableBuilder(
    column: $table.startHtml,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startJs => $composableBuilder(
    column: $table.startJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get preloadJs => $composableBuilder(
    column: $table.preloadJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get searchUrl => $composableBuilder(
    column: $table.searchUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nextContentUrl => $composableBuilder(
    column: $table.nextContentUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cacheFirst => $composableBuilder(
    column: $table.cacheFirst,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enableJs => $composableBuilder(
    column: $table.enableJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get loadWithBaseUrl => $composableBuilder(
    column: $table.loadWithBaseUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get injectJs => $composableBuilder(
    column: $table.injectJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get preload => $composableBuilder(
    column: $table.preload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enableReadRecord => $composableBuilder(
    column: $table.enableReadRecord,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get showWebLog => $composableBuilder(
    column: $table.showWebLog,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RssSourcesTableOrderingComposer
    extends Composer<_$AppDatabase, $RssSourcesTable> {
  $$RssSourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceIcon => $composableBuilder(
    column: $table.sourceIcon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceGroup => $composableBuilder(
    column: $table.sourceGroup,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceComment => $composableBuilder(
    column: $table.sourceComment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variableComment => $composableBuilder(
    column: $table.variableComment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUi => $composableBuilder(
    column: $table.loginUi,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverDecodeJs => $composableBuilder(
    column: $table.coverDecodeJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortUrl => $composableBuilder(
    column: $table.sortUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get singleUrl => $composableBuilder(
    column: $table.singleUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get articleStyle => $composableBuilder(
    column: $table.articleStyle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleArticles => $composableBuilder(
    column: $table.ruleArticles,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleNextPage => $composableBuilder(
    column: $table.ruleNextPage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleTitle => $composableBuilder(
    column: $table.ruleTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rulePubDate => $composableBuilder(
    column: $table.rulePubDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleDescription => $composableBuilder(
    column: $table.ruleDescription,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleImage => $composableBuilder(
    column: $table.ruleImage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleLink => $composableBuilder(
    column: $table.ruleLink,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleContent => $composableBuilder(
    column: $table.ruleContent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentWhitelist => $composableBuilder(
    column: $table.contentWhitelist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentBlacklist => $composableBuilder(
    column: $table.contentBlacklist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get shouldOverrideUrlLoading => $composableBuilder(
    column: $table.shouldOverrideUrlLoading,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get style => $composableBuilder(
    column: $table.style,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startStyle => $composableBuilder(
    column: $table.startStyle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startHtml => $composableBuilder(
    column: $table.startHtml,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startJs => $composableBuilder(
    column: $table.startJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get preloadJs => $composableBuilder(
    column: $table.preloadJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get searchUrl => $composableBuilder(
    column: $table.searchUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nextContentUrl => $composableBuilder(
    column: $table.nextContentUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cacheFirst => $composableBuilder(
    column: $table.cacheFirst,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enableJs => $composableBuilder(
    column: $table.enableJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get loadWithBaseUrl => $composableBuilder(
    column: $table.loadWithBaseUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get injectJs => $composableBuilder(
    column: $table.injectJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get preload => $composableBuilder(
    column: $table.preload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enableReadRecord => $composableBuilder(
    column: $table.enableReadRecord,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get showWebLog => $composableBuilder(
    column: $table.showWebLog,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RssSourcesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RssSourcesTable> {
  $$RssSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);

  GeneratedColumn<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceIcon => $composableBuilder(
    column: $table.sourceIcon,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceGroup => $composableBuilder(
    column: $table.sourceGroup,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceComment => $composableBuilder(
    column: $table.sourceComment,
    builder: (column) => column,
  );

  GeneratedColumn<int> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<String> get variableComment => $composableBuilder(
    column: $table.variableComment,
    builder: (column) => column,
  );

  GeneratedColumn<String> get jsLib =>
      $composableBuilder(column: $table.jsLib, builder: (column) => column);

  GeneratedColumn<int> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => column,
  );

  GeneratedColumn<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get header =>
      $composableBuilder(column: $table.header, builder: (column) => column);

  GeneratedColumn<String> get loginUrl =>
      $composableBuilder(column: $table.loginUrl, builder: (column) => column);

  GeneratedColumn<String> get loginUi =>
      $composableBuilder(column: $table.loginUi, builder: (column) => column);

  GeneratedColumn<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get coverDecodeJs => $composableBuilder(
    column: $table.coverDecodeJs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sortUrl =>
      $composableBuilder(column: $table.sortUrl, builder: (column) => column);

  GeneratedColumn<int> get singleUrl =>
      $composableBuilder(column: $table.singleUrl, builder: (column) => column);

  GeneratedColumn<int> get articleStyle => $composableBuilder(
    column: $table.articleStyle,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleArticles => $composableBuilder(
    column: $table.ruleArticles,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleNextPage => $composableBuilder(
    column: $table.ruleNextPage,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleTitle =>
      $composableBuilder(column: $table.ruleTitle, builder: (column) => column);

  GeneratedColumn<String> get rulePubDate => $composableBuilder(
    column: $table.rulePubDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleDescription => $composableBuilder(
    column: $table.ruleDescription,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleImage =>
      $composableBuilder(column: $table.ruleImage, builder: (column) => column);

  GeneratedColumn<String> get ruleLink =>
      $composableBuilder(column: $table.ruleLink, builder: (column) => column);

  GeneratedColumn<String> get ruleContent => $composableBuilder(
    column: $table.ruleContent,
    builder: (column) => column,
  );

  GeneratedColumn<String> get contentWhitelist => $composableBuilder(
    column: $table.contentWhitelist,
    builder: (column) => column,
  );

  GeneratedColumn<String> get contentBlacklist => $composableBuilder(
    column: $table.contentBlacklist,
    builder: (column) => column,
  );

  GeneratedColumn<String> get shouldOverrideUrlLoading => $composableBuilder(
    column: $table.shouldOverrideUrlLoading,
    builder: (column) => column,
  );

  GeneratedColumn<String> get style =>
      $composableBuilder(column: $table.style, builder: (column) => column);

  GeneratedColumn<String> get startStyle => $composableBuilder(
    column: $table.startStyle,
    builder: (column) => column,
  );

  GeneratedColumn<String> get startHtml =>
      $composableBuilder(column: $table.startHtml, builder: (column) => column);

  GeneratedColumn<String> get startJs =>
      $composableBuilder(column: $table.startJs, builder: (column) => column);

  GeneratedColumn<String> get preloadJs =>
      $composableBuilder(column: $table.preloadJs, builder: (column) => column);

  GeneratedColumn<String> get searchUrl =>
      $composableBuilder(column: $table.searchUrl, builder: (column) => column);

  GeneratedColumn<String> get nextContentUrl => $composableBuilder(
    column: $table.nextContentUrl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get cacheFirst => $composableBuilder(
    column: $table.cacheFirst,
    builder: (column) => column,
  );

  GeneratedColumn<int> get enableJs =>
      $composableBuilder(column: $table.enableJs, builder: (column) => column);

  GeneratedColumn<int> get loadWithBaseUrl => $composableBuilder(
    column: $table.loadWithBaseUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get injectJs =>
      $composableBuilder(column: $table.injectJs, builder: (column) => column);

  GeneratedColumn<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => column,
  );

  GeneratedColumn<int> get preload =>
      $composableBuilder(column: $table.preload, builder: (column) => column);

  GeneratedColumn<int> get enableReadRecord => $composableBuilder(
    column: $table.enableReadRecord,
    builder: (column) => column,
  );

  GeneratedColumn<int> get showWebLog => $composableBuilder(
    column: $table.showWebLog,
    builder: (column) => column,
  );
}

class $$RssSourcesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RssSourcesTable,
          RssSource,
          $$RssSourcesTableFilterComposer,
          $$RssSourcesTableOrderingComposer,
          $$RssSourcesTableAnnotationComposer,
          $$RssSourcesTableCreateCompanionBuilder,
          $$RssSourcesTableUpdateCompanionBuilder,
          (
            RssSource,
            BaseReferences<_$AppDatabase, $RssSourcesTable, RssSource>,
          ),
          RssSource,
          PrefetchHooks Function()
        > {
  $$RssSourcesTableTableManager(_$AppDatabase db, $RssSourcesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RssSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RssSourcesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RssSourcesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceUrl = const Value.absent(),
                Value<String> sourceName = const Value.absent(),
                Value<String> sourceIcon = const Value.absent(),
                Value<String?> sourceGroup = const Value.absent(),
                Value<String?> sourceComment = const Value.absent(),
                Value<int> enabled = const Value.absent(),
                Value<String?> variableComment = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<int?> enabledCookieJar = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> loginUi = const Value.absent(),
                Value<String?> loginCheckJs = const Value.absent(),
                Value<String?> coverDecodeJs = const Value.absent(),
                Value<String?> sortUrl = const Value.absent(),
                Value<int> singleUrl = const Value.absent(),
                Value<int> articleStyle = const Value.absent(),
                Value<String?> ruleArticles = const Value.absent(),
                Value<String?> ruleNextPage = const Value.absent(),
                Value<String?> ruleTitle = const Value.absent(),
                Value<String?> rulePubDate = const Value.absent(),
                Value<String?> ruleDescription = const Value.absent(),
                Value<String?> ruleImage = const Value.absent(),
                Value<String?> ruleLink = const Value.absent(),
                Value<String?> ruleContent = const Value.absent(),
                Value<String?> contentWhitelist = const Value.absent(),
                Value<String?> contentBlacklist = const Value.absent(),
                Value<String?> shouldOverrideUrlLoading = const Value.absent(),
                Value<String?> style = const Value.absent(),
                Value<String?> startStyle = const Value.absent(),
                Value<String?> startHtml = const Value.absent(),
                Value<String?> startJs = const Value.absent(),
                Value<String?> preloadJs = const Value.absent(),
                Value<String?> searchUrl = const Value.absent(),
                Value<String?> nextContentUrl = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<int> cacheFirst = const Value.absent(),
                Value<int> enableJs = const Value.absent(),
                Value<int> loadWithBaseUrl = const Value.absent(),
                Value<String?> injectJs = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<int> preload = const Value.absent(),
                Value<int> enableReadRecord = const Value.absent(),
                Value<int> showWebLog = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssSourcesCompanion(
                sourceUrl: sourceUrl,
                sourceName: sourceName,
                sourceIcon: sourceIcon,
                sourceGroup: sourceGroup,
                sourceComment: sourceComment,
                enabled: enabled,
                variableComment: variableComment,
                jsLib: jsLib,
                enabledCookieJar: enabledCookieJar,
                concurrentRate: concurrentRate,
                header: header,
                loginUrl: loginUrl,
                loginUi: loginUi,
                loginCheckJs: loginCheckJs,
                coverDecodeJs: coverDecodeJs,
                sortUrl: sortUrl,
                singleUrl: singleUrl,
                articleStyle: articleStyle,
                ruleArticles: ruleArticles,
                ruleNextPage: ruleNextPage,
                ruleTitle: ruleTitle,
                rulePubDate: rulePubDate,
                ruleDescription: ruleDescription,
                ruleImage: ruleImage,
                ruleLink: ruleLink,
                ruleContent: ruleContent,
                contentWhitelist: contentWhitelist,
                contentBlacklist: contentBlacklist,
                shouldOverrideUrlLoading: shouldOverrideUrlLoading,
                style: style,
                startStyle: startStyle,
                startHtml: startHtml,
                startJs: startJs,
                preloadJs: preloadJs,
                searchUrl: searchUrl,
                nextContentUrl: nextContentUrl,
                type: type,
                cacheFirst: cacheFirst,
                enableJs: enableJs,
                loadWithBaseUrl: loadWithBaseUrl,
                injectJs: injectJs,
                lastUpdateTime: lastUpdateTime,
                customOrder: customOrder,
                preload: preload,
                enableReadRecord: enableReadRecord,
                showWebLog: showWebLog,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceUrl,
                required String sourceName,
                required String sourceIcon,
                Value<String?> sourceGroup = const Value.absent(),
                Value<String?> sourceComment = const Value.absent(),
                required int enabled,
                Value<String?> variableComment = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<int?> enabledCookieJar = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> loginUi = const Value.absent(),
                Value<String?> loginCheckJs = const Value.absent(),
                Value<String?> coverDecodeJs = const Value.absent(),
                Value<String?> sortUrl = const Value.absent(),
                required int singleUrl,
                Value<int> articleStyle = const Value.absent(),
                Value<String?> ruleArticles = const Value.absent(),
                Value<String?> ruleNextPage = const Value.absent(),
                Value<String?> ruleTitle = const Value.absent(),
                Value<String?> rulePubDate = const Value.absent(),
                Value<String?> ruleDescription = const Value.absent(),
                Value<String?> ruleImage = const Value.absent(),
                Value<String?> ruleLink = const Value.absent(),
                Value<String?> ruleContent = const Value.absent(),
                Value<String?> contentWhitelist = const Value.absent(),
                Value<String?> contentBlacklist = const Value.absent(),
                Value<String?> shouldOverrideUrlLoading = const Value.absent(),
                Value<String?> style = const Value.absent(),
                Value<String?> startStyle = const Value.absent(),
                Value<String?> startHtml = const Value.absent(),
                Value<String?> startJs = const Value.absent(),
                Value<String?> preloadJs = const Value.absent(),
                Value<String?> searchUrl = const Value.absent(),
                Value<String?> nextContentUrl = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<int> cacheFirst = const Value.absent(),
                Value<int> enableJs = const Value.absent(),
                Value<int> loadWithBaseUrl = const Value.absent(),
                Value<String?> injectJs = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<int> preload = const Value.absent(),
                Value<int> enableReadRecord = const Value.absent(),
                Value<int> showWebLog = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssSourcesCompanion.insert(
                sourceUrl: sourceUrl,
                sourceName: sourceName,
                sourceIcon: sourceIcon,
                sourceGroup: sourceGroup,
                sourceComment: sourceComment,
                enabled: enabled,
                variableComment: variableComment,
                jsLib: jsLib,
                enabledCookieJar: enabledCookieJar,
                concurrentRate: concurrentRate,
                header: header,
                loginUrl: loginUrl,
                loginUi: loginUi,
                loginCheckJs: loginCheckJs,
                coverDecodeJs: coverDecodeJs,
                sortUrl: sortUrl,
                singleUrl: singleUrl,
                articleStyle: articleStyle,
                ruleArticles: ruleArticles,
                ruleNextPage: ruleNextPage,
                ruleTitle: ruleTitle,
                rulePubDate: rulePubDate,
                ruleDescription: ruleDescription,
                ruleImage: ruleImage,
                ruleLink: ruleLink,
                ruleContent: ruleContent,
                contentWhitelist: contentWhitelist,
                contentBlacklist: contentBlacklist,
                shouldOverrideUrlLoading: shouldOverrideUrlLoading,
                style: style,
                startStyle: startStyle,
                startHtml: startHtml,
                startJs: startJs,
                preloadJs: preloadJs,
                searchUrl: searchUrl,
                nextContentUrl: nextContentUrl,
                type: type,
                cacheFirst: cacheFirst,
                enableJs: enableJs,
                loadWithBaseUrl: loadWithBaseUrl,
                injectJs: injectJs,
                lastUpdateTime: lastUpdateTime,
                customOrder: customOrder,
                preload: preload,
                enableReadRecord: enableReadRecord,
                showWebLog: showWebLog,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RssSourcesTable, RssSource>(table),
                  BaseReferences<_$AppDatabase, $RssSourcesTable, RssSource>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RssSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RssSourcesTable,
      RssSource,
      $$RssSourcesTableFilterComposer,
      $$RssSourcesTableOrderingComposer,
      $$RssSourcesTableAnnotationComposer,
      $$RssSourcesTableCreateCompanionBuilder,
      $$RssSourcesTableUpdateCompanionBuilder,
      (RssSource, BaseReferences<_$AppDatabase, $RssSourcesTable, RssSource>),
      RssSource,
      PrefetchHooks Function()
    >;
typedef $$BookmarksTableCreateCompanionBuilder = BookmarksCompanion Function({
  Value<int> time,
  required String bookName,
  required String bookAuthor,
  required int chapterIndex,
  required int chapterPos,
  required String chapterName,
  required String bookText,
  required String content,
});
typedef $$BookmarksTableUpdateCompanionBuilder = BookmarksCompanion Function({
  Value<int> time,
  Value<String> bookName,
  Value<String> bookAuthor,
  Value<int> chapterIndex,
  Value<int> chapterPos,
  Value<String> chapterName,
  Value<String> bookText,
  Value<String> content,
});

class $$BookmarksTableFilterComposer
    extends Composer<_$AppDatabase, $BookmarksTable> {
  $$BookmarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookName => $composableBuilder(
    column: $table.bookName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookAuthor => $composableBuilder(
    column: $table.bookAuthor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chapterIndex => $composableBuilder(
    column: $table.chapterIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chapterPos => $composableBuilder(
    column: $table.chapterPos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterName => $composableBuilder(
    column: $table.chapterName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookText => $composableBuilder(
    column: $table.bookText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookmarksTableOrderingComposer
    extends Composer<_$AppDatabase, $BookmarksTable> {
  $$BookmarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookName => $composableBuilder(
    column: $table.bookName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookAuthor => $composableBuilder(
    column: $table.bookAuthor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chapterIndex => $composableBuilder(
    column: $table.chapterIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chapterPos => $composableBuilder(
    column: $table.chapterPos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterName => $composableBuilder(
    column: $table.chapterName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookText => $composableBuilder(
    column: $table.bookText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookmarksTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookmarksTable> {
  $$BookmarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get time =>
      $composableBuilder(column: $table.time, builder: (column) => column);

  GeneratedColumn<String> get bookName =>
      $composableBuilder(column: $table.bookName, builder: (column) => column);

  GeneratedColumn<String> get bookAuthor => $composableBuilder(
    column: $table.bookAuthor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get chapterIndex => $composableBuilder(
    column: $table.chapterIndex,
    builder: (column) => column,
  );

  GeneratedColumn<int> get chapterPos => $composableBuilder(
    column: $table.chapterPos,
    builder: (column) => column,
  );

  GeneratedColumn<String> get chapterName => $composableBuilder(
    column: $table.chapterName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookText =>
      $composableBuilder(column: $table.bookText, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);
}

class $$BookmarksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookmarksTable,
          Bookmark,
          $$BookmarksTableFilterComposer,
          $$BookmarksTableOrderingComposer,
          $$BookmarksTableAnnotationComposer,
          $$BookmarksTableCreateCompanionBuilder,
          $$BookmarksTableUpdateCompanionBuilder,
          (Bookmark, BaseReferences<_$AppDatabase, $BookmarksTable, Bookmark>),
          Bookmark,
          PrefetchHooks Function()
        > {
  $$BookmarksTableTableManager(_$AppDatabase db, $BookmarksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookmarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookmarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookmarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> time = const Value.absent(),
                Value<String> bookName = const Value.absent(),
                Value<String> bookAuthor = const Value.absent(),
                Value<int> chapterIndex = const Value.absent(),
                Value<int> chapterPos = const Value.absent(),
                Value<String> chapterName = const Value.absent(),
                Value<String> bookText = const Value.absent(),
                Value<String> content = const Value.absent(),
              }) => BookmarksCompanion(
                time: time,
                bookName: bookName,
                bookAuthor: bookAuthor,
                chapterIndex: chapterIndex,
                chapterPos: chapterPos,
                chapterName: chapterName,
                bookText: bookText,
                content: content,
              ),
          createCompanionCallback:
              ({
                Value<int> time = const Value.absent(),
                required String bookName,
                required String bookAuthor,
                required int chapterIndex,
                required int chapterPos,
                required String chapterName,
                required String bookText,
                required String content,
              }) => BookmarksCompanion.insert(
                time: time,
                bookName: bookName,
                bookAuthor: bookAuthor,
                chapterIndex: chapterIndex,
                chapterPos: chapterPos,
                chapterName: chapterName,
                bookText: bookText,
                content: content,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BookmarksTable, Bookmark>(table),
                  BaseReferences<_$AppDatabase, $BookmarksTable, Bookmark>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BookmarksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookmarksTable,
      Bookmark,
      $$BookmarksTableFilterComposer,
      $$BookmarksTableOrderingComposer,
      $$BookmarksTableAnnotationComposer,
      $$BookmarksTableCreateCompanionBuilder,
      $$BookmarksTableUpdateCompanionBuilder,
      (Bookmark, BaseReferences<_$AppDatabase, $BookmarksTable, Bookmark>),
      Bookmark,
      PrefetchHooks Function()
    >;
typedef $$RssArticlesTableCreateCompanionBuilder =
    RssArticlesCompanion Function({
      required String origin,
      required String sort,
      required String title,
      required int order,
      required String link,
      Value<String?> pubDate,
      Value<String?> description,
      Value<String?> content,
      Value<String?> image,
      Value<int> type,
      Value<String> group,
      required int read,
      Value<String?> variable,
      Value<int> durPos,
      Value<int> rowid,
    });
typedef $$RssArticlesTableUpdateCompanionBuilder =
    RssArticlesCompanion Function({
      Value<String> origin,
      Value<String> sort,
      Value<String> title,
      Value<int> order,
      Value<String> link,
      Value<String?> pubDate,
      Value<String?> description,
      Value<String?> content,
      Value<String?> image,
      Value<int> type,
      Value<String> group,
      Value<int> read,
      Value<String?> variable,
      Value<int> durPos,
      Value<int> rowid,
    });

class $$RssArticlesTableFilterComposer
    extends Composer<_$AppDatabase, $RssArticlesTable> {
  $$RssArticlesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pubDate => $composableBuilder(
    column: $table.pubDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get image => $composableBuilder(
    column: $table.image,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get read => $composableBuilder(
    column: $table.read,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durPos => $composableBuilder(
    column: $table.durPos,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RssArticlesTableOrderingComposer
    extends Composer<_$AppDatabase, $RssArticlesTable> {
  $$RssArticlesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pubDate => $composableBuilder(
    column: $table.pubDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get image => $composableBuilder(
    column: $table.image,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get read => $composableBuilder(
    column: $table.read,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durPos => $composableBuilder(
    column: $table.durPos,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RssArticlesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RssArticlesTable> {
  $$RssArticlesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<String> get sort =>
      $composableBuilder(column: $table.sort, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);

  GeneratedColumn<String> get link =>
      $composableBuilder(column: $table.link, builder: (column) => column);

  GeneratedColumn<String> get pubDate =>
      $composableBuilder(column: $table.pubDate, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<String> get image =>
      $composableBuilder(column: $table.image, builder: (column) => column);

  GeneratedColumn<int> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get group =>
      $composableBuilder(column: $table.group, builder: (column) => column);

  GeneratedColumn<int> get read =>
      $composableBuilder(column: $table.read, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<int> get durPos =>
      $composableBuilder(column: $table.durPos, builder: (column) => column);
}

class $$RssArticlesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RssArticlesTable,
          RssArticle,
          $$RssArticlesTableFilterComposer,
          $$RssArticlesTableOrderingComposer,
          $$RssArticlesTableAnnotationComposer,
          $$RssArticlesTableCreateCompanionBuilder,
          $$RssArticlesTableUpdateCompanionBuilder,
          (
            RssArticle,
            BaseReferences<_$AppDatabase, $RssArticlesTable, RssArticle>,
          ),
          RssArticle,
          PrefetchHooks Function()
        > {
  $$RssArticlesTableTableManager(_$AppDatabase db, $RssArticlesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RssArticlesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RssArticlesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RssArticlesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> origin = const Value.absent(),
                Value<String> sort = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int> order = const Value.absent(),
                Value<String> link = const Value.absent(),
                Value<String?> pubDate = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> content = const Value.absent(),
                Value<String?> image = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<String> group = const Value.absent(),
                Value<int> read = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> durPos = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssArticlesCompanion(
                origin: origin,
                sort: sort,
                title: title,
                order: order,
                link: link,
                pubDate: pubDate,
                description: description,
                content: content,
                image: image,
                type: type,
                group: group,
                read: read,
                variable: variable,
                durPos: durPos,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String origin,
                required String sort,
                required String title,
                required int order,
                required String link,
                Value<String?> pubDate = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> content = const Value.absent(),
                Value<String?> image = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<String> group = const Value.absent(),
                required int read,
                Value<String?> variable = const Value.absent(),
                Value<int> durPos = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssArticlesCompanion.insert(
                origin: origin,
                sort: sort,
                title: title,
                order: order,
                link: link,
                pubDate: pubDate,
                description: description,
                content: content,
                image: image,
                type: type,
                group: group,
                read: read,
                variable: variable,
                durPos: durPos,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RssArticlesTable, RssArticle>(table),
                  BaseReferences<_$AppDatabase, $RssArticlesTable, RssArticle>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RssArticlesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RssArticlesTable,
      RssArticle,
      $$RssArticlesTableFilterComposer,
      $$RssArticlesTableOrderingComposer,
      $$RssArticlesTableAnnotationComposer,
      $$RssArticlesTableCreateCompanionBuilder,
      $$RssArticlesTableUpdateCompanionBuilder,
      (
        RssArticle,
        BaseReferences<_$AppDatabase, $RssArticlesTable, RssArticle>,
      ),
      RssArticle,
      PrefetchHooks Function()
    >;
typedef $$RssReadRecordsTableCreateCompanionBuilder =
    RssReadRecordsCompanion Function({
      required String record,
      Value<String?> title,
      Value<int?> readTime,
      required int read,
      Value<String> origin,
      Value<String> sort,
      Value<String?> image,
      Value<int> type,
      Value<int> durPos,
      Value<String?> pubDate,
      Value<int> rowid,
    });
typedef $$RssReadRecordsTableUpdateCompanionBuilder =
    RssReadRecordsCompanion Function({
      Value<String> record,
      Value<String?> title,
      Value<int?> readTime,
      Value<int> read,
      Value<String> origin,
      Value<String> sort,
      Value<String?> image,
      Value<int> type,
      Value<int> durPos,
      Value<String?> pubDate,
      Value<int> rowid,
    });

class $$RssReadRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $RssReadRecordsTable> {
  $$RssReadRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get record => $composableBuilder(
    column: $table.record,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readTime => $composableBuilder(
    column: $table.readTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get read => $composableBuilder(
    column: $table.read,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get image => $composableBuilder(
    column: $table.image,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durPos => $composableBuilder(
    column: $table.durPos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pubDate => $composableBuilder(
    column: $table.pubDate,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RssReadRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $RssReadRecordsTable> {
  $$RssReadRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get record => $composableBuilder(
    column: $table.record,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readTime => $composableBuilder(
    column: $table.readTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get read => $composableBuilder(
    column: $table.read,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get image => $composableBuilder(
    column: $table.image,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durPos => $composableBuilder(
    column: $table.durPos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pubDate => $composableBuilder(
    column: $table.pubDate,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RssReadRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RssReadRecordsTable> {
  $$RssReadRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get record =>
      $composableBuilder(column: $table.record, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get readTime =>
      $composableBuilder(column: $table.readTime, builder: (column) => column);

  GeneratedColumn<int> get read =>
      $composableBuilder(column: $table.read, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<String> get sort =>
      $composableBuilder(column: $table.sort, builder: (column) => column);

  GeneratedColumn<String> get image =>
      $composableBuilder(column: $table.image, builder: (column) => column);

  GeneratedColumn<int> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get durPos =>
      $composableBuilder(column: $table.durPos, builder: (column) => column);

  GeneratedColumn<String> get pubDate =>
      $composableBuilder(column: $table.pubDate, builder: (column) => column);
}

class $$RssReadRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RssReadRecordsTable,
          RssReadRecord,
          $$RssReadRecordsTableFilterComposer,
          $$RssReadRecordsTableOrderingComposer,
          $$RssReadRecordsTableAnnotationComposer,
          $$RssReadRecordsTableCreateCompanionBuilder,
          $$RssReadRecordsTableUpdateCompanionBuilder,
          (
            RssReadRecord,
            BaseReferences<_$AppDatabase, $RssReadRecordsTable, RssReadRecord>,
          ),
          RssReadRecord,
          PrefetchHooks Function()
        > {
  $$RssReadRecordsTableTableManager(
    _$AppDatabase db,
    $RssReadRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RssReadRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RssReadRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RssReadRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> record = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<int?> readTime = const Value.absent(),
                Value<int> read = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<String> sort = const Value.absent(),
                Value<String?> image = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<int> durPos = const Value.absent(),
                Value<String?> pubDate = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssReadRecordsCompanion(
                record: record,
                title: title,
                readTime: readTime,
                read: read,
                origin: origin,
                sort: sort,
                image: image,
                type: type,
                durPos: durPos,
                pubDate: pubDate,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String record,
                Value<String?> title = const Value.absent(),
                Value<int?> readTime = const Value.absent(),
                required int read,
                Value<String> origin = const Value.absent(),
                Value<String> sort = const Value.absent(),
                Value<String?> image = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<int> durPos = const Value.absent(),
                Value<String?> pubDate = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssReadRecordsCompanion.insert(
                record: record,
                title: title,
                readTime: readTime,
                read: read,
                origin: origin,
                sort: sort,
                image: image,
                type: type,
                durPos: durPos,
                pubDate: pubDate,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RssReadRecordsTable, RssReadRecord>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RssReadRecordsTable,
                    RssReadRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RssReadRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RssReadRecordsTable,
      RssReadRecord,
      $$RssReadRecordsTableFilterComposer,
      $$RssReadRecordsTableOrderingComposer,
      $$RssReadRecordsTableAnnotationComposer,
      $$RssReadRecordsTableCreateCompanionBuilder,
      $$RssReadRecordsTableUpdateCompanionBuilder,
      (
        RssReadRecord,
        BaseReferences<_$AppDatabase, $RssReadRecordsTable, RssReadRecord>,
      ),
      RssReadRecord,
      PrefetchHooks Function()
    >;
typedef $$RssStarsTableCreateCompanionBuilder = RssStarsCompanion Function({
  required String origin,
  required String sort,
  required String title,
  required int starTime,
  required String link,
  Value<String?> pubDate,
  Value<String?> description,
  Value<String?> content,
  Value<String?> image,
  Value<String> group,
  Value<String?> variable,
  Value<int> type,
  Value<int> durPos,
  Value<int> rowid,
});
typedef $$RssStarsTableUpdateCompanionBuilder = RssStarsCompanion Function({
  Value<String> origin,
  Value<String> sort,
  Value<String> title,
  Value<int> starTime,
  Value<String> link,
  Value<String?> pubDate,
  Value<String?> description,
  Value<String?> content,
  Value<String?> image,
  Value<String> group,
  Value<String?> variable,
  Value<int> type,
  Value<int> durPos,
  Value<int> rowid,
});

class $$RssStarsTableFilterComposer
    extends Composer<_$AppDatabase, $RssStarsTable> {
  $$RssStarsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get starTime => $composableBuilder(
    column: $table.starTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pubDate => $composableBuilder(
    column: $table.pubDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get image => $composableBuilder(
    column: $table.image,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durPos => $composableBuilder(
    column: $table.durPos,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RssStarsTableOrderingComposer
    extends Composer<_$AppDatabase, $RssStarsTable> {
  $$RssStarsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get starTime => $composableBuilder(
    column: $table.starTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pubDate => $composableBuilder(
    column: $table.pubDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get image => $composableBuilder(
    column: $table.image,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durPos => $composableBuilder(
    column: $table.durPos,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RssStarsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RssStarsTable> {
  $$RssStarsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<String> get sort =>
      $composableBuilder(column: $table.sort, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get starTime =>
      $composableBuilder(column: $table.starTime, builder: (column) => column);

  GeneratedColumn<String> get link =>
      $composableBuilder(column: $table.link, builder: (column) => column);

  GeneratedColumn<String> get pubDate =>
      $composableBuilder(column: $table.pubDate, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<String> get image =>
      $composableBuilder(column: $table.image, builder: (column) => column);

  GeneratedColumn<String> get group =>
      $composableBuilder(column: $table.group, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<int> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get durPos =>
      $composableBuilder(column: $table.durPos, builder: (column) => column);
}

class $$RssStarsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RssStarsTable,
          RssStar,
          $$RssStarsTableFilterComposer,
          $$RssStarsTableOrderingComposer,
          $$RssStarsTableAnnotationComposer,
          $$RssStarsTableCreateCompanionBuilder,
          $$RssStarsTableUpdateCompanionBuilder,
          (RssStar, BaseReferences<_$AppDatabase, $RssStarsTable, RssStar>),
          RssStar,
          PrefetchHooks Function()
        > {
  $$RssStarsTableTableManager(_$AppDatabase db, $RssStarsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RssStarsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RssStarsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RssStarsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> origin = const Value.absent(),
                Value<String> sort = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int> starTime = const Value.absent(),
                Value<String> link = const Value.absent(),
                Value<String?> pubDate = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> content = const Value.absent(),
                Value<String?> image = const Value.absent(),
                Value<String> group = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<int> durPos = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssStarsCompanion(
                origin: origin,
                sort: sort,
                title: title,
                starTime: starTime,
                link: link,
                pubDate: pubDate,
                description: description,
                content: content,
                image: image,
                group: group,
                variable: variable,
                type: type,
                durPos: durPos,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String origin,
                required String sort,
                required String title,
                required int starTime,
                required String link,
                Value<String?> pubDate = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> content = const Value.absent(),
                Value<String?> image = const Value.absent(),
                Value<String> group = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<int> durPos = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssStarsCompanion.insert(
                origin: origin,
                sort: sort,
                title: title,
                starTime: starTime,
                link: link,
                pubDate: pubDate,
                description: description,
                content: content,
                image: image,
                group: group,
                variable: variable,
                type: type,
                durPos: durPos,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RssStarsTable, RssStar>(table),
                  BaseReferences<_$AppDatabase, $RssStarsTable, RssStar>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RssStarsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RssStarsTable,
      RssStar,
      $$RssStarsTableFilterComposer,
      $$RssStarsTableOrderingComposer,
      $$RssStarsTableAnnotationComposer,
      $$RssStarsTableCreateCompanionBuilder,
      $$RssStarsTableUpdateCompanionBuilder,
      (RssStar, BaseReferences<_$AppDatabase, $RssStarsTable, RssStar>),
      RssStar,
      PrefetchHooks Function()
    >;
typedef $$TxtTocRulesTableCreateCompanionBuilder =
    TxtTocRulesCompanion Function({
      Value<int> id,
      required String name,
      required String rule,
      Value<String> replacement,
      Value<String?> example,
      required int serialNumber,
      required int enable,
    });
typedef $$TxtTocRulesTableUpdateCompanionBuilder =
    TxtTocRulesCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<String> rule,
      Value<String> replacement,
      Value<String?> example,
      Value<int> serialNumber,
      Value<int> enable,
    });

class $$TxtTocRulesTableFilterComposer
    extends Composer<_$AppDatabase, $TxtTocRulesTable> {
  $$TxtTocRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rule => $composableBuilder(
    column: $table.rule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replacement => $composableBuilder(
    column: $table.replacement,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get example => $composableBuilder(
    column: $table.example,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serialNumber => $composableBuilder(
    column: $table.serialNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enable => $composableBuilder(
    column: $table.enable,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TxtTocRulesTableOrderingComposer
    extends Composer<_$AppDatabase, $TxtTocRulesTable> {
  $$TxtTocRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rule => $composableBuilder(
    column: $table.rule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replacement => $composableBuilder(
    column: $table.replacement,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get example => $composableBuilder(
    column: $table.example,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serialNumber => $composableBuilder(
    column: $table.serialNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enable => $composableBuilder(
    column: $table.enable,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TxtTocRulesTableAnnotationComposer
    extends Composer<_$AppDatabase, $TxtTocRulesTable> {
  $$TxtTocRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get rule =>
      $composableBuilder(column: $table.rule, builder: (column) => column);

  GeneratedColumn<String> get replacement => $composableBuilder(
    column: $table.replacement,
    builder: (column) => column,
  );

  GeneratedColumn<String> get example =>
      $composableBuilder(column: $table.example, builder: (column) => column);

  GeneratedColumn<int> get serialNumber => $composableBuilder(
    column: $table.serialNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get enable =>
      $composableBuilder(column: $table.enable, builder: (column) => column);
}

class $$TxtTocRulesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TxtTocRulesTable,
          TxtTocRule,
          $$TxtTocRulesTableFilterComposer,
          $$TxtTocRulesTableOrderingComposer,
          $$TxtTocRulesTableAnnotationComposer,
          $$TxtTocRulesTableCreateCompanionBuilder,
          $$TxtTocRulesTableUpdateCompanionBuilder,
          (
            TxtTocRule,
            BaseReferences<_$AppDatabase, $TxtTocRulesTable, TxtTocRule>,
          ),
          TxtTocRule,
          PrefetchHooks Function()
        > {
  $$TxtTocRulesTableTableManager(_$AppDatabase db, $TxtTocRulesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TxtTocRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TxtTocRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TxtTocRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> rule = const Value.absent(),
                Value<String> replacement = const Value.absent(),
                Value<String?> example = const Value.absent(),
                Value<int> serialNumber = const Value.absent(),
                Value<int> enable = const Value.absent(),
              }) => TxtTocRulesCompanion(
                id: id,
                name: name,
                rule: rule,
                replacement: replacement,
                example: example,
                serialNumber: serialNumber,
                enable: enable,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required String rule,
                Value<String> replacement = const Value.absent(),
                Value<String?> example = const Value.absent(),
                required int serialNumber,
                required int enable,
              }) => TxtTocRulesCompanion.insert(
                id: id,
                name: name,
                rule: rule,
                replacement: replacement,
                example: example,
                serialNumber: serialNumber,
                enable: enable,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TxtTocRulesTable, TxtTocRule>(table),
                  BaseReferences<_$AppDatabase, $TxtTocRulesTable, TxtTocRule>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TxtTocRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TxtTocRulesTable,
      TxtTocRule,
      $$TxtTocRulesTableFilterComposer,
      $$TxtTocRulesTableOrderingComposer,
      $$TxtTocRulesTableAnnotationComposer,
      $$TxtTocRulesTableCreateCompanionBuilder,
      $$TxtTocRulesTableUpdateCompanionBuilder,
      (
        TxtTocRule,
        BaseReferences<_$AppDatabase, $TxtTocRulesTable, TxtTocRule>,
      ),
      TxtTocRule,
      PrefetchHooks Function()
    >;
typedef $$ReadRecordsTableCreateCompanionBuilder =
    ReadRecordsCompanion Function({
      required String deviceId,
      required String bookName,
      Value<String> author,
      Value<int> readTime,
      Value<int> lastRead,
      Value<String?> lastChapterTitle,
      Value<int> lastChapterIndex,
      Value<int> lastChapterPos,
      Value<String?> coverUrl,
      Value<String?> resolvedAuthor,
      Value<String> displayBookName,
      Value<String> displayAuthor,
      Value<int> metadataEditedAt,
      Value<int> rowid,
    });
typedef $$ReadRecordsTableUpdateCompanionBuilder =
    ReadRecordsCompanion Function({
      Value<String> deviceId,
      Value<String> bookName,
      Value<String> author,
      Value<int> readTime,
      Value<int> lastRead,
      Value<String?> lastChapterTitle,
      Value<int> lastChapterIndex,
      Value<int> lastChapterPos,
      Value<String?> coverUrl,
      Value<String?> resolvedAuthor,
      Value<String> displayBookName,
      Value<String> displayAuthor,
      Value<int> metadataEditedAt,
      Value<int> rowid,
    });

class $$ReadRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $ReadRecordsTable> {
  $$ReadRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookName => $composableBuilder(
    column: $table.bookName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readTime => $composableBuilder(
    column: $table.readTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastRead => $composableBuilder(
    column: $table.lastRead,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastChapterTitle => $composableBuilder(
    column: $table.lastChapterTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastChapterIndex => $composableBuilder(
    column: $table.lastChapterIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastChapterPos => $composableBuilder(
    column: $table.lastChapterPos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resolvedAuthor => $composableBuilder(
    column: $table.resolvedAuthor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayBookName => $composableBuilder(
    column: $table.displayBookName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayAuthor => $composableBuilder(
    column: $table.displayAuthor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get metadataEditedAt => $composableBuilder(
    column: $table.metadataEditedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReadRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReadRecordsTable> {
  $$ReadRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookName => $composableBuilder(
    column: $table.bookName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readTime => $composableBuilder(
    column: $table.readTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastRead => $composableBuilder(
    column: $table.lastRead,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastChapterTitle => $composableBuilder(
    column: $table.lastChapterTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastChapterIndex => $composableBuilder(
    column: $table.lastChapterIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastChapterPos => $composableBuilder(
    column: $table.lastChapterPos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resolvedAuthor => $composableBuilder(
    column: $table.resolvedAuthor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayBookName => $composableBuilder(
    column: $table.displayBookName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayAuthor => $composableBuilder(
    column: $table.displayAuthor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get metadataEditedAt => $composableBuilder(
    column: $table.metadataEditedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReadRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReadRecordsTable> {
  $$ReadRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<String> get bookName =>
      $composableBuilder(column: $table.bookName, builder: (column) => column);

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<int> get readTime =>
      $composableBuilder(column: $table.readTime, builder: (column) => column);

  GeneratedColumn<int> get lastRead =>
      $composableBuilder(column: $table.lastRead, builder: (column) => column);

  GeneratedColumn<String> get lastChapterTitle => $composableBuilder(
    column: $table.lastChapterTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastChapterIndex => $composableBuilder(
    column: $table.lastChapterIndex,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastChapterPos => $composableBuilder(
    column: $table.lastChapterPos,
    builder: (column) => column,
  );

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get resolvedAuthor => $composableBuilder(
    column: $table.resolvedAuthor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get displayBookName => $composableBuilder(
    column: $table.displayBookName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get displayAuthor => $composableBuilder(
    column: $table.displayAuthor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get metadataEditedAt => $composableBuilder(
    column: $table.metadataEditedAt,
    builder: (column) => column,
  );
}

class $$ReadRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReadRecordsTable,
          ReadRecord,
          $$ReadRecordsTableFilterComposer,
          $$ReadRecordsTableOrderingComposer,
          $$ReadRecordsTableAnnotationComposer,
          $$ReadRecordsTableCreateCompanionBuilder,
          $$ReadRecordsTableUpdateCompanionBuilder,
          (
            ReadRecord,
            BaseReferences<_$AppDatabase, $ReadRecordsTable, ReadRecord>,
          ),
          ReadRecord,
          PrefetchHooks Function()
        > {
  $$ReadRecordsTableTableManager(_$AppDatabase db, $ReadRecordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReadRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReadRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReadRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> deviceId = const Value.absent(),
                Value<String> bookName = const Value.absent(),
                Value<String> author = const Value.absent(),
                Value<int> readTime = const Value.absent(),
                Value<int> lastRead = const Value.absent(),
                Value<String?> lastChapterTitle = const Value.absent(),
                Value<int> lastChapterIndex = const Value.absent(),
                Value<int> lastChapterPos = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> resolvedAuthor = const Value.absent(),
                Value<String> displayBookName = const Value.absent(),
                Value<String> displayAuthor = const Value.absent(),
                Value<int> metadataEditedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReadRecordsCompanion(
                deviceId: deviceId,
                bookName: bookName,
                author: author,
                readTime: readTime,
                lastRead: lastRead,
                lastChapterTitle: lastChapterTitle,
                lastChapterIndex: lastChapterIndex,
                lastChapterPos: lastChapterPos,
                coverUrl: coverUrl,
                resolvedAuthor: resolvedAuthor,
                displayBookName: displayBookName,
                displayAuthor: displayAuthor,
                metadataEditedAt: metadataEditedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String deviceId,
                required String bookName,
                Value<String> author = const Value.absent(),
                Value<int> readTime = const Value.absent(),
                Value<int> lastRead = const Value.absent(),
                Value<String?> lastChapterTitle = const Value.absent(),
                Value<int> lastChapterIndex = const Value.absent(),
                Value<int> lastChapterPos = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> resolvedAuthor = const Value.absent(),
                Value<String> displayBookName = const Value.absent(),
                Value<String> displayAuthor = const Value.absent(),
                Value<int> metadataEditedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReadRecordsCompanion.insert(
                deviceId: deviceId,
                bookName: bookName,
                author: author,
                readTime: readTime,
                lastRead: lastRead,
                lastChapterTitle: lastChapterTitle,
                lastChapterIndex: lastChapterIndex,
                lastChapterPos: lastChapterPos,
                coverUrl: coverUrl,
                resolvedAuthor: resolvedAuthor,
                displayBookName: displayBookName,
                displayAuthor: displayAuthor,
                metadataEditedAt: metadataEditedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReadRecordsTable, ReadRecord>(table),
                  BaseReferences<_$AppDatabase, $ReadRecordsTable, ReadRecord>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReadRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReadRecordsTable,
      ReadRecord,
      $$ReadRecordsTableFilterComposer,
      $$ReadRecordsTableOrderingComposer,
      $$ReadRecordsTableAnnotationComposer,
      $$ReadRecordsTableCreateCompanionBuilder,
      $$ReadRecordsTableUpdateCompanionBuilder,
      (
        ReadRecord,
        BaseReferences<_$AppDatabase, $ReadRecordsTable, ReadRecord>,
      ),
      ReadRecord,
      PrefetchHooks Function()
    >;
typedef $$HttpTTSTableCreateCompanionBuilder = HttpTTSCompanion Function({
  Value<int> id,
  required String name,
  required String url,
  Value<String?> contentType,
  Value<String?> concurrentRate,
  Value<String?> loginUrl,
  Value<String?> loginUi,
  Value<String?> header,
  Value<String?> jsLib,
  Value<int?> enabledCookieJar,
  Value<String?> loginCheckJs,
  Value<int> lastUpdateTime,
});
typedef $$HttpTTSTableUpdateCompanionBuilder = HttpTTSCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String> url,
  Value<String?> contentType,
  Value<String?> concurrentRate,
  Value<String?> loginUrl,
  Value<String?> loginUi,
  Value<String?> header,
  Value<String?> jsLib,
  Value<int?> enabledCookieJar,
  Value<String?> loginCheckJs,
  Value<int> lastUpdateTime,
});

class $$HttpTTSTableFilterComposer
    extends Composer<_$AppDatabase, $HttpTTSTable> {
  $$HttpTTSTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUi => $composableBuilder(
    column: $table.loginUi,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HttpTTSTableOrderingComposer
    extends Composer<_$AppDatabase, $HttpTTSTable> {
  $$HttpTTSTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUi => $composableBuilder(
    column: $table.loginUi,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HttpTTSTableAnnotationComposer
    extends Composer<_$AppDatabase, $HttpTTSTable> {
  $$HttpTTSTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get loginUrl =>
      $composableBuilder(column: $table.loginUrl, builder: (column) => column);

  GeneratedColumn<String> get loginUi =>
      $composableBuilder(column: $table.loginUi, builder: (column) => column);

  GeneratedColumn<String> get header =>
      $composableBuilder(column: $table.header, builder: (column) => column);

  GeneratedColumn<String> get jsLib =>
      $composableBuilder(column: $table.jsLib, builder: (column) => column);

  GeneratedColumn<int> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => column,
  );

  GeneratedColumn<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => column,
  );
}

class $$HttpTTSTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HttpTTSTable,
          HttpTTSData,
          $$HttpTTSTableFilterComposer,
          $$HttpTTSTableOrderingComposer,
          $$HttpTTSTableAnnotationComposer,
          $$HttpTTSTableCreateCompanionBuilder,
          $$HttpTTSTableUpdateCompanionBuilder,
          (
            HttpTTSData,
            BaseReferences<_$AppDatabase, $HttpTTSTable, HttpTTSData>,
          ),
          HttpTTSData,
          PrefetchHooks Function()
        > {
  $$HttpTTSTableTableManager(_$AppDatabase db, $HttpTTSTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HttpTTSTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HttpTTSTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HttpTTSTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> url = const Value.absent(),
                Value<String?> contentType = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> loginUi = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<int?> enabledCookieJar = const Value.absent(),
                Value<String?> loginCheckJs = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
              }) => HttpTTSCompanion(
                id: id,
                name: name,
                url: url,
                contentType: contentType,
                concurrentRate: concurrentRate,
                loginUrl: loginUrl,
                loginUi: loginUi,
                header: header,
                jsLib: jsLib,
                enabledCookieJar: enabledCookieJar,
                loginCheckJs: loginCheckJs,
                lastUpdateTime: lastUpdateTime,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required String url,
                Value<String?> contentType = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> loginUi = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<int?> enabledCookieJar = const Value.absent(),
                Value<String?> loginCheckJs = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
              }) => HttpTTSCompanion.insert(
                id: id,
                name: name,
                url: url,
                contentType: contentType,
                concurrentRate: concurrentRate,
                loginUrl: loginUrl,
                loginUi: loginUi,
                header: header,
                jsLib: jsLib,
                enabledCookieJar: enabledCookieJar,
                loginCheckJs: loginCheckJs,
                lastUpdateTime: lastUpdateTime,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HttpTTSTable, HttpTTSData>(table),
                  BaseReferences<_$AppDatabase, $HttpTTSTable, HttpTTSData>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$HttpTTSTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HttpTTSTable,
      HttpTTSData,
      $$HttpTTSTableFilterComposer,
      $$HttpTTSTableOrderingComposer,
      $$HttpTTSTableAnnotationComposer,
      $$HttpTTSTableCreateCompanionBuilder,
      $$HttpTTSTableUpdateCompanionBuilder,
      (HttpTTSData, BaseReferences<_$AppDatabase, $HttpTTSTable, HttpTTSData>),
      HttpTTSData,
      PrefetchHooks Function()
    >;
typedef $$CachesTableCreateCompanionBuilder = CachesCompanion Function({
  required String key,
  Value<String?> value,
  required int deadline,
  Value<int> rowid,
});
typedef $$CachesTableUpdateCompanionBuilder = CachesCompanion Function({
  Value<String> key,
  Value<String?> value,
  Value<int> deadline,
  Value<int> rowid,
});

class $$CachesTableFilterComposer
    extends Composer<_$AppDatabase, $CachesTable> {
  $$CachesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deadline => $composableBuilder(
    column: $table.deadline,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachesTableOrderingComposer
    extends Composer<_$AppDatabase, $CachesTable> {
  $$CachesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deadline => $composableBuilder(
    column: $table.deadline,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachesTable> {
  $$CachesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<int> get deadline =>
      $composableBuilder(column: $table.deadline, builder: (column) => column);
}

class $$CachesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachesTable,
          Cache,
          $$CachesTableFilterComposer,
          $$CachesTableOrderingComposer,
          $$CachesTableAnnotationComposer,
          $$CachesTableCreateCompanionBuilder,
          $$CachesTableUpdateCompanionBuilder,
          (Cache, BaseReferences<_$AppDatabase, $CachesTable, Cache>),
          Cache,
          PrefetchHooks Function()
        > {
  $$CachesTableTableManager(_$AppDatabase db, $CachesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String?> value = const Value.absent(),
                Value<int> deadline = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachesCompanion(
                key: key,
                value: value,
                deadline: deadline,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                Value<String?> value = const Value.absent(),
                required int deadline,
                Value<int> rowid = const Value.absent(),
              }) => CachesCompanion.insert(
                key: key,
                value: value,
                deadline: deadline,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachesTable, Cache>(table),
                  BaseReferences<_$AppDatabase, $CachesTable, Cache>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachesTable,
      Cache,
      $$CachesTableFilterComposer,
      $$CachesTableOrderingComposer,
      $$CachesTableAnnotationComposer,
      $$CachesTableCreateCompanionBuilder,
      $$CachesTableUpdateCompanionBuilder,
      (Cache, BaseReferences<_$AppDatabase, $CachesTable, Cache>),
      Cache,
      PrefetchHooks Function()
    >;
typedef $$RuleSubsTableCreateCompanionBuilder = RuleSubsCompanion Function({
  Value<int> id,
  required String name,
  required String url,
  required int type,
  required int customOrder,
  required int autoUpdate,
  required int update,
  Value<int> updateInterval,
  Value<int> silentUpdate,
  Value<String> js,
  Value<String?> showRule,
  Value<String> sourceUrl,
});
typedef $$RuleSubsTableUpdateCompanionBuilder = RuleSubsCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String> url,
  Value<int> type,
  Value<int> customOrder,
  Value<int> autoUpdate,
  Value<int> update,
  Value<int> updateInterval,
  Value<int> silentUpdate,
  Value<String> js,
  Value<String?> showRule,
  Value<String> sourceUrl,
});

class $$RuleSubsTableFilterComposer
    extends Composer<_$AppDatabase, $RuleSubsTable> {
  $$RuleSubsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get autoUpdate => $composableBuilder(
    column: $table.autoUpdate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get update => $composableBuilder(
    column: $table.update,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updateInterval => $composableBuilder(
    column: $table.updateInterval,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get silentUpdate => $composableBuilder(
    column: $table.silentUpdate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get js => $composableBuilder(
    column: $table.js,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get showRule => $composableBuilder(
    column: $table.showRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RuleSubsTableOrderingComposer
    extends Composer<_$AppDatabase, $RuleSubsTable> {
  $$RuleSubsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get autoUpdate => $composableBuilder(
    column: $table.autoUpdate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get update => $composableBuilder(
    column: $table.update,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updateInterval => $composableBuilder(
    column: $table.updateInterval,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get silentUpdate => $composableBuilder(
    column: $table.silentUpdate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get js => $composableBuilder(
    column: $table.js,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get showRule => $composableBuilder(
    column: $table.showRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RuleSubsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RuleSubsTable> {
  $$RuleSubsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<int> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => column,
  );

  GeneratedColumn<int> get autoUpdate => $composableBuilder(
    column: $table.autoUpdate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get update =>
      $composableBuilder(column: $table.update, builder: (column) => column);

  GeneratedColumn<int> get updateInterval => $composableBuilder(
    column: $table.updateInterval,
    builder: (column) => column,
  );

  GeneratedColumn<int> get silentUpdate => $composableBuilder(
    column: $table.silentUpdate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get js =>
      $composableBuilder(column: $table.js, builder: (column) => column);

  GeneratedColumn<String> get showRule =>
      $composableBuilder(column: $table.showRule, builder: (column) => column);

  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);
}

class $$RuleSubsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RuleSubsTable,
          RuleSub,
          $$RuleSubsTableFilterComposer,
          $$RuleSubsTableOrderingComposer,
          $$RuleSubsTableAnnotationComposer,
          $$RuleSubsTableCreateCompanionBuilder,
          $$RuleSubsTableUpdateCompanionBuilder,
          (RuleSub, BaseReferences<_$AppDatabase, $RuleSubsTable, RuleSub>),
          RuleSub,
          PrefetchHooks Function()
        > {
  $$RuleSubsTableTableManager(_$AppDatabase db, $RuleSubsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RuleSubsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RuleSubsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RuleSubsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> url = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<int> autoUpdate = const Value.absent(),
                Value<int> update = const Value.absent(),
                Value<int> updateInterval = const Value.absent(),
                Value<int> silentUpdate = const Value.absent(),
                Value<String> js = const Value.absent(),
                Value<String?> showRule = const Value.absent(),
                Value<String> sourceUrl = const Value.absent(),
              }) => RuleSubsCompanion(
                id: id,
                name: name,
                url: url,
                type: type,
                customOrder: customOrder,
                autoUpdate: autoUpdate,
                update: update,
                updateInterval: updateInterval,
                silentUpdate: silentUpdate,
                js: js,
                showRule: showRule,
                sourceUrl: sourceUrl,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required String url,
                required int type,
                required int customOrder,
                required int autoUpdate,
                required int update,
                Value<int> updateInterval = const Value.absent(),
                Value<int> silentUpdate = const Value.absent(),
                Value<String> js = const Value.absent(),
                Value<String?> showRule = const Value.absent(),
                Value<String> sourceUrl = const Value.absent(),
              }) => RuleSubsCompanion.insert(
                id: id,
                name: name,
                url: url,
                type: type,
                customOrder: customOrder,
                autoUpdate: autoUpdate,
                update: update,
                updateInterval: updateInterval,
                silentUpdate: silentUpdate,
                js: js,
                showRule: showRule,
                sourceUrl: sourceUrl,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RuleSubsTable, RuleSub>(table),
                  BaseReferences<_$AppDatabase, $RuleSubsTable, RuleSub>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RuleSubsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RuleSubsTable,
      RuleSub,
      $$RuleSubsTableFilterComposer,
      $$RuleSubsTableOrderingComposer,
      $$RuleSubsTableAnnotationComposer,
      $$RuleSubsTableCreateCompanionBuilder,
      $$RuleSubsTableUpdateCompanionBuilder,
      (RuleSub, BaseReferences<_$AppDatabase, $RuleSubsTable, RuleSub>),
      RuleSub,
      PrefetchHooks Function()
    >;
typedef $$DictRulesTableCreateCompanionBuilder = DictRulesCompanion Function({
  required String name,
  required String urlRule,
  required String showRule,
  Value<int> enabled,
  Value<int> sortNumber,
  Value<int> rowid,
});
typedef $$DictRulesTableUpdateCompanionBuilder = DictRulesCompanion Function({
  Value<String> name,
  Value<String> urlRule,
  Value<String> showRule,
  Value<int> enabled,
  Value<int> sortNumber,
  Value<int> rowid,
});

class $$DictRulesTableFilterComposer
    extends Composer<_$AppDatabase, $DictRulesTable> {
  $$DictRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get urlRule => $composableBuilder(
    column: $table.urlRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get showRule => $composableBuilder(
    column: $table.showRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortNumber => $composableBuilder(
    column: $table.sortNumber,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DictRulesTableOrderingComposer
    extends Composer<_$AppDatabase, $DictRulesTable> {
  $$DictRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get urlRule => $composableBuilder(
    column: $table.urlRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get showRule => $composableBuilder(
    column: $table.showRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortNumber => $composableBuilder(
    column: $table.sortNumber,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DictRulesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DictRulesTable> {
  $$DictRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get urlRule =>
      $composableBuilder(column: $table.urlRule, builder: (column) => column);

  GeneratedColumn<String> get showRule =>
      $composableBuilder(column: $table.showRule, builder: (column) => column);

  GeneratedColumn<int> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get sortNumber => $composableBuilder(
    column: $table.sortNumber,
    builder: (column) => column,
  );
}

class $$DictRulesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DictRulesTable,
          DictRule,
          $$DictRulesTableFilterComposer,
          $$DictRulesTableOrderingComposer,
          $$DictRulesTableAnnotationComposer,
          $$DictRulesTableCreateCompanionBuilder,
          $$DictRulesTableUpdateCompanionBuilder,
          (DictRule, BaseReferences<_$AppDatabase, $DictRulesTable, DictRule>),
          DictRule,
          PrefetchHooks Function()
        > {
  $$DictRulesTableTableManager(_$AppDatabase db, $DictRulesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DictRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DictRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DictRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> name = const Value.absent(),
                Value<String> urlRule = const Value.absent(),
                Value<String> showRule = const Value.absent(),
                Value<int> enabled = const Value.absent(),
                Value<int> sortNumber = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DictRulesCompanion(
                name: name,
                urlRule: urlRule,
                showRule: showRule,
                enabled: enabled,
                sortNumber: sortNumber,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String name,
                required String urlRule,
                required String showRule,
                Value<int> enabled = const Value.absent(),
                Value<int> sortNumber = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DictRulesCompanion.insert(
                name: name,
                urlRule: urlRule,
                showRule: showRule,
                enabled: enabled,
                sortNumber: sortNumber,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DictRulesTable, DictRule>(table),
                  BaseReferences<_$AppDatabase, $DictRulesTable, DictRule>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DictRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DictRulesTable,
      DictRule,
      $$DictRulesTableFilterComposer,
      $$DictRulesTableOrderingComposer,
      $$DictRulesTableAnnotationComposer,
      $$DictRulesTableCreateCompanionBuilder,
      $$DictRulesTableUpdateCompanionBuilder,
      (DictRule, BaseReferences<_$AppDatabase, $DictRulesTable, DictRule>),
      DictRule,
      PrefetchHooks Function()
    >;
typedef $$KeyboardAssistsTableCreateCompanionBuilder =
    KeyboardAssistsCompanion Function({
      Value<int> type,
      Value<String> key,
      Value<String> value,
      Value<int> serialNo,
      Value<int> rowid,
    });
typedef $$KeyboardAssistsTableUpdateCompanionBuilder =
    KeyboardAssistsCompanion Function({
      Value<int> type,
      Value<String> key,
      Value<String> value,
      Value<int> serialNo,
      Value<int> rowid,
    });

class $$KeyboardAssistsTableFilterComposer
    extends Composer<_$AppDatabase, $KeyboardAssistsTable> {
  $$KeyboardAssistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serialNo => $composableBuilder(
    column: $table.serialNo,
    builder: (column) => ColumnFilters(column),
  );
}

class $$KeyboardAssistsTableOrderingComposer
    extends Composer<_$AppDatabase, $KeyboardAssistsTable> {
  $$KeyboardAssistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serialNo => $composableBuilder(
    column: $table.serialNo,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$KeyboardAssistsTableAnnotationComposer
    extends Composer<_$AppDatabase, $KeyboardAssistsTable> {
  $$KeyboardAssistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<int> get serialNo =>
      $composableBuilder(column: $table.serialNo, builder: (column) => column);
}

class $$KeyboardAssistsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $KeyboardAssistsTable,
          KeyboardAssist,
          $$KeyboardAssistsTableFilterComposer,
          $$KeyboardAssistsTableOrderingComposer,
          $$KeyboardAssistsTableAnnotationComposer,
          $$KeyboardAssistsTableCreateCompanionBuilder,
          $$KeyboardAssistsTableUpdateCompanionBuilder,
          (
            KeyboardAssist,
            BaseReferences<
              _$AppDatabase,
              $KeyboardAssistsTable,
              KeyboardAssist
            >,
          ),
          KeyboardAssist,
          PrefetchHooks Function()
        > {
  $$KeyboardAssistsTableTableManager(
    _$AppDatabase db,
    $KeyboardAssistsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KeyboardAssistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KeyboardAssistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KeyboardAssistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> type = const Value.absent(),
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> serialNo = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => KeyboardAssistsCompanion(
                type: type,
                key: key,
                value: value,
                serialNo: serialNo,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> type = const Value.absent(),
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> serialNo = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => KeyboardAssistsCompanion.insert(
                type: type,
                key: key,
                value: value,
                serialNo: serialNo,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KeyboardAssistsTable, KeyboardAssist>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $KeyboardAssistsTable,
                    KeyboardAssist
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$KeyboardAssistsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $KeyboardAssistsTable,
      KeyboardAssist,
      $$KeyboardAssistsTableFilterComposer,
      $$KeyboardAssistsTableOrderingComposer,
      $$KeyboardAssistsTableAnnotationComposer,
      $$KeyboardAssistsTableCreateCompanionBuilder,
      $$KeyboardAssistsTableUpdateCompanionBuilder,
      (
        KeyboardAssist,
        BaseReferences<_$AppDatabase, $KeyboardAssistsTable, KeyboardAssist>,
      ),
      KeyboardAssist,
      PrefetchHooks Function()
    >;
typedef $$ServersTableCreateCompanionBuilder = ServersCompanion Function({
  Value<int> id,
  required String name,
  required String type,
  Value<String?> config,
  required int sortNumber,
});
typedef $$ServersTableUpdateCompanionBuilder = ServersCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String> type,
  Value<String?> config,
  Value<int> sortNumber,
});

class $$ServersTableFilterComposer
    extends Composer<_$AppDatabase, $ServersTable> {
  $$ServersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get config => $composableBuilder(
    column: $table.config,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortNumber => $composableBuilder(
    column: $table.sortNumber,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ServersTableOrderingComposer
    extends Composer<_$AppDatabase, $ServersTable> {
  $$ServersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get config => $composableBuilder(
    column: $table.config,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortNumber => $composableBuilder(
    column: $table.sortNumber,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ServersTableAnnotationComposer
    extends Composer<_$AppDatabase, $ServersTable> {
  $$ServersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get config =>
      $composableBuilder(column: $table.config, builder: (column) => column);

  GeneratedColumn<int> get sortNumber => $composableBuilder(
    column: $table.sortNumber,
    builder: (column) => column,
  );
}

class $$ServersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ServersTable,
          Server,
          $$ServersTableFilterComposer,
          $$ServersTableOrderingComposer,
          $$ServersTableAnnotationComposer,
          $$ServersTableCreateCompanionBuilder,
          $$ServersTableUpdateCompanionBuilder,
          (Server, BaseReferences<_$AppDatabase, $ServersTable, Server>),
          Server,
          PrefetchHooks Function()
        > {
  $$ServersTableTableManager(_$AppDatabase db, $ServersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ServersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ServersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ServersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String?> config = const Value.absent(),
                Value<int> sortNumber = const Value.absent(),
              }) => ServersCompanion(
                id: id,
                name: name,
                type: type,
                config: config,
                sortNumber: sortNumber,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required String type,
                Value<String?> config = const Value.absent(),
                required int sortNumber,
              }) => ServersCompanion.insert(
                id: id,
                name: name,
                type: type,
                config: config,
                sortNumber: sortNumber,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ServersTable, Server>(table),
                  BaseReferences<_$AppDatabase, $ServersTable, Server>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ServersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ServersTable,
      Server,
      $$ServersTableFilterComposer,
      $$ServersTableOrderingComposer,
      $$ServersTableAnnotationComposer,
      $$ServersTableCreateCompanionBuilder,
      $$ServersTableUpdateCompanionBuilder,
      (Server, BaseReferences<_$AppDatabase, $ServersTable, Server>),
      Server,
      PrefetchHooks Function()
    >;
typedef $$HighlightRulesTableCreateCompanionBuilder =
    HighlightRulesCompanion Function({
      Value<int> id,
      required String uuid,
      Value<String> name,
      Value<String> pattern,
      Value<bool> isRegex,
      Value<String?> scope,
      Value<bool> isEnabled,
      Value<String> style,
      Value<int> sortOrder,
      Value<int> timeoutMillisecond,
      Value<String?> group,
      Value<bool> applyToTitle,
      Value<bool> applyToBody,
    });
typedef $$HighlightRulesTableUpdateCompanionBuilder =
    HighlightRulesCompanion Function({
      Value<int> id,
      Value<String> uuid,
      Value<String> name,
      Value<String> pattern,
      Value<bool> isRegex,
      Value<String?> scope,
      Value<bool> isEnabled,
      Value<String> style,
      Value<int> sortOrder,
      Value<int> timeoutMillisecond,
      Value<String?> group,
      Value<bool> applyToTitle,
      Value<bool> applyToBody,
    });

class $$HighlightRulesTableFilterComposer
    extends Composer<_$AppDatabase, $HighlightRulesTable> {
  $$HighlightRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isRegex => $composableBuilder(
    column: $table.isRegex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get style => $composableBuilder(
    column: $table.style,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timeoutMillisecond => $composableBuilder(
    column: $table.timeoutMillisecond,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get applyToTitle => $composableBuilder(
    column: $table.applyToTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get applyToBody => $composableBuilder(
    column: $table.applyToBody,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HighlightRulesTableOrderingComposer
    extends Composer<_$AppDatabase, $HighlightRulesTable> {
  $$HighlightRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isRegex => $composableBuilder(
    column: $table.isRegex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get style => $composableBuilder(
    column: $table.style,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timeoutMillisecond => $composableBuilder(
    column: $table.timeoutMillisecond,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get applyToTitle => $composableBuilder(
    column: $table.applyToTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get applyToBody => $composableBuilder(
    column: $table.applyToBody,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HighlightRulesTableAnnotationComposer
    extends Composer<_$AppDatabase, $HighlightRulesTable> {
  $$HighlightRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get uuid =>
      $composableBuilder(column: $table.uuid, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get pattern =>
      $composableBuilder(column: $table.pattern, builder: (column) => column);

  GeneratedColumn<bool> get isRegex =>
      $composableBuilder(column: $table.isRegex, builder: (column) => column);

  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<bool> get isEnabled =>
      $composableBuilder(column: $table.isEnabled, builder: (column) => column);

  GeneratedColumn<String> get style =>
      $composableBuilder(column: $table.style, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get timeoutMillisecond => $composableBuilder(
    column: $table.timeoutMillisecond,
    builder: (column) => column,
  );

  GeneratedColumn<String> get group =>
      $composableBuilder(column: $table.group, builder: (column) => column);

  GeneratedColumn<bool> get applyToTitle => $composableBuilder(
    column: $table.applyToTitle,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get applyToBody => $composableBuilder(
    column: $table.applyToBody,
    builder: (column) => column,
  );
}

class $$HighlightRulesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HighlightRulesTable,
          HighlightRuleRow,
          $$HighlightRulesTableFilterComposer,
          $$HighlightRulesTableOrderingComposer,
          $$HighlightRulesTableAnnotationComposer,
          $$HighlightRulesTableCreateCompanionBuilder,
          $$HighlightRulesTableUpdateCompanionBuilder,
          (
            HighlightRuleRow,
            BaseReferences<
              _$AppDatabase,
              $HighlightRulesTable,
              HighlightRuleRow
            >,
          ),
          HighlightRuleRow,
          PrefetchHooks Function()
        > {
  $$HighlightRulesTableTableManager(
    _$AppDatabase db,
    $HighlightRulesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HighlightRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HighlightRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HighlightRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> uuid = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> pattern = const Value.absent(),
                Value<bool> isRegex = const Value.absent(),
                Value<String?> scope = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<String> style = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> timeoutMillisecond = const Value.absent(),
                Value<String?> group = const Value.absent(),
                Value<bool> applyToTitle = const Value.absent(),
                Value<bool> applyToBody = const Value.absent(),
              }) => HighlightRulesCompanion(
                id: id,
                uuid: uuid,
                name: name,
                pattern: pattern,
                isRegex: isRegex,
                scope: scope,
                isEnabled: isEnabled,
                style: style,
                sortOrder: sortOrder,
                timeoutMillisecond: timeoutMillisecond,
                group: group,
                applyToTitle: applyToTitle,
                applyToBody: applyToBody,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String uuid,
                Value<String> name = const Value.absent(),
                Value<String> pattern = const Value.absent(),
                Value<bool> isRegex = const Value.absent(),
                Value<String?> scope = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<String> style = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> timeoutMillisecond = const Value.absent(),
                Value<String?> group = const Value.absent(),
                Value<bool> applyToTitle = const Value.absent(),
                Value<bool> applyToBody = const Value.absent(),
              }) => HighlightRulesCompanion.insert(
                id: id,
                uuid: uuid,
                name: name,
                pattern: pattern,
                isRegex: isRegex,
                scope: scope,
                isEnabled: isEnabled,
                style: style,
                sortOrder: sortOrder,
                timeoutMillisecond: timeoutMillisecond,
                group: group,
                applyToTitle: applyToTitle,
                applyToBody: applyToBody,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HighlightRulesTable, HighlightRuleRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $HighlightRulesTable,
                    HighlightRuleRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$HighlightRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HighlightRulesTable,
      HighlightRuleRow,
      $$HighlightRulesTableFilterComposer,
      $$HighlightRulesTableOrderingComposer,
      $$HighlightRulesTableAnnotationComposer,
      $$HighlightRulesTableCreateCompanionBuilder,
      $$HighlightRulesTableUpdateCompanionBuilder,
      (
        HighlightRuleRow,
        BaseReferences<_$AppDatabase, $HighlightRulesTable, HighlightRuleRow>,
      ),
      HighlightRuleRow,
      PrefetchHooks Function()
    >;
typedef $$HighlightsTableCreateCompanionBuilder = HighlightsCompanion Function({
  Value<int> time,
  Value<String> bookUrl,
  Value<String> chapterUrl,
  Value<String> bookName,
  Value<String> bookAuthor,
  Value<int> chapterIndex,
  Value<int> chapterPos,
  Value<int> chapterPosEnd,
  Value<int> layoutTitleLength,
  Value<String> chapterName,
  Value<String> bookText,
  Value<String> style,
  Value<String> note,
});
typedef $$HighlightsTableUpdateCompanionBuilder = HighlightsCompanion Function({
  Value<int> time,
  Value<String> bookUrl,
  Value<String> chapterUrl,
  Value<String> bookName,
  Value<String> bookAuthor,
  Value<int> chapterIndex,
  Value<int> chapterPos,
  Value<int> chapterPosEnd,
  Value<int> layoutTitleLength,
  Value<String> chapterName,
  Value<String> bookText,
  Value<String> style,
  Value<String> note,
});

class $$HighlightsTableFilterComposer
    extends Composer<_$AppDatabase, $HighlightsTable> {
  $$HighlightsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterUrl => $composableBuilder(
    column: $table.chapterUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookName => $composableBuilder(
    column: $table.bookName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookAuthor => $composableBuilder(
    column: $table.bookAuthor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chapterIndex => $composableBuilder(
    column: $table.chapterIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chapterPos => $composableBuilder(
    column: $table.chapterPos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chapterPosEnd => $composableBuilder(
    column: $table.chapterPosEnd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get layoutTitleLength => $composableBuilder(
    column: $table.layoutTitleLength,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterName => $composableBuilder(
    column: $table.chapterName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookText => $composableBuilder(
    column: $table.bookText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get style => $composableBuilder(
    column: $table.style,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HighlightsTableOrderingComposer
    extends Composer<_$AppDatabase, $HighlightsTable> {
  $$HighlightsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterUrl => $composableBuilder(
    column: $table.chapterUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookName => $composableBuilder(
    column: $table.bookName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookAuthor => $composableBuilder(
    column: $table.bookAuthor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chapterIndex => $composableBuilder(
    column: $table.chapterIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chapterPos => $composableBuilder(
    column: $table.chapterPos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chapterPosEnd => $composableBuilder(
    column: $table.chapterPosEnd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get layoutTitleLength => $composableBuilder(
    column: $table.layoutTitleLength,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterName => $composableBuilder(
    column: $table.chapterName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookText => $composableBuilder(
    column: $table.bookText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get style => $composableBuilder(
    column: $table.style,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HighlightsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HighlightsTable> {
  $$HighlightsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get time =>
      $composableBuilder(column: $table.time, builder: (column) => column);

  GeneratedColumn<String> get bookUrl =>
      $composableBuilder(column: $table.bookUrl, builder: (column) => column);

  GeneratedColumn<String> get chapterUrl => $composableBuilder(
    column: $table.chapterUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookName =>
      $composableBuilder(column: $table.bookName, builder: (column) => column);

  GeneratedColumn<String> get bookAuthor => $composableBuilder(
    column: $table.bookAuthor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get chapterIndex => $composableBuilder(
    column: $table.chapterIndex,
    builder: (column) => column,
  );

  GeneratedColumn<int> get chapterPos => $composableBuilder(
    column: $table.chapterPos,
    builder: (column) => column,
  );

  GeneratedColumn<int> get chapterPosEnd => $composableBuilder(
    column: $table.chapterPosEnd,
    builder: (column) => column,
  );

  GeneratedColumn<int> get layoutTitleLength => $composableBuilder(
    column: $table.layoutTitleLength,
    builder: (column) => column,
  );

  GeneratedColumn<String> get chapterName => $composableBuilder(
    column: $table.chapterName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookText =>
      $composableBuilder(column: $table.bookText, builder: (column) => column);

  GeneratedColumn<String> get style =>
      $composableBuilder(column: $table.style, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$HighlightsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HighlightsTable,
          BookHighlightRow,
          $$HighlightsTableFilterComposer,
          $$HighlightsTableOrderingComposer,
          $$HighlightsTableAnnotationComposer,
          $$HighlightsTableCreateCompanionBuilder,
          $$HighlightsTableUpdateCompanionBuilder,
          (
            BookHighlightRow,
            BaseReferences<_$AppDatabase, $HighlightsTable, BookHighlightRow>,
          ),
          BookHighlightRow,
          PrefetchHooks Function()
        > {
  $$HighlightsTableTableManager(_$AppDatabase db, $HighlightsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HighlightsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HighlightsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HighlightsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> time = const Value.absent(),
                Value<String> bookUrl = const Value.absent(),
                Value<String> chapterUrl = const Value.absent(),
                Value<String> bookName = const Value.absent(),
                Value<String> bookAuthor = const Value.absent(),
                Value<int> chapterIndex = const Value.absent(),
                Value<int> chapterPos = const Value.absent(),
                Value<int> chapterPosEnd = const Value.absent(),
                Value<int> layoutTitleLength = const Value.absent(),
                Value<String> chapterName = const Value.absent(),
                Value<String> bookText = const Value.absent(),
                Value<String> style = const Value.absent(),
                Value<String> note = const Value.absent(),
              }) => HighlightsCompanion(
                time: time,
                bookUrl: bookUrl,
                chapterUrl: chapterUrl,
                bookName: bookName,
                bookAuthor: bookAuthor,
                chapterIndex: chapterIndex,
                chapterPos: chapterPos,
                chapterPosEnd: chapterPosEnd,
                layoutTitleLength: layoutTitleLength,
                chapterName: chapterName,
                bookText: bookText,
                style: style,
                note: note,
              ),
          createCompanionCallback:
              ({
                Value<int> time = const Value.absent(),
                Value<String> bookUrl = const Value.absent(),
                Value<String> chapterUrl = const Value.absent(),
                Value<String> bookName = const Value.absent(),
                Value<String> bookAuthor = const Value.absent(),
                Value<int> chapterIndex = const Value.absent(),
                Value<int> chapterPos = const Value.absent(),
                Value<int> chapterPosEnd = const Value.absent(),
                Value<int> layoutTitleLength = const Value.absent(),
                Value<String> chapterName = const Value.absent(),
                Value<String> bookText = const Value.absent(),
                Value<String> style = const Value.absent(),
                Value<String> note = const Value.absent(),
              }) => HighlightsCompanion.insert(
                time: time,
                bookUrl: bookUrl,
                chapterUrl: chapterUrl,
                bookName: bookName,
                bookAuthor: bookAuthor,
                chapterIndex: chapterIndex,
                chapterPos: chapterPos,
                chapterPosEnd: chapterPosEnd,
                layoutTitleLength: layoutTitleLength,
                chapterName: chapterName,
                bookText: bookText,
                style: style,
                note: note,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HighlightsTable, BookHighlightRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $HighlightsTable,
                    BookHighlightRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$HighlightsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HighlightsTable,
      BookHighlightRow,
      $$HighlightsTableFilterComposer,
      $$HighlightsTableOrderingComposer,
      $$HighlightsTableAnnotationComposer,
      $$HighlightsTableCreateCompanionBuilder,
      $$HighlightsTableUpdateCompanionBuilder,
      (
        BookHighlightRow,
        BaseReferences<_$AppDatabase, $HighlightsTable, BookHighlightRow>,
      ),
      BookHighlightRow,
      PrefetchHooks Function()
    >;
typedef $$AutoTaskRulesTableCreateCompanionBuilder =
    AutoTaskRulesCompanion Function({
      required String id,
      Value<String> name,
      Value<bool> enable,
      Value<String?> cron,
      Value<String?> loginUrl,
      Value<String?> loginUi,
      Value<String?> loginCheckJs,
      Value<String?> comment,
      Value<String> script,
      Value<String?> header,
      Value<String?> jsLib,
      Value<String?> concurrentRate,
      Value<bool> enabledCookieJar,
      Value<int> customOrder,
      Value<int> lastRunAt,
      Value<String?> lastResult,
      Value<String?> lastError,
      Value<String?> lastLog,
      Value<int> rowid,
    });
typedef $$AutoTaskRulesTableUpdateCompanionBuilder =
    AutoTaskRulesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<bool> enable,
      Value<String?> cron,
      Value<String?> loginUrl,
      Value<String?> loginUi,
      Value<String?> loginCheckJs,
      Value<String?> comment,
      Value<String> script,
      Value<String?> header,
      Value<String?> jsLib,
      Value<String?> concurrentRate,
      Value<bool> enabledCookieJar,
      Value<int> customOrder,
      Value<int> lastRunAt,
      Value<String?> lastResult,
      Value<String?> lastError,
      Value<String?> lastLog,
      Value<int> rowid,
    });

class $$AutoTaskRulesTableFilterComposer
    extends Composer<_$AppDatabase, $AutoTaskRulesTable> {
  $$AutoTaskRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enable => $composableBuilder(
    column: $table.enable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cron => $composableBuilder(
    column: $table.cron,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUi => $composableBuilder(
    column: $table.loginUi,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get script => $composableBuilder(
    column: $table.script,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastRunAt => $composableBuilder(
    column: $table.lastRunAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastResult => $composableBuilder(
    column: $table.lastResult,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastLog => $composableBuilder(
    column: $table.lastLog,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AutoTaskRulesTableOrderingComposer
    extends Composer<_$AppDatabase, $AutoTaskRulesTable> {
  $$AutoTaskRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enable => $composableBuilder(
    column: $table.enable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cron => $composableBuilder(
    column: $table.cron,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUi => $composableBuilder(
    column: $table.loginUi,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get script => $composableBuilder(
    column: $table.script,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastRunAt => $composableBuilder(
    column: $table.lastRunAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastResult => $composableBuilder(
    column: $table.lastResult,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastLog => $composableBuilder(
    column: $table.lastLog,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AutoTaskRulesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AutoTaskRulesTable> {
  $$AutoTaskRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<bool> get enable =>
      $composableBuilder(column: $table.enable, builder: (column) => column);

  GeneratedColumn<String> get cron =>
      $composableBuilder(column: $table.cron, builder: (column) => column);

  GeneratedColumn<String> get loginUrl =>
      $composableBuilder(column: $table.loginUrl, builder: (column) => column);

  GeneratedColumn<String> get loginUi =>
      $composableBuilder(column: $table.loginUi, builder: (column) => column);

  GeneratedColumn<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get comment =>
      $composableBuilder(column: $table.comment, builder: (column) => column);

  GeneratedColumn<String> get script =>
      $composableBuilder(column: $table.script, builder: (column) => column);

  GeneratedColumn<String> get header =>
      $composableBuilder(column: $table.header, builder: (column) => column);

  GeneratedColumn<String> get jsLib =>
      $composableBuilder(column: $table.jsLib, builder: (column) => column);

  GeneratedColumn<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => column,
  );

  GeneratedColumn<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastRunAt =>
      $composableBuilder(column: $table.lastRunAt, builder: (column) => column);

  GeneratedColumn<String> get lastResult => $composableBuilder(
    column: $table.lastResult,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<String> get lastLog =>
      $composableBuilder(column: $table.lastLog, builder: (column) => column);
}

class $$AutoTaskRulesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AutoTaskRulesTable,
          AutoTaskRuleRow,
          $$AutoTaskRulesTableFilterComposer,
          $$AutoTaskRulesTableOrderingComposer,
          $$AutoTaskRulesTableAnnotationComposer,
          $$AutoTaskRulesTableCreateCompanionBuilder,
          $$AutoTaskRulesTableUpdateCompanionBuilder,
          (
            AutoTaskRuleRow,
            BaseReferences<_$AppDatabase, $AutoTaskRulesTable, AutoTaskRuleRow>,
          ),
          AutoTaskRuleRow,
          PrefetchHooks Function()
        > {
  $$AutoTaskRulesTableTableManager(_$AppDatabase db, $AutoTaskRulesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AutoTaskRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AutoTaskRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AutoTaskRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<bool> enable = const Value.absent(),
                Value<String?> cron = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> loginUi = const Value.absent(),
                Value<String?> loginCheckJs = const Value.absent(),
                Value<String?> comment = const Value.absent(),
                Value<String> script = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<bool> enabledCookieJar = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<int> lastRunAt = const Value.absent(),
                Value<String?> lastResult = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<String?> lastLog = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AutoTaskRulesCompanion(
                id: id,
                name: name,
                enable: enable,
                cron: cron,
                loginUrl: loginUrl,
                loginUi: loginUi,
                loginCheckJs: loginCheckJs,
                comment: comment,
                script: script,
                header: header,
                jsLib: jsLib,
                concurrentRate: concurrentRate,
                enabledCookieJar: enabledCookieJar,
                customOrder: customOrder,
                lastRunAt: lastRunAt,
                lastResult: lastResult,
                lastError: lastError,
                lastLog: lastLog,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> name = const Value.absent(),
                Value<bool> enable = const Value.absent(),
                Value<String?> cron = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> loginUi = const Value.absent(),
                Value<String?> loginCheckJs = const Value.absent(),
                Value<String?> comment = const Value.absent(),
                Value<String> script = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<bool> enabledCookieJar = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<int> lastRunAt = const Value.absent(),
                Value<String?> lastResult = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<String?> lastLog = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AutoTaskRulesCompanion.insert(
                id: id,
                name: name,
                enable: enable,
                cron: cron,
                loginUrl: loginUrl,
                loginUi: loginUi,
                loginCheckJs: loginCheckJs,
                comment: comment,
                script: script,
                header: header,
                jsLib: jsLib,
                concurrentRate: concurrentRate,
                enabledCookieJar: enabledCookieJar,
                customOrder: customOrder,
                lastRunAt: lastRunAt,
                lastResult: lastResult,
                lastError: lastError,
                lastLog: lastLog,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AutoTaskRulesTable, AutoTaskRuleRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AutoTaskRulesTable,
                    AutoTaskRuleRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AutoTaskRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AutoTaskRulesTable,
      AutoTaskRuleRow,
      $$AutoTaskRulesTableFilterComposer,
      $$AutoTaskRulesTableOrderingComposer,
      $$AutoTaskRulesTableAnnotationComposer,
      $$AutoTaskRulesTableCreateCompanionBuilder,
      $$AutoTaskRulesTableUpdateCompanionBuilder,
      (
        AutoTaskRuleRow,
        BaseReferences<_$AppDatabase, $AutoTaskRulesTable, AutoTaskRuleRow>,
      ),
      AutoTaskRuleRow,
      PrefetchHooks Function()
    >;
typedef $$BookMemosTableCreateCompanionBuilder = BookMemosCompanion Function({
  required String bookUrl,
  Value<String> content,
  required int updatedAt,
  Value<int> rowid,
});
typedef $$BookMemosTableUpdateCompanionBuilder = BookMemosCompanion Function({
  Value<String> bookUrl,
  Value<String> content,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$BookMemosTableFilterComposer
    extends Composer<_$AppDatabase, $BookMemosTable> {
  $$BookMemosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookMemosTableOrderingComposer
    extends Composer<_$AppDatabase, $BookMemosTable> {
  $$BookMemosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookMemosTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookMemosTable> {
  $$BookMemosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get bookUrl =>
      $composableBuilder(column: $table.bookUrl, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$BookMemosTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookMemosTable,
          BookMemoRow,
          $$BookMemosTableFilterComposer,
          $$BookMemosTableOrderingComposer,
          $$BookMemosTableAnnotationComposer,
          $$BookMemosTableCreateCompanionBuilder,
          $$BookMemosTableUpdateCompanionBuilder,
          (
            BookMemoRow,
            BaseReferences<_$AppDatabase, $BookMemosTable, BookMemoRow>,
          ),
          BookMemoRow,
          PrefetchHooks Function()
        > {
  $$BookMemosTableTableManager(_$AppDatabase db, $BookMemosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookMemosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookMemosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookMemosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> bookUrl = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookMemosCompanion(
                bookUrl: bookUrl,
                content: content,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bookUrl,
                Value<String> content = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => BookMemosCompanion.insert(
                bookUrl: bookUrl,
                content: content,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BookMemosTable, BookMemoRow>(table),
                  BaseReferences<_$AppDatabase, $BookMemosTable, BookMemoRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BookMemosTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookMemosTable,
      BookMemoRow,
      $$BookMemosTableFilterComposer,
      $$BookMemosTableOrderingComposer,
      $$BookMemosTableAnnotationComposer,
      $$BookMemosTableCreateCompanionBuilder,
      $$BookMemosTableUpdateCompanionBuilder,
      (
        BookMemoRow,
        BaseReferences<_$AppDatabase, $BookMemosTable, BookMemoRow>,
      ),
      BookMemoRow,
      PrefetchHooks Function()
    >;
typedef $$BookSourceCheckStatesTableCreateCompanionBuilder =
    BookSourceCheckStatesCompanion Function({
      required String bookSourceUrl,
      Value<String> revision,
      Value<String> sourceRevision,
      Value<String> status,
      Value<int> checkedAt,
      Value<String> detail,
      Value<int> rowid,
    });
typedef $$BookSourceCheckStatesTableUpdateCompanionBuilder =
    BookSourceCheckStatesCompanion Function({
      Value<String> bookSourceUrl,
      Value<String> revision,
      Value<String> sourceRevision,
      Value<String> status,
      Value<int> checkedAt,
      Value<String> detail,
      Value<int> rowid,
    });

class $$BookSourceCheckStatesTableFilterComposer
    extends Composer<_$AppDatabase, $BookSourceCheckStatesTable> {
  $$BookSourceCheckStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get bookSourceUrl => $composableBuilder(
    column: $table.bookSourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceRevision => $composableBuilder(
    column: $table.sourceRevision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get checkedAt => $composableBuilder(
    column: $table.checkedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get detail => $composableBuilder(
    column: $table.detail,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookSourceCheckStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $BookSourceCheckStatesTable> {
  $$BookSourceCheckStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get bookSourceUrl => $composableBuilder(
    column: $table.bookSourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceRevision => $composableBuilder(
    column: $table.sourceRevision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get checkedAt => $composableBuilder(
    column: $table.checkedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get detail => $composableBuilder(
    column: $table.detail,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookSourceCheckStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookSourceCheckStatesTable> {
  $$BookSourceCheckStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get bookSourceUrl => $composableBuilder(
    column: $table.bookSourceUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  GeneratedColumn<String> get sourceRevision => $composableBuilder(
    column: $table.sourceRevision,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get checkedAt =>
      $composableBuilder(column: $table.checkedAt, builder: (column) => column);

  GeneratedColumn<String> get detail =>
      $composableBuilder(column: $table.detail, builder: (column) => column);
}

class $$BookSourceCheckStatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookSourceCheckStatesTable,
          BookSourceCheckState,
          $$BookSourceCheckStatesTableFilterComposer,
          $$BookSourceCheckStatesTableOrderingComposer,
          $$BookSourceCheckStatesTableAnnotationComposer,
          $$BookSourceCheckStatesTableCreateCompanionBuilder,
          $$BookSourceCheckStatesTableUpdateCompanionBuilder,
          (
            BookSourceCheckState,
            BaseReferences<
              _$AppDatabase,
              $BookSourceCheckStatesTable,
              BookSourceCheckState
            >,
          ),
          BookSourceCheckState,
          PrefetchHooks Function()
        > {
  $$BookSourceCheckStatesTableTableManager(
    _$AppDatabase db,
    $BookSourceCheckStatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookSourceCheckStatesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$BookSourceCheckStatesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$BookSourceCheckStatesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> bookSourceUrl = const Value.absent(),
                Value<String> revision = const Value.absent(),
                Value<String> sourceRevision = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> checkedAt = const Value.absent(),
                Value<String> detail = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookSourceCheckStatesCompanion(
                bookSourceUrl: bookSourceUrl,
                revision: revision,
                sourceRevision: sourceRevision,
                status: status,
                checkedAt: checkedAt,
                detail: detail,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bookSourceUrl,
                Value<String> revision = const Value.absent(),
                Value<String> sourceRevision = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> checkedAt = const Value.absent(),
                Value<String> detail = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookSourceCheckStatesCompanion.insert(
                bookSourceUrl: bookSourceUrl,
                revision: revision,
                sourceRevision: sourceRevision,
                status: status,
                checkedAt: checkedAt,
                detail: detail,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $BookSourceCheckStatesTable,
                    BookSourceCheckState
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $BookSourceCheckStatesTable,
                    BookSourceCheckState
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BookSourceCheckStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookSourceCheckStatesTable,
      BookSourceCheckState,
      $$BookSourceCheckStatesTableFilterComposer,
      $$BookSourceCheckStatesTableOrderingComposer,
      $$BookSourceCheckStatesTableAnnotationComposer,
      $$BookSourceCheckStatesTableCreateCompanionBuilder,
      $$BookSourceCheckStatesTableUpdateCompanionBuilder,
      (
        BookSourceCheckState,
        BaseReferences<
          _$AppDatabase,
          $BookSourceCheckStatesTable,
          BookSourceCheckState
        >,
      ),
      BookSourceCheckState,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$BooksTableTableManager get books =>
      $$BooksTableTableManager(_db, _db.books);
  $$BookGroupsTableTableManager get bookGroups =>
      $$BookGroupsTableTableManager(_db, _db.bookGroups);
  $$BookSourcesTableTableManager get bookSources =>
      $$BookSourcesTableTableManager(_db, _db.bookSources);
  $$ChaptersTableTableManager get chapters =>
      $$ChaptersTableTableManager(_db, _db.chapters);
  $$ReplaceRulesTableTableManager get replaceRules =>
      $$ReplaceRulesTableTableManager(_db, _db.replaceRules);
  $$SearchBooksTableTableManager get searchBooks =>
      $$SearchBooksTableTableManager(_db, _db.searchBooks);
  $$SearchKeywordsTableTableManager get searchKeywords =>
      $$SearchKeywordsTableTableManager(_db, _db.searchKeywords);
  $$CookiesTableTableManager get cookies =>
      $$CookiesTableTableManager(_db, _db.cookies);
  $$RssSourcesTableTableManager get rssSources =>
      $$RssSourcesTableTableManager(_db, _db.rssSources);
  $$BookmarksTableTableManager get bookmarks =>
      $$BookmarksTableTableManager(_db, _db.bookmarks);
  $$RssArticlesTableTableManager get rssArticles =>
      $$RssArticlesTableTableManager(_db, _db.rssArticles);
  $$RssReadRecordsTableTableManager get rssReadRecords =>
      $$RssReadRecordsTableTableManager(_db, _db.rssReadRecords);
  $$RssStarsTableTableManager get rssStars =>
      $$RssStarsTableTableManager(_db, _db.rssStars);
  $$TxtTocRulesTableTableManager get txtTocRules =>
      $$TxtTocRulesTableTableManager(_db, _db.txtTocRules);
  $$ReadRecordsTableTableManager get readRecords =>
      $$ReadRecordsTableTableManager(_db, _db.readRecords);
  $$HttpTTSTableTableManager get httpTTS =>
      $$HttpTTSTableTableManager(_db, _db.httpTTS);
  $$CachesTableTableManager get caches =>
      $$CachesTableTableManager(_db, _db.caches);
  $$RuleSubsTableTableManager get ruleSubs =>
      $$RuleSubsTableTableManager(_db, _db.ruleSubs);
  $$DictRulesTableTableManager get dictRules =>
      $$DictRulesTableTableManager(_db, _db.dictRules);
  $$KeyboardAssistsTableTableManager get keyboardAssists =>
      $$KeyboardAssistsTableTableManager(_db, _db.keyboardAssists);
  $$ServersTableTableManager get servers =>
      $$ServersTableTableManager(_db, _db.servers);
  $$HighlightRulesTableTableManager get highlightRules =>
      $$HighlightRulesTableTableManager(_db, _db.highlightRules);
  $$HighlightsTableTableManager get highlights =>
      $$HighlightsTableTableManager(_db, _db.highlights);
  $$AutoTaskRulesTableTableManager get autoTaskRules =>
      $$AutoTaskRulesTableTableManager(_db, _db.autoTaskRules);
  $$BookMemosTableTableManager get bookMemos =>
      $$BookMemosTableTableManager(_db, _db.bookMemos);
  $$BookSourceCheckStatesTableTableManager get bookSourceCheckStates =>
      $$BookSourceCheckStatesTableTableManager(_db, _db.bookSourceCheckStates);
}
