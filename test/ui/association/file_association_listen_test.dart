import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/association/file_association_activity.dart';

import '../../test_helper.dart';

void main() {
  setUp(setUpTestEnv);
  tearDown(tearDownTestEnv);

  testWidgets('文件关联页挂载不触发 Riverpod 断言', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: FileAssociationActivity(
            filePath: '${Directory.systemTemp.path}/legava_no_such_file.json',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('导入对话框直接同步分发，不依赖 Riverpod 监听器', () {
    final src = File('lib/ui/association/file_association_activity.dart')
        .readAsStringSync();
    final initStart = src.indexOf('void initState()');
    final initEnd = src.indexOf('Widget build(BuildContext context)');
    final initBlock = src.substring(initStart, initEnd);
    expect(initBlock.contains('ref.listen('), isFalse);
    expect(initBlock.contains('addPostFrameCallback'), isTrue);
    expect(src.contains('ref.listen('), isFalse);
    expect(src.contains('_showImportDialog(entry.key, entry.value)'), isTrue);
    expect(src.contains('未识别的导入类型'), isTrue);
  });
}
