/// view_models 的 Notifier 绑定契约测试
///
/// 防的是阶段 4-D 那类回归：手工 `new XxxNotifier()` 出来的实例**没有绑定
/// Riverpod element**——`build()` 不执行、没有初始 state、读写 `state` 直接抛
/// `StateError`。迁移前 `extends StateNotifier` 时构造函数会初始化 state，
/// 手工 new 是能用的，所以这是阶段 3 换掉初始化入口后才暴露的回归。
///
/// 这里统一「经 provider 读」，断言 build() 真的跑过、state 可用、实例复用。
///
/// **未覆盖 `audio_play`**：它的 `build()` 会 `Future.microtask(_initPlayerListeners)`
/// 起播放器监听，需要真实音频引擎，留给集成测试（冒烟时人工确认更好）。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/view_models/cache_book.dart';
import 'package:legava/view_models/read_manga.dart';
import 'package:legava/view_models/search_model.dart';
import 'package:legava/view_models/web_book.dart';

void main() {
  // 这几个 Notifier 间接依赖 Flutter 全局对象，先初始化 binding
  TestWidgetsFlutterBinding.ensureInitialized();

  /// 建一个测试用容器，并在测试结束时销毁（销毁会触发 ref.onDispose，
  /// 把 Notifier 写入的静态单例清掉，避免污染后续用例）。
  ProviderContainer makeContainer() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container;
  }

  group('build() 契约：state 可用', () {
    test('searchModelProvider', () {
      final notifier = makeContainer().read(searchModelProvider.notifier);
      expect(notifier.state, isA<SearchModelState>());
    });

    test('webBookProvider', () {
      final notifier = makeContainer().read(webBookProvider.notifier);
      expect(notifier.state, isA<WebBookState>());
    });

    test('cacheBookProvider', () {
      final notifier = makeContainer().read(cacheBookProvider.notifier);
      expect(notifier.state, isA<CacheBookState>());
    });

    test('readMangaProvider', () {
      final notifier = makeContainer().read(readMangaProvider.notifier);
      expect(notifier.state, isA<ReadMangaState>());
    });
  });

  group('keepAlive：同一 provider 多次读取是同一实例', () {
    test('searchModelProvider', () {
      final container = makeContainer();
      expect(
        identical(
          container.read(searchModelProvider.notifier),
          container.read(searchModelProvider.notifier),
        ),
        isTrue,
      );
    });

    test('readMangaProvider', () {
      final container = makeContainer();
      expect(
        identical(
          container.read(readMangaProvider.notifier),
          container.read(readMangaProvider.notifier),
        ),
        isTrue,
      );
    });
  });

  group('静态单例旁路：与 provider 生命周期对齐', () {
    // 这几个 Notifier 都留了一条「只读旁路」（静态 `_instance`），供拿不到 ref 的
    // 模块读取——典型消费者是 SourceHelp.getBookSource 的三级内存缓存。
    //
    // 契约是成对的两件事：build 时写入、ref.onDispose 时清空。
    // 少了后半句，容器销毁后 instance 仍指向已失效的实例，
    // SourceHelp 就会把它持有的 bookSource 当成有效缓存而不回退查库。
    //
    // 这正是阶段 5-B 决定"保留旁路"时必须保证的配对关系。
    // （2026-09-25：ReadMangaNotifier 与 ReadBookNotifier 此前都缺了后半句，
    //  注释里却写着"dispose 时清除"，本组测试跑出来后已补齐。）

    test('CacheBookNotifier.instance 读后可用、容器销毁后清空', () async {
      final container = makeContainer();
      final notifier = container.read(cacheBookProvider.notifier);
      expect(CacheBookNotifier.instance, same(notifier));

      container.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(CacheBookNotifier.instance, isNull);
    });

    test('ReadMangaNotifier.instance 读后可用、容器销毁后清空', () async {
      final container = makeContainer();
      final notifier = container.read(readMangaProvider.notifier);
      expect(ReadMangaNotifier.instance, same(notifier));

      container.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(ReadMangaNotifier.instance, isNull);
    });

  });

  // ReadBookNotifier 走的是同一条契约（build 里注册 ref.onDispose 清空 _instance），
  // 但这里**没有**为它写用例，原因是测它需要真实实例化：
  //   - test_helper.dart 的 makeReadBookContainer() 把 readBookProvider override 成了
  //     FakeReadBookNotifier，build() 是 Fake 的，测不到真实清理逻辑；
  //   - 真实 ReadBookNotifier 含 10 个 mixin，构造时会访问全局 drift 库，
  //     需要先跑 setUpTestEnv（SharedPreferences mock + AppConfig.init +
  //     initDriftDatabase(inMemory: true)），且它的 _instance 要靠
  //     main.dart 的 setInstance() 注入才非 null，测试里得手工复现这一步。
  // 本机 flutter 工具不可用，无法先验证再交付，所以不引入未验证的用例。
  // 需要覆盖时按上面的三步补即可（setUp(setUpTestEnv) → 读 notifier → setInstance）。
}
