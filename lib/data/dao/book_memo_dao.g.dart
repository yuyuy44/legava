// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_memo_dao.dart';

// ignore_for_file: type=lint
mixin _$BookMemoDaoMixin on DatabaseAccessor<AppDatabase> {
  $BookMemosTable get bookMemos => attachedDatabase.bookMemos;
  BookMemoDaoManager get managers => BookMemoDaoManager(this);
}

class BookMemoDaoManager {
  final _$BookMemoDaoMixin _db;
  BookMemoDaoManager(this._db);
  $$BookMemosTableTableManager get bookMemos =>
      $$BookMemosTableTableManager(_db.attachedDatabase, _db.bookMemos);
}
