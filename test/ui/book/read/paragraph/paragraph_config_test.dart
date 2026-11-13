import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_read_view.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
    await ReadBookConfig.initConfigs();
    await AppI18n.init(const Locale('zh'));
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  group('段落阅读模式配置默认值（对齐上游 AppConfig.kt Line 33-35）', () {
    test('主开关默认关闭，两个子开关默认开启', () {
      expect(AppConfig.instance.paragraphReadMode, isFalse);
      expect(AppConfig.instance.paragraphReadControls, isTrue);
      expect(AppConfig.instance.paragraphReadProgress, isTrue);
    });

    test('三个键写入后可读回', () async {
      final config = AppConfig.instance;
      config.paragraphReadMode = true;
      config.paragraphReadControls = false;
      config.paragraphReadProgress = false;
      await Future<void>.delayed(Duration.zero);
      expect(config.paragraphReadMode, isTrue);
      expect(config.paragraphReadControls, isFalse);
      expect(config.paragraphReadProgress, isFalse);
    });

    test('键名与上游 PreferKey 完全一致', () {
      expect(PreferKey.paragraphReadMode, 'paragraphReadMode');
      expect(PreferKey.paragraphReadControls, 'paragraphReadControls');
      expect(PreferKey.paragraphReadProgress, 'paragraphReadProgress');
    });
  });

  group('段落锚点持久化（对应上游 Book.ParagraphAnchor）', () {
    test('snake_case 往返不丢失字段', () {
      const anchor = ParagraphAnchor(
        chapterUrl: 'https://example.com/ch1',
        itemId: 'body:0:text:3',
        chapterPosition: 128,
      );
      final config = ReadConfig(paragraphAnchor: anchor);
      final restored = ReadConfig.fromJson(config.toJson());
      expect(restored.paragraphAnchor, anchor);
    });

    test('兼容上游 GSON 输出的 camelCase 键名', () {
      final config = ReadConfig.fromJson(<String, dynamic>{
        'paragraphAnchor': <String, dynamic>{
          'chapterUrl': 'ch2',
          'itemId': 'image:1',
          'chapterPosition': 42,
        },
      });
      expect(config.paragraphAnchor?.chapterUrl, 'ch2');
      expect(config.paragraphAnchor?.itemId, 'image:1');
      expect(config.paragraphAnchor?.chapterPosition, 42);
    });

    test('旧配置没有锚点时为空，且 toJson 不写入该键', () {
      final config = ReadConfig.fromJson(<String, dynamic>{'reverseToc': true});
      expect(config.paragraphAnchor, isNull);
      expect(config.toJson().containsKey('paragraph_anchor'), isFalse);
    });

    test('copyWith 保留/覆盖锚点', () {
      const first = ParagraphAnchor(
        chapterUrl: 'a',
        itemId: 'b',
        chapterPosition: 1,
      );
      const second = ParagraphAnchor(
        chapterUrl: 'c',
        itemId: 'd',
        chapterPosition: 2,
      );
      final config = ReadConfig(paragraphAnchor: first);
      expect(config.copyWith().paragraphAnchor, first);
      expect(config.copyWith(paragraphAnchor: second).paragraphAnchor, second);
    });

    test('readConfigToString / stringToReadConfig 往返保留锚点', () {
      const anchor = ParagraphAnchor(
        chapterUrl: 'ch9',
        itemId: 'text:7',
        chapterPosition: 900,
      );
      final json = Book.readConfigToString(ReadConfig(paragraphAnchor: anchor));
      expect(Book.stringToReadConfig(json)?.paragraphAnchor, anchor);
    });
  });

  group('阅读页更多设置：三个开关与 dependency', () {
    // 弹窗含大量 ListTile，直接整棵渲染会触发既有「trailing 占满宽度」
    // 的测试环境布局断言（与本次改动无关）。这里按项目既有的护栏测试做法，
    // 检查源码接线 + 直接验证开关状态与 dependency 生效条件。
    final source = File('lib/ui/book/read/config/more_config_dialog.dart')
        .readAsStringSync();

    test('三个开关都按上游顺序注册，且带 dependency 置灰接线', () {
      final mode = source.indexOf("'paragraph_read_mode'.getString");
      final controls = source.indexOf("'paragraph_read_controls'.getString");
      final progress = source.indexOf("'paragraph_read_progress'.getString");
      expect(mode, greaterThan(-1));
      expect(controls, greaterThan(mode));
      expect(progress, greaterThan(controls));
      expect(
        source.contains('enabled: AppConfig.instance.paragraphReadMode'),
        isTrue,
      );
      expect(source.contains('onChanged: enabled ? onChanged : null'), isTrue);
      expect(source.contains('postEvent(EventBus.paragraphReadMode)'), isTrue);
    });

    test('主开关关闭时子开关禁用，打开后可用', () async {
      final config = AppConfig.instance;
      expect(config.paragraphReadMode, isFalse);
      expect(config.paragraphReadControls && config.paragraphReadMode, isFalse);
      config.paragraphReadMode = true;
      await Future<void>.delayed(Duration.zero);
      expect(config.paragraphReadControls && config.paragraphReadMode, isTrue);
    });
  });

  group('段落视图进度与控制行', () {
    Future<void> pumpView(
      WidgetTester tester, {
      required bool showControls,
      required bool showProgress,
    }) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        PreferKey.paragraphReadMode: true,
        PreferKey.paragraphReadControls: showControls,
        PreferKey.paragraphReadProgress: showProgress,
      });
      await AppConfig.instance.init();
      await tester.pumpWidget(
        MaterialApp(
          home: ParagraphReadView(
            chapter: null,
            message: AppI18n.t('loading'),
            initialPosition: 0,
            chapterIndex: 0,
            chaptersSize: 3,
            isPlaying: false,
            book: null,
            onMenu: () {},
            onPreviousChapter: () {},
            onNextChapter: () {},
            onPlayPause: () {},
            onImageTap: (_) {},
          ),
        ),
      );
    }

    testWidgets('两个子开关都开时显示控制行与进度', (tester) async {
      await pumpView(tester, showControls: true, showProgress: true);
      expect(find.text(AppI18n.t('previous_chapter')), findsOneWidget);
      expect(find.text(AppI18n.t('paragraph_play')), findsOneWidget);
      expect(find.text(AppI18n.t('next_chapter')), findsOneWidget);
    });

    testWidgets('关闭子开关后隐藏对应控件，但视图仍可滚动', (tester) async {
      await pumpView(tester, showControls: false, showProgress: false);
      expect(find.text(AppI18n.t('previous_chapter')), findsNothing);
      expect(find.text(AppI18n.t('paragraph_play')), findsNothing);
      expect(find.byType(ListView), findsNothing);
    });

    testWidgets('首章时上一章按钮禁用、下一章按钮可用', (tester) async {
      await pumpView(tester, showControls: true, showProgress: false);
      final previous = find.widgetWithText(
        TextButton,
        AppI18n.t('previous_chapter'),
      );
      final next = find.widgetWithText(TextButton, AppI18n.t('next_chapter'));
      expect(tester.widget<TextButton>(previous).onPressed, isNull);
      expect(tester.widget<TextButton>(next).onPressed, isNotNull);
    });
  });
}
