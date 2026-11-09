import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 「发现页 JS 后台求值」开关
///
/// 默认必须关闭：worker 通道是实验性路径，需要在真机上对比开关前后的
/// 流畅度，确认界面冻结确实消除后才考虑默认启用。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  test('默认关闭', () {
    expect(AppConfig.instance.exploreJsWorker, isFalse);
  });

  test('开关可持久化', () async {
    AppConfig.instance.exploreJsWorker = true;
    // setter 内部是 unawaited，等一个事件循环让 SharedPreferences 落盘
    await Future<void>.delayed(Duration.zero);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('exploreJsWorker'), isTrue);

    AppConfig.instance.exploreJsWorker = false;
    await Future<void>.delayed(Duration.zero);
    expect(prefs.getBool('exploreJsWorker'), isFalse);
  });
}
