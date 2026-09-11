import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/seekbar/seek_bar_change_listener.dart';
import 'package:legava_flutter/ui/widget/seekbar/vertical_seek_bar.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildBar(VerticalSeekBar bar) {
    return MaterialApp(home: Scaffold(body: SizedBox(height: 200, child: bar)));
  }

  group('VerticalSeekBar', () {
    testWidgets('渲染 RotatedBox 与 Slider', (tester) async {
      await tester.pumpWidget(buildBar(const VerticalSeekBar(value: 50)));
      expect(find.byType(RotatedBox), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
    });

    testWidgets('rotationAngle 90 对应 quarterTurns 1', (tester) async {
      await tester.pumpWidget(
        buildBar(const VerticalSeekBar(value: 50, rotationAngle: 90)),
      );
      final rotated = tester.widget<RotatedBox>(find.byType(RotatedBox));
      expect(rotated.quarterTurns, 1);
    });

    testWidgets('rotationAngle 270 对应 quarterTurns 3', (tester) async {
      await tester.pumpWidget(
        buildBar(const VerticalSeekBar(value: 50, rotationAngle: 270)),
      );
      final rotated = tester.widget<RotatedBox>(find.byType(RotatedBox));
      expect(rotated.quarterTurns, 3);
    });

    testWidgets('min / max / value 传递给 Slider', (tester) async {
      await tester.pumpWidget(
        buildBar(const VerticalSeekBar(value: 5, min: 1, max: 9)),
      );
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.min, 1);
      expect(slider.max, 9);
      expect(slider.value, 5);
    });

    testWidgets('enabled=false 时 Slider 不可交互', (tester) async {
      await tester.pumpWidget(
        buildBar(const VerticalSeekBar(value: 50, enabled: false)),
      );
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.onChanged, isNull, reason: '禁用时不应提供 onChanged');
    });

    testWidgets('enabled=true 时 Slider 可交互', (tester) async {
      await tester.pumpWidget(
        buildBar(const VerticalSeekBar(value: 50, enabled: true)),
      );
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.onChanged, isNotNull);
    });
  });

  group('SeekBarChangeListener', () {
    test('默认实现为空操作且不抛异常', () {
      final listener = _NoopListener();
      expect(() => listener.onProgressChanged(1.0, true), returnsNormally);
      expect(() => listener.onStartTrackingTouch(), returnsNormally);
      expect(() => listener.onStopTrackingTouch(), returnsNormally);
    });
  });
}

/// 通过 extends 继承抽象类中的空默认实现，验证其不抛异常
class _NoopListener extends SeekBarChangeListener {}
