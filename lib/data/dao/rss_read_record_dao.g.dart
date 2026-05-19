// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_read_record_dao.dart';

// ignore_for_file: type=lint
mixin _$RssReadRecordDaoMixin on DatabaseAccessor<AppDatabase> {
  $RssReadRecordsTable get rssReadRecords => attachedDatabase.rssReadRecords;
  RssReadRecordDaoManager get managers => RssReadRecordDaoManager(this);
}

class RssReadRecordDaoManager {
  final _$RssReadRecordDaoMixin _db;
  RssReadRecordDaoManager(this._db);
  $$RssReadRecordsTableTableManager get rssReadRecords =>
      $$RssReadRecordsTableTableManager(
        _db.attachedDatabase,
        _db.rssReadRecords,
      );
}
