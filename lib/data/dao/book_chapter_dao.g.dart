// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_chapter_dao.dart';

// ignore_for_file: type=lint
mixin _$BookChapterDaoMixin on DatabaseAccessor<AppDatabase> {
  $ChaptersTable get chapters => attachedDatabase.chapters;
  BookChapterDaoManager get managers => BookChapterDaoManager(this);
}

class BookChapterDaoManager {
  final _$BookChapterDaoMixin _db;
  BookChapterDaoManager(this._db);
  $$ChaptersTableTableManager get chapters =>
      $$ChaptersTableTableManager(_db.attachedDatabase, _db.chapters);
}
