import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('高频删除确认在 iOS 走 CupertinoAlertDialog', () {
    final helper = File('lib/ui/widget/dialog/adaptive_dialog.dart')
        .readAsStringSync();
    expect(helper.contains('CupertinoAlertDialog('), isTrue);
    expect(helper.contains('isDestructiveAction: destructive'), isTrue);
    expect(
      helper.contains('defaultTargetPlatform == TargetPlatform.iOS'),
      isTrue,
    );
    expect(helper.contains('AppToast.constrainedMessage(message)'), isTrue);

    for (final f in [
      'lib/ui/file/file_manage_activity.dart',
      'lib/ui/rss/source/manage/rss_source_activity_parts.dart',
      'lib/ui/book/source/manage/book_source_activity_parts.dart',
    ]) {
      expect(
        File(f).readAsStringSync().contains('showAdaptiveConfirm('),
        isTrue,
        reason: f,
      );
    }
  });
}
