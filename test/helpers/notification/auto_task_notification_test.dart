import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('自动任务通知使用独立渠道与一次性通知配置', () {
    final helper = File('lib/helpers/notification/auto_task_notification.dart')
        .readAsStringSync();
    expect(helper.contains('NotificationId.autoTask'), isTrue);
    expect(helper.contains('AppConst.channelIdAutoTask'), isTrue);
    expect(helper.contains('autoCancel: true'), isTrue);
    expect(helper.contains('presentAlert: true'), isTrue);
    expect(helper.contains('presentSound: true'), isTrue);
    expect(helper.contains('CheckSourceNotification.showOneShot('), isTrue);
    expect(helper.contains('requestPermission()'), isTrue);

    final runner = File('lib/services/auto_task_runner.dart')
        .readAsStringSync();
    expect(runner.contains('await AutoTaskNotification.show('), isTrue);
    expect(runner.contains('Notification skipped'), isFalse);

    final main = File('lib/main.dart').readAsStringSync();
    expect(main.contains('AppConst.channelIdAutoTask'), isTrue);

    final myPage = File('lib/ui/main/my/my_page.dart').readAsStringSync();
    expect(myPage.contains('AutoTaskNotification.requestPermission()'), isTrue);
  });
}
