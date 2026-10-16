// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auto_task_dao.dart';

// ignore_for_file: type=lint
mixin _$AutoTaskDaoMixin on DatabaseAccessor<AppDatabase> {
  $AutoTaskRulesTable get autoTaskRules => attachedDatabase.autoTaskRules;
  AutoTaskDaoManager get managers => AutoTaskDaoManager(this);
}

class AutoTaskDaoManager {
  final _$AutoTaskDaoMixin _db;
  AutoTaskDaoManager(this._db);
  $$AutoTaskRulesTableTableManager get autoTaskRules =>
      $$AutoTaskRulesTableTableManager(_db.attachedDatabase, _db.autoTaskRules);
}
