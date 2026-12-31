import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/association/file_association_activity.dart';

import '../../test_helper.dart';

void main() {
  setUp(setUpTestEnv);
  tearDown(tearDownTestEnv);

  testWidgets('文件关联页挂载不触发 Riverpod ref.listen 断言', (tester) async {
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

  test('ref.listen 位于 build 内而非 initState', () {
    final src = File('lib/ui/association/file_association_activity.dart')
        .readAsStringSync();
    final initStart = src.indexOf('void initState()');
    final initEnd = src.indexOf('Widget build(BuildContext context)');
    final initBlock = src.substring(initStart, initEnd);
    expect(initBlock.contains('ref.listen('), isFalse);
    expect(initBlock.contains('addPostFrameCallback'), isTrue);
    final buildStart = initEnd;
    final buildEnd = src.indexOf('Widget _buildFunctionButtons', buildStart);
    final buildBlock = buildEnd > buildStart
        ? src.substring(buildStart, buildEnd)
        : src.substring(buildStart);
    expect(buildBlock.contains('ref.listen('), isTrue);
  });
}
