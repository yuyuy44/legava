import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/app_paths.dart';
import 'package:legava/utils/log_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 「记录日志」开关与磁盘副作用（对应原项目 LogUtils.createFileHandler）
///
/// 上游 java.util.logging.FileHandler 即使 `level = OFF` 也会创建空的
/// appLog-*.txt，只是写不进内容；上游放在 externalCacheDir/logs（用户不可见）。
/// 本端日志在「我的 - 文件管理」可见，因此有意偏离上游：开关关闭时
/// 既不建目录也不建文件，打开时才建；关闭时清掉本次会话的空壳。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late String logDirPath;

  List<File> sessionLogs() {
    final dir = Directory(logDirPath);
    if (!dir.existsSync()) return <File>[];
    return dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.split(Platform.pathSeparator).last.startsWith('appLog-'))
        .toList();
  }

  /// 确定性地等所有已派发的异步日志任务落地。
  ///
  /// 以前靠 60ms 延时，全量测试负载高时任务会拖到下一个用例，
  /// 读到被 reset 的静态状态而 flaky；现在改为排空任务表。
  Future<void> settle() => LogUtils.flushForTest();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
    tempRoot = await Directory.systemTemp.createTemp('log_utils_test_');
    logDirPath = '${tempRoot.path}${Platform.pathSeparator}log';
    AppPaths.setRootForTest(tempRoot.path);
    LogUtils.resetForTest();
  });

  tearDown(() async {
    // 先排空，保证没有任务还握着本用例的临时目录句柄
    await LogUtils.flushForTest();
    LogUtils.resetForTest();
    AppPaths.setRootForTest(null);
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('默认关闭记录日志：启动不创建 log 目录，也不产生空文件', () async {
    expect(AppConfig.instance.recordLog, isFalse);

    await LogUtils.init();
    await settle();

    expect(Directory(logDirPath).existsSync(), isFalse);
    expect(sessionLogs(), isEmpty);
  });

  test('开启记录日志后才建文件，日志内容真正落盘', () async {
    AppConfig.instance.recordLog = true;

    await LogUtils.init();
    expect(sessionLogs().length, 1);

    LogUtils.d('hello-file-log');
    await settle();

    final content = await sessionLogs().single.readAsString();
    expect(content, contains('hello-file-log'));
  });

  test('运行中打开/关闭开关：打开补建文件，关闭删掉未写入的空壳', () async {
    await LogUtils.init();
    expect(sessionLogs(), isEmpty);

    AppConfig.instance.recordLog = true;
    await LogUtils.upLevel();
    expect(sessionLogs().length, 1);

    AppConfig.instance.recordLog = false;
    await LogUtils.upLevel();
    expect(sessionLogs(), isEmpty);
  });

  test('关闭时保留已有内容的历史日志，只清空壳', () async {
    AppConfig.instance.recordLog = true;
    await LogUtils.init();
    LogUtils.d('keep-me');
    await settle();

    AppConfig.instance.recordLog = false;
    await LogUtils.upLevel();

    final files = sessionLogs();
    expect(files.length, 1);
    expect(await files.single.readAsString(), contains('keep-me'));
  });

  test('启动时清掉旧版本遗留的空 appLog 文件，保留有内容的', () async {
    final dir = await Directory(logDirPath).create(recursive: true);
    await File('${dir.path}${Platform.pathSeparator}appLog-old-empty.txt')
        .writeAsString('');
    await File('${dir.path}${Platform.pathSeparator}appLog-old-full.txt')
        .writeAsString('written before\n');

    await LogUtils.init();
    await settle();

    final names = sessionLogs()
        .map((f) => f.path.split(Platform.pathSeparator).last)
        .toList();
    expect(names, isNot(contains('appLog-old-empty.txt')));
    expect(names, contains('appLog-old-full.txt'));
  });

  test('控制台关闭（release 常见）不应连带禁掉文件日志', () async {
    AppConfig.instance.recordLog = true;
    await LogUtils.init();
    LogUtils.setEnabled(false);

    LogUtils.d('release-log');
    await settle();

    expect(await sessionLogs().single.readAsString(), contains('release-log'));
  });
}
