// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'keyboard_assists_dao.dart';

// ignore_for_file: type=lint
mixin _$KeyboardAssistsDaoMixin on DatabaseAccessor<AppDatabase> {
  $KeyboardAssistsTable get keyboardAssists => attachedDatabase.keyboardAssists;
  KeyboardAssistsDaoManager get managers => KeyboardAssistsDaoManager(this);
}

class KeyboardAssistsDaoManager {
  final _$KeyboardAssistsDaoMixin _db;
  KeyboardAssistsDaoManager(this._db);
  $$KeyboardAssistsTableTableManager get keyboardAssists =>
      $$KeyboardAssistsTableTableManager(
        _db.attachedDatabase,
        _db.keyboardAssists,
      );
}
