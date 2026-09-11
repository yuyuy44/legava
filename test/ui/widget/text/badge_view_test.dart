import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/text/badge_view.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildBadge(BadgeView badge) {
    return MaterialApp(home: Scaffold(body: badge));
  }

  group('BadgeView', () {
    testWidgets('count 为 0 且 hideOnZero 时隐藏', (tester) async {
      await tester.pumpWidget(
        buildBadge(const BadgeView(count: 0)),
      );
      expect(find.text('0'), findsNothing);
    });

    testWidgets('count 为 0 但 hideOnZero=false 时仍显示', (tester) async {
      await tester.pumpWidget(
        buildBadge(const BadgeView(count: 0, hideOnZero: false)),
      );
      expect(find.text('0'), findsOneWidget);
    });

    testWidgets('显示计数文本', (tester) async {
      await tester.pumpWidget(buildBadge(const BadgeView(count: 12)));
      expect(find.text('12'), findsOneWidget);
    });

    testWidgets('大计数原样显示', (tester) async {
      await tester.pumpWidget(buildBadge(const BadgeView(count: 128)));
      expect(find.text('128'), findsOneWidget);
    });
  });
}
