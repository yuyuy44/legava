import 'dart:io';
import 'dart:ui' show Locale;

import 'package:cupertino_ui/cupertino_ui.dart' as cupertino_ui;
import 'package:flutter/widgets.dart' show LocalizationsDelegate;
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/localization_config.dart';
import 'package:material_ui/material_ui.dart' as material_ui;

/// 旧 delegate 类型不匹配会让中文系统文案退回英文；
/// 本测试锁住补充 delegate 的类型、语言支持与实际渲染效果。
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('materialUiDelegates 恰好提供新包类型的两个 delegate', () {
    const delegates = AppLocalizationsConfig.materialUiDelegates;
    expect(delegates.length, 2);
    expect(
      delegates[0],
      isA<LocalizationsDelegate<material_ui.MaterialLocalizations>>(),
      reason: '必须是 material_ui 的 MaterialLocalizations，不能用旧包',
    );
    expect(
      delegates[1],
      isA<LocalizationsDelegate<cupertino_ui.CupertinoLocalizations>>(),
      reason: '必须是 cupertino_ui 的 CupertinoLocalizations',
    );
  });

  test('delegate 支持项目登记的中文与英文 locale', () {
    for (final locale in AppLocalizationsConfig.supportedLocales) {
      expect(
        AppLocalizationsConfig.materialUiDelegates.any(
          (d) => d.isSupported(locale),
        ),
        isTrue,
        reason: '$locale 至少应有一个新包 delegate 支持',
      );
    }
  });

  testWidgets('中文 locale 下 MaterialLocalizations 不再退回英文默认值',
      (tester) async {
    await tester.pumpWidget(
      material_ui.MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizationsConfig.supportedLocales,
        localizationsDelegates: AppLocalizationsConfig.materialUiDelegates,
        home: material_ui.Builder(
          builder: (context) => material_ui.Text(
            material_ui.MaterialLocalizations.of(context).copyButtonLabel,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('复制'), findsOneWidget);
    expect(find.text('Copy'), findsNothing);
  });

  group('链路护栏', () {
    test('应用入口合并了补充 delegate', () {
      final src = read('lib/legava_app.dart');
      expect(src.contains('AppLocalizationsConfig.materialUiDelegates'), isTrue);
      expect(
        src.contains('FlutterLocalization.instance.localizationsDelegates'),
        isTrue,
        reason: '自定义 JSON 翻译的 delegate 不能被替换掉',
      );
    });

    test('桥接层直接构造样式表，不再依赖旧 ThemeData', () {
      final src = read('lib/utils/markdown_theme_bridge.dart');
      expect(src.contains('package:flutter/material.dart'), isFalse);
      expect(src.contains('MarkdownStyleSheet markdownStyleSheet'), isTrue);
    });

    test('localization_config 不再引用已弃用的 flutter_localizations', () {
      final src = read('lib/utils/localization_config.dart');
      expect(src.contains("package:flutter_localizations/"), isFalse);
      expect(src.contains('GlobalMaterialLocalizations.delegate'), isTrue);
      expect(src.contains('material_ui.GlobalMaterialLocalizations.delegate'),
          isTrue);
    });

    test('pubspec 不再用 any 约束 SDK 拆分包', () {
      final src = read('pubspec.yaml');
      expect(RegExp(r'^  material_ui: any', multiLine: true).hasMatch(src),
          isFalse);
      expect(RegExp(r'^  cupertino_ui: any', multiLine: true).hasMatch(src),
          isFalse);
      // 锁定与 SDK 配套的主/次版本，patch 升级无需改断言。
      expect(
        RegExp(r'^  material_ui: \^1\.11\.\d+', multiLine: true).hasMatch(src),
        isTrue,
      );
      expect(
        RegExp(r'^  cupertino_ui: \^1\.1\.\d+', multiLine: true).hasMatch(src),
        isTrue,
      );
    });
  });
}
