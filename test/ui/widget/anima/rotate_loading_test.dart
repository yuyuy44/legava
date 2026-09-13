import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/anima/rotate_loading.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildLoading(RotateLoading loading) {
    return MaterialApp(home: Scaffold(body: loading));
  }

  group('RotateLoading', () {
    testWidgets('渲染不报错', (tester) async {
      await tester.pumpWidget(buildLoading(const RotateLoading()));
      expect(find.byType(RotateLoading), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('动画持续推进不报错', (tester) async {
      // initState 中 _controller.repeat()，推进多个周期验证不会抛异常
      await tester.pumpWidget(buildLoading(const RotateLoading()));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('销毁后不留挂起资源', (tester) async {
      // 若 dispose 未释放 AnimationController，测试用例结束时会因残留动画失败
      await tester.pumpWidget(buildLoading(const RotateLoading()));
      await tester.pump(const Duration(milliseconds: 400));

      // 替换为空白以卸载组件，触发 dispose
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('自定义线宽与速度渲染不报错', (tester) async {
      await tester.pumpWidget(
        buildLoading(const RotateLoading(strokeWidth: 2, speed: 20)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    });
  });
}
