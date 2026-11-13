import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/widget/recycler/load_more_view.dart';

import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildView(LoadMoreView view) {
    return MaterialApp(home: Scaffold(body: view));
  }

  group('LoadMoreView', () {
    testWidgets('loading 状态显示进度指示器', (tester) async {
      await tester.pumpWidget(
        buildView(const LoadMoreView(state: LoadMoreState.loading)),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('noMore 状态显示自定义提示文本', (tester) async {
      await tester.pumpWidget(
        buildView(
          const LoadMoreView(state: LoadMoreState.noMore, noMoreText: '没有更多了'),
        ),
      );
      expect(find.text('没有更多了'), findsOneWidget);
    });

    testWidgets('error 状态显示自定义错误文本', (tester) async {
      await tester.pumpWidget(
        buildView(
          const LoadMoreView(
            state: LoadMoreState.error,
            errorText: '加载失败，点击重试',
          ),
        ),
      );
      expect(find.text('加载失败，点击重试'), findsOneWidget);
    });

    testWidgets('非 error 状态点击直接触发 onTap', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        buildView(
          LoadMoreView(
            state: LoadMoreState.noMore,
            noMoreText: '没有更多了',
            onTap: () => tapped = true,
          ),
        ),
      );

      await tester.tap(find.byType(LoadMoreView));
      await tester.pump();

      expect(tapped, isTrue);
    });

    testWidgets('error 且有 errorMsg 时点击先弹对话框', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        buildView(
          LoadMoreView(
            state: LoadMoreState.error,
            errorText: '加载失败',
            errorMsg: '网络连接超时',
            onTap: () => tapped = true,
          ),
        ),
      );

      await tester.tap(find.byType(LoadMoreView));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tapped, isFalse, reason: '错误态应优先展示详情对话框，而不是直接触发重试');
      expect(find.text('网络连接超时'), findsOneWidget);
    });

    testWidgets('在错误详情中点击重试会触发 onTap', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        buildView(
          LoadMoreView(
            state: LoadMoreState.error,
            errorText: '加载失败',
            errorMsg: '网络连接超时',
            onTap: () => tapped = true,
          ),
        ),
      );

      await tester.tap(find.byType(LoadMoreView));
      await tester.pumpAndSettle();

      // 对话框仅一个操作按钮（重试）
      await tester.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();

      expect(tapped, isTrue, reason: '点击重试应回调 onTap');
    });
  });
}
