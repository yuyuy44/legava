import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/ui/login/source_login_view_model.dart';

/// 登录页「只退一层」回归测试
///
/// 现象：登录完成/点关闭后，落到的不是书源发现页，而是更下一层
/// （书源列表 / 书架）。原因是 WebView 组件与登录页本体各 pop 了一次。
/// 现在所有退出都收敛到 `_exitLoginPage()`，只允许退出一层。
void main() {
  const key = 'https://example.com';
  const type = 'bookSource';

  testWidgets('关闭登录页只退一层，发现页仍在', (tester) async {
    final observer = _CountingObserver();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sourceLoginViewModelProvider(key, type).overrideWith(
            () => _FakeSourceLoginViewModel(
              SourceLoginState(
                // 既无登录表单也无登录地址：走「无登录配置」提示页，
                // 页面本身带 AppBar + 关闭按钮，无需 WebView
                source: BookSource(bookSourceUrl: key, bookSourceName: '测试源'),
                isLoading: false,
              ),
            ),
          ),
        ],
        child: MaterialApp(
          navigatorObservers: [observer],
          home: const _HostPage(),
        ),
      ),
    );

    // 进入登录页
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.byType(SourceLoginActivity), findsOneWidget);

    // 关闭
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    expect(find.byType(SourceLoginActivity), findsNothing);
    // 宿主（发现页）必须还在 —— 这是「只退一层」的核心断言
    expect(find.text('host'), findsOneWidget);
    expect(observer.popCount, 1);
  });
}

class _HostPage extends StatelessWidget {
  const _HostPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('host'),
            ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SourceLoginActivity(
                    sourceKey: 'https://example.com',
                    sourceType: 'bookSource',
                  ),
                ),
              ),
              child: const Text('go'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountingObserver extends NavigatorObserver {
  int popCount = 0;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    popCount++;
    super.didPop(route, previousRoute);
  }
}

class _FakeSourceLoginViewModel extends SourceLoginViewModel {
  _FakeSourceLoginViewModel(this._initial);

  final SourceLoginState _initial;

  @override
  SourceLoginState build(String key, String type) => _initial;

  @override
  Future<void> initData() async {}
}
