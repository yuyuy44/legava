import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/ui/display_safety.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 异形屏安全区（刘海 / 挖孔 / 灵动岛）
void main() {
  /// 用给定的 padding / viewPadding 渲染一个读取安全区的探针
  Future<EdgeInsets> readInsets(
    WidgetTester tester, {
    required EdgeInsets padding,
    required EdgeInsets viewPadding,
  }) async {
    late EdgeInsets result;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: const Size(375, 812),
          padding: padding,
          viewPadding: viewPadding,
        ),
        child: Builder(
          builder: (context) {
            result = DisplaySafety.insetsOf(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return result;
  }

  testWidgets('取 padding 与 viewPadding 的最大值', (tester) async {
    // 典型场景：隐藏状态栏后 padding.top 被置 0，但 viewPadding.top 仍是 44
    final insets = await readInsets(
      tester,
      padding: EdgeInsets.zero,
      viewPadding: const EdgeInsets.only(top: 44, bottom: 34),
    );
    expect(insets.top, 44);
    expect(insets.bottom, 34);
  });

  testWidgets('状态栏可见时两者相同', (tester) async {
    final insets = await readInsets(
      tester,
      padding: const EdgeInsets.only(top: 44, bottom: 34),
      viewPadding: const EdgeInsets.only(top: 44, bottom: 34),
    );
    expect(insets.top, 44);
    expect(insets.bottom, 34);
  });

  testWidgets('横屏侧边挖孔：left/right 同时生效', (tester) async {
    final insets = await readInsets(
      tester,
      padding: const EdgeInsets.only(left: 44, right: 44),
      viewPadding: const EdgeInsets.only(left: 44, right: 44),
    );
    expect(insets.left, 44);
    expect(insets.right, 44);
    expect(
      DisplaySafety.hasCutout(tester.element(find.byType(SizedBox))),
      isTrue,
    );
  });

  testWidgets('无挖孔时 hasCutout 为 false', (tester) async {
    final insets = await readInsets(
      tester,
      padding: const EdgeInsets.only(top: 20, bottom: 0),
      viewPadding: const EdgeInsets.only(top: 20),
    );
    expect(insets.top, 20);
    expect(
      DisplaySafety.hasCutout(tester.element(find.byType(SizedBox))),
      isFalse,
    );
  });

  testWidgets('contentInsetsOf：扩展到刘海时顶部不避让', (tester) async {
    late EdgeInsets extend;
    late EdgeInsets shy;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(375, 812),
          padding: EdgeInsets.only(top: 47, bottom: 34, left: 10, right: 10),
          viewPadding: EdgeInsets.only(
            top: 47,
            bottom: 34,
            left: 10,
            right: 10,
          ),
        ),
        child: Builder(
          builder: (context) {
            extend = DisplaySafety.contentInsetsOf(
              context,
              extendToCutout: true,
              paddingCutouts: false,
            );
            shy = DisplaySafety.contentInsetsOf(
              context,
              extendToCutout: false,
              paddingCutouts: true,
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    // 扩展到刘海：顶部 0，左右也不避让（paddingCutouts=false）
    expect(extend.top, 0);
    expect(extend.left, 0);
    expect(extend.bottom, 0);

    // 不扩展 + 刘海适配：顶部/左右/底部都避让
    expect(shy.top, 47);
    expect(shy.left, 10);
    expect(shy.right, 10);
    expect(shy.bottom, 34);
  });

  group('readerStatusBarHeight（排版与绘制必须同源）', () {
    Future<double> valueOf(
      WidgetTester tester, {
      required EdgeInsets padding,
      required EdgeInsets viewPadding,
    }) async {
      late double value;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(375, 812),
            padding: padding,
            viewPadding: viewPadding,
          ),
          child: Builder(
            builder: (context) {
              value = DisplaySafety.readerStatusBarHeight(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return value;
    }

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await AppConfig.instance.init();
      await ReadBookConfig.initConfigs();
    });

    testWidgets('状态栏可见：等于 padding.top', (tester) async {
      ReadBookConfig.instance.hideStatusBar = false;
      final value = await valueOf(
        tester,
        padding: const EdgeInsets.only(top: 44),
        viewPadding: const EdgeInsets.only(top: 44),
      );
      expect(value, 44);
    });

    testWidgets('隐藏状态栏且未扩展到刘海：仍让出剪裁区（否则正文遮住底部信息栏）', (tester) async {
      ReadBookConfig.instance.hideStatusBar = true;
      ReadBookConfig.instance.readBodyToLh = false;
      final value = await valueOf(
        tester,
        padding: EdgeInsets.zero,
        viewPadding: const EdgeInsets.only(top: 44),
      );
      expect(value, 44);
    });

    testWidgets('隐藏状态栏且扩展到刘海：顶部不占位', (tester) async {
      ReadBookConfig.instance.hideStatusBar = true;
      ReadBookConfig.instance.readBodyToLh = true;
      final value = await valueOf(
        tester,
        padding: EdgeInsets.zero,
        viewPadding: const EdgeInsets.only(top: 44),
      );
      expect(value, 0);
    });
  });
}
