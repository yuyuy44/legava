import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 「JS 错误详情」开关
///
/// 默认必须关闭：关闭时错误日志与原项目一致（只有引擎原文一行），
/// 打开后才追加定位信息。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  test('默认关闭', () {
    expect(AppConfig.instance.jsErrorDetail, isFalse);
  });

  test('开关可持久化', () async {
    AppConfig.instance.jsErrorDetail = true;
    // setter 内部是 unawaited，等一个事件循环让 SharedPreferences 落盘
    await Future<void>.delayed(Duration.zero);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('jsErrorDetail'), isTrue);

    AppConfig.instance.jsErrorDetail = false;
    await Future<void>.delayed(Duration.zero);
    expect(prefs.getBool('jsErrorDetail'), isFalse);
  });
}
