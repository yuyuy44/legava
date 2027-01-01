import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/system_utils.dart';

void main() {
  test('iOS BGTaskScheduler 标识在 Info.plist 与 AppDelegate 一致', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    final swift = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(plist.contains('<string>processing</string>'), isTrue);
    expect(plist.contains('<string>fetch</string>'), isTrue);
    expect(plist.contains('BGTaskSchedulerPermittedIdentifiers'), isTrue);
    expect(plist.contains('xy.legava.reader.autotask'), isTrue);
    expect(swift.contains('xy.legava.reader.autotask'), isTrue);
    expect(swift.contains('BGTaskScheduler.shared.register'), isTrue);
    expect(swift.contains('BGTaskScheduler.shared.submit'), isTrue);
    expect(swift.contains('applicationDidEnterBackground'), isTrue);
  });

  test('Dart 调度器与原生后台通道一致', () {
    final src = File('lib/services/auto_task_scheduler.dart')
        .readAsStringSync();
    expect(src.contains("'legava/background_auto_task'"), isTrue);
    expect(src.contains("call.method == 'runDueAutoTasks'"), isTrue);
    expect(
      src.contains("invokeMethod<bool>('schedule', delaySeconds)"),
      isTrue,
    );
    expect(src.contains("invokeMethod<bool>('cancel')"), isTrue);
    final swift = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(swift.contains('name: "legava/background_auto_task"'), isTrue);
    expect(swift.contains('invokeMethod("runDueAutoTasks"'), isTrue);
  });

  test('iPad 平板优化双栏策略与主页接线', () {
    expect(SystemUtils.isTwoPane(true, 1024, 768), isTrue);
    expect(SystemUtils.isTwoPane(false, 1024, 768), isFalse);
    final main = File('lib/ui/main/main_activity.dart').readAsStringSync();
    expect(main.contains('_buildTwoPaneBody('), isTrue);
    expect(main.contains('NavigationRail('), isTrue);
    expect(main.contains('onHorizontalDragUpdate'), isTrue);
  });
}
