import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P1-A 五项对齐护栏：定时任务 4 字段、导入类型识别、cURL 写回、
/// 规则订阅 3 字段、字体导入。
void main() {
  test('定时任务编辑页保存全部 8 个上游字段', () {
    final src = File('lib/ui/auto_task/auto_task_edit_page.dart')
        .readAsStringSync();
    // 字段映射已抽到 _buildDraftRule（保存/复制共用）
    final save = src.substring(src.indexOf('AutoTaskRule _buildDraftRule()'));
    for (final field in [
      'header:',
      'jsLib:',
      'concurrentRate:',
      'enabledCookieJar:',
      'loginUrl:',
      'loginUi:',
      'loginCheckJs:',
      'script:',
    ]) {
      expect(save.contains(field), isTrue, reason: '_save 缺少 $field');
    }
  });

  test('关联导入识别上游 10 种类型', () {
    final src = File('lib/ui/association/base_association_view_model.dart')
        .readAsStringSync();
    // 类型判定已提取到 helper，与接收窗口共用同一份规则
    final helper = File('lib/ui/association/association_import_helper.dart')
        .readAsStringSync();
    final detect = helper.substring(helper.indexOf('static String? detectType'));
    // 上游 jsonImportType 的返回值（3 个新增 + 批注规则的精细判定）
    for (final type in [
      'highlightRule',
      'bookSource',
      'rssSource',
      'replaceRule',
      'theme',
      'dictRule',
      'txtRule',
      'autoTask',
      'httpTTS',
      'bookshelf',
    ]) {
      expect(detect.contains("'$type'"), isTrue, reason: '缺 $type 识别');
    }
    expect(detect.contains("map.containsKey('cron')"), isTrue);
    expect(detect.contains("map.containsKey('author')"), isTrue);
    // 新增类型必须接通对话框消费方，不能只识别不处理
    final ui = File('lib/ui/association/file_association_activity.dart')
        .readAsStringSync();
    expect(ui.contains("case 'highlightRule':"), isTrue);
    expect(ui.contains("case 'autoTask':"), isTrue);
  });

  test('cURL 转换结果写回 CodeView', () {
    final src = File('lib/ui/code/code_edit_page.dart').readAsStringSync();
    final m = src.substring(
      src.indexOf('Future<void> _openCurlConverter()'),
      src.indexOf(
        '@override',
        src.indexOf('Future<void> _openCurlConverter()'),
      ),
    );
    expect(
      m.contains('_codeViewKey.currentState?.setTextHighlighted(inserted)'),
      isTrue,
      reason: 'cURL 结果未写回编辑器',
    );
  });

  test('规则订阅编辑含自动更新三字段与联动', () {
    final src = File('lib/ui/rss/subscription/rule_sub_activity.dart')
        .readAsStringSync();
    for (final key in ['autoUpdate', 'silentUpdate', 'updateInterval']) {
      expect(src.contains("'$key':"), isTrue, reason: 'result 缺 $key');
      expect(src.contains('newRuleSub.$key ='), isTrue, reason: '未赋值 $key');
    }
    expect(src.contains('StatefulBuilder('), isTrue); // 开关联动需重建
  });

  test('字体选择页有导入入口与唯一命名', () {
    final src = File('lib/ui/font/font_select_dialog.dart').readAsStringSync();
    expect(src.contains('Future<void> _importFont()'), isTrue);
    expect(src.contains("XTypeGroup(label: 'Fonts'"), isTrue);
    expect(src.contains(".part'"), isTrue); // 临时文件写入
    expect(src.contains('Icon(Icons.add_to_photos)'), isTrue);
  });
}
