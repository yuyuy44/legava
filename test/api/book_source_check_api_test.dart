import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 书源模块审查批次B：校验状态 API 字段、sourceRevision 语义、全屏编辑入口
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('校验状态 API 返回完整字段（checkedAt/detail/sourceRevision）', () {
    final src = read('lib/api/controller/book_source_check_controller.dart');
    final start = src.indexOf('Future<Map<String, dynamic>> _buildStateMap(');
    expect(start, greaterThan(0));
    final body = src.substring(start, start + 1600);
    for (final field in [
      "'bookSourceUrl'",
      "'status'",
      "'respondTime'",
      "'checkedAt'",
      "'detail'",
      "'sourceRevision'",
    ]) {
      expect(body.contains(field), isTrue, reason: field);
    }
    // states() / sources() 都走 _buildStateMap
    expect(
      '_buildStateMap(source.bookSourceUrl, status, source.respondTime)'
          .allMatches(src)
          .length,
      2,
    );
  });

  test('start() 的 sourceRevisions 返回内容指纹而非时间戳', () {
    final src = read('lib/api/controller/book_source_check_controller.dart');
    final start = src.indexOf("'sourceRevisions':");
    final body = src.substring(start, start + 300);
    expect(body.contains('CheckSourceService.checkContentOf('), isTrue);
    expect(body.contains('part.lastUpdateTime'), isFalse);
  });

  test('BookSourcePart 具备上游 7 个校验字段且 DAO JOIN 查询', () {
    final entity = read('lib/data/entities/book_source_part.dart');
    for (final field in [
      'eventListener',
      'bookSourceType',
      'checkStatus',
      'checkRevision',
      'sourceRevision',
      'checkedAt',
      'checkDetail',
    ]) {
      expect(entity.contains(field), isTrue, reason: field);
    }
    final dao = read('lib/data/dao/book_source_dao.dart');
    expect(
      dao.contains('LEFT JOIN book_source_check_states'),
      isTrue,
    );
    expect(dao.contains('COALESCE(c.status'), isTrue);
  });

  test('CheckSourceService 写 cache 同时镜像写状态表', () {
    final src = read('lib/services/check_source_service.dart');
    expect(src.contains('driftDb.bookSourceCheckStates'), isTrue);
    expect(src.contains('BookSourceCheckStatesCompanion.insert'), isTrue);
    expect(src.contains('InsertMode.insertOrReplace'), isTrue);
  });

  test('书源编辑页有全屏编辑入口与提示', () {
    final activity = read(
      'lib/ui/book/source/edit/book_source_edit_activity.dart',
    );
    expect(activity.contains("case 'fullscreen_edit':"), isTrue);
    expect(activity.contains("Icons.edit_note"), isTrue);
    expect(activity.contains('please_focus_cursor_on_textbox'), isTrue);
    expect(activity.contains('openFullScreenEditor(key)'), isTrue);

    final adapter = read(
      'lib/ui/book/source/edit/book_source_edit_adapter.dart',
    );
    expect(adapter.contains('Future<void> openFullScreenEditor('), isTrue);
  });

  test('换源相对字数过滤缺参考值时 toast 一次', () {
    final src = read('lib/ui/book/changesource/change_source_view_model.dart');
    expect(src.contains('_relativeFilterWarningShown'), isTrue);
    final idx = src.indexOf('filterMode == ChangeSourceFilterMode.relative');
    final body = src.substring(idx, idx + 500);
    expect(body.contains('change_source_relative_word_count_unavailable'), isTrue);
  });
}
