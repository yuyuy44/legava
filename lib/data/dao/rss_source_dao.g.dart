// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_source_dao.dart';

// ignore_for_file: type=lint
mixin _$RssSourceDaoMixin on DatabaseAccessor<AppDatabase> {
  $RssSourcesTable get rssSources => attachedDatabase.rssSources;
  RssSourceDaoManager get managers => RssSourceDaoManager(this);
}

class RssSourceDaoManager {
  final _$RssSourceDaoMixin _db;
  RssSourceDaoManager(this._db);
  $$RssSourcesTableTableManager get rssSources =>
      $$RssSourcesTableTableManager(_db.attachedDatabase, _db.rssSources);
}
