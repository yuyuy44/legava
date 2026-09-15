import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/constants/app_log.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';

/// AppLog 行为测试
///
/// 说明：这里**不**验证文件落盘。落盘由 LogUtils 负责（其 init 已在 main 中调用），
/// 而 AppLog.put 对它的调用属单一路径，用平台通道 mock 去验证代价过高
/// （全局替换 PathProviderPlatform 易与 AppConfig 初始化相互干扰），
/// 故落盘效果交由真机验证：设置中开启「记录日志」后查看日志文件。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    AppLog().clear();
  });

  group('AppLog', () {
    test('put 写入内存列表，最新在前', () {
      AppLog().put('first');
      AppLog().put('second');

      expect(AppLog().logs.length, 2);
      expect(AppLog().logs.first.message, 'second', reason: '新日志应插入到开头');
    });

    test('put 可携带 error', () {
      AppLog().put('msg', error: 'boom');

      expect(AppLog().logs.first.message, 'msg');
      expect(AppLog().logs.first.error, 'boom');
    });

    test('putNotSave 同样记录到内存列表', () {
      AppLog().putNotSave('no-save');

      expect(AppLog().logs.first.message, 'no-save');
    });

    test('null 消息不记录', () {
      AppLog().put(null);

      expect(AppLog().logs, isEmpty);
    });

    test('clear 清空日志', () {
      AppLog().put('x');
      AppLog().clear();

      expect(AppLog().logs, isEmpty);
    });

    test('日志数量受上限约束', () {
      for (var i = 0; i < 105; i++) {
        AppLog().put('log-$i');
      }

      // 注意：原项目 AppLog.kt L22-30 的顺序是「先判断 size > 100，再 add」，
      // 因此实际上限是 101 而非 100——原项目同样存在这个 off-by-one。
      // 为与原项目保持一致，此处沿用其行为，故断言 maxLogs + 1。
      expect(AppLog().logs.length, AppLog.maxLogs + 1);
    });
  });
}
