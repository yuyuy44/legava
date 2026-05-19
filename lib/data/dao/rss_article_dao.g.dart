// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_article_dao.dart';

// ignore_for_file: type=lint
mixin _$RssArticleDaoMixin on DatabaseAccessor<AppDatabase> {
  $RssArticlesTable get rssArticles => attachedDatabase.rssArticles;
  $RssReadRecordsTable get rssReadRecords => attachedDatabase.rssReadRecords;
  RssArticleDaoManager get managers => RssArticleDaoManager(this);
}

class RssArticleDaoManager {
  final _$RssArticleDaoMixin _db;
  RssArticleDaoManager(this._db);
  $$RssArticlesTableTableManager get rssArticles =>
      $$RssArticlesTableTableManager(_db.attachedDatabase, _db.rssArticles);
  $$RssReadRecordsTableTableManager get rssReadRecords =>
      $$RssReadRecordsTableTableManager(
        _db.attachedDatabase,
        _db.rssReadRecords,
      );
}
