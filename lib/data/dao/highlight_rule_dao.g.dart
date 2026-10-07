// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'highlight_rule_dao.dart';

// ignore_for_file: type=lint
mixin _$HighlightRuleDaoMixin on DatabaseAccessor<AppDatabase> {
  $HighlightRulesTable get highlightRules => attachedDatabase.highlightRules;
  HighlightRuleDaoManager get managers => HighlightRuleDaoManager(this);
}

class HighlightRuleDaoManager {
  final _$HighlightRuleDaoMixin _db;
  HighlightRuleDaoManager(this._db);
  $$HighlightRulesTableTableManager get highlightRules =>
      $$HighlightRulesTableTableManager(
        _db.attachedDatabase,
        _db.highlightRules,
      );
}
