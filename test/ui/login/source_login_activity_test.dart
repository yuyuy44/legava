import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/ui/login/source_login_view_model.dart';

/// 书源登录页回归测试
///
/// 修复的现象：点「登录」后**全屏黑屏、无法操作**。
/// 根因有两个，都会在下面锁死：
///   1. `loginUi` 形态的页面本体返回 `SizedBox.shrink()`（纯黑、没有 AppBar）；
///   2. 旧版登录对话框调用时**没传 sourceKey/sourceType**，对话框内部按
///      `('', '')` 取不到源 → 自己也返回 `SizedBox.shrink()`，
///      而 `barrierDismissible: false` 让这个隐形遮罩挡死了所有点击。
void main() {
  const key = 'https://example.com';
  const type = 'bookSource';

  /// 注入一个「有源、已加载完成」的假 ViewModel
  ProviderScope buildScope({required BookSource source, Widget? child}) {
    return ProviderScope(
      overrides: [
        sourceLoginViewModelProvider(key, type).overrideWith(
          () => _FakeSourceLoginViewModel(
            SourceLoginState(source: source, isLoading: false),
          ),
        ),
      ],
      child: MaterialApp(
        home:
            child ??
            const SourceLoginActivity(sourceKey: key, sourceType: type),
      ),
    );
  }

  testWidgets('没有 loginUi（WebView 形态）：页面必须有可操作的 AppBar 与关闭按钮', (
    tester,
  ) async {
    final source = BookSource(bookSourceUrl: key, bookSourceName: '测试源')
      ..loginUrl = 'https://example.com/login';

    await tester.pumpWidget(buildScope(source: source));
    await tester.pump();

    // 关键：不能是 SizedBox.shrink 形态的黑屏
    expect(find.byType(Scaffold), findsWidgets);
    expect(find.byIcon(Icons.close), findsWidgets);
  });

  testWidgets('有 loginUi（对话框形态）：页面本体也必须是可关闭的 Scaffold', (tester) async {
    // loginUi 为空数组：对话框会渲染「no_login_config」提示，
    // 不会拉起 JS/网络，测试环境安全。
    final source = BookSource(bookSourceUrl: key, bookSourceName: '测试源')
      ..loginUi = '[]';

    await tester.pumpWidget(buildScope(source: source));
    await tester.pump();

    // 修复前这里是 SizedBox.shrink()：纯黑 + 隐形遮罩，退不出去
    expect(find.byType(Scaffold), findsWidgets);
    expect(find.byIcon(Icons.close), findsWidgets);
  });

  testWidgets('WebView 初始化失败时显示错误与重试，而不是留一片黑', (tester) async {
    final source = BookSource(bookSourceUrl: key, bookSourceName: '测试源')
      ..loginUrl = 'https://example.com/login';

    await tester.pumpWidget(buildScope(source: source));
    // 测试环境没有注册 webview 插件 → createWebViewController 抛异常
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.byIcon(Icons.refresh), findsOneWidget);
    expect(find.byType(Scaffold), findsWidgets);
  });
}

/// 假 ViewModel：跳过数据库，直接给出源
class _FakeSourceLoginViewModel extends SourceLoginViewModel {
  _FakeSourceLoginViewModel(this._initial);

  final SourceLoginState _initial;

  @override
  SourceLoginState build(String key, String type) => _initial;

  @override
  Future<void> initData() async {
    // 状态已在 build 里给好，这里什么都不做
  }
}
