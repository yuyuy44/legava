// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_star_dao.dart';

// ignore_for_file: type=lint
mixin _$RssStarDaoMixin on DatabaseAccessor<AppDatabase> {
  $RssStarsTable get rssStars => attachedDatabase.rssStars;
  RssStarDaoManager get managers => RssStarDaoManager(this);
}

class RssStarDaoManager {
  final _$RssStarDaoMixin _db;
  RssStarDaoManager(this._db);
  $$RssStarsTableTableManager get rssStars =>
      $$RssStarsTableTableManager(_db.attachedDatabase, _db.rssStars);
}
