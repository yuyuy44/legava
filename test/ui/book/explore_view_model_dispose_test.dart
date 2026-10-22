import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/ui/book/explore/explore_view_model.dart';

/// 发现页 autoDispose 的销毁竞态
///
/// 用户报的 `UnmountedRefException`：页面退出后 provider 已 dispose，
/// 但仍有待完成的初始化 / 请求回调在读写 `ref`/`state`。
/// 这里验证「销毁后调用不再触碰 ref」的几条公开入口。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  SearchBook buildBook() => SearchBook(name: '书', author: '作者');

  test('销毁后 isInBookshelf / getLoadedBooks 返回安全值', () async {
    final container = ProviderContainer();
    final notifier = container.read(
      exploreViewModelProvider('https://a.example', '/explore').notifier,
    );
    container.dispose();
    // 让 build 里排的 microtask 跑完（DB 未初始化时内部会自行兜底）
    await Future<void>.delayed(Duration.zero);

    expect(notifier.isInBookshelf(buildBook()), isFalse);
    expect(notifier.getLoadedBooks(), isEmpty);
  });

  test('销毁后 addLoadedBooksToShelf 返回「全部跳过」而不是抛异常', () async {
    final container = ProviderContainer();
    final notifier = container.read(
      exploreViewModelProvider('https://a.example', '/explore').notifier,
    );
    container.dispose();
    await Future<void>.delayed(Duration.zero);

    final result = await notifier.addLoadedBooksToShelf([buildBook()]);
    expect(result.total, 1);
    expect(result.added, 0);
  });

  test('销毁后再 init 直接返回（不访问 ref）', () async {
    final container = ProviderContainer();
    final notifier = container.read(
      exploreViewModelProvider('https://a.example', '/explore').notifier,
    );
    container.dispose();
    await Future<void>.delayed(Duration.zero);

    // 不抛 UnmountedRefException 即通过
    await notifier.init('分类');
    await notifier.loadMore();
  });
}
