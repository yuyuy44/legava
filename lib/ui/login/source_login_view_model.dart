/// 书源登录 ViewModel - 对应原 Android 项目的 SourceLoginViewModel.kt
library;

import 'package:legava/constants/app_log.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/base_source.dart'; // BaseSource
import 'package:legava/models/auto_task/auto_task.dart'; // AutoTask.buildSource
import 'package:legava/utils/app_i18n.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'source_login_view_model.g.dart';

/// 书源登录状态
class SourceLoginState {
  final BaseSource? source; // 使用 BaseSource 类型（BookSource/RssSource/HttpTTS）
  final Map<String, String> headerMap;
  final bool isLoading;
  final String? error;

  const SourceLoginState({
    this.source,
    this.headerMap = const {},
    this.isLoading = false,
    this.error,
  });

  SourceLoginState copyWith({
    BaseSource? source, // 使用 BaseSource 类型
    Map<String, String>? headerMap,
    bool? isLoading,
    String? error,
  }) {
    return SourceLoginState(
      source: source ?? this.source,
      headerMap: headerMap ?? this.headerMap,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 书源登录 ViewModel
/// 改为 family：以 (源标识, 源类型) 为 key，每个源一份独立实例与 state，
/// 换一个源登录不会残留上一个源的信息。autoDispose 使页面关闭即释放。
@Riverpod()
class SourceLoginViewModel extends _$SourceLoginViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);

  /// family 参数：源标识与源类型
  late final String _key;
  late final String _type;

  @override
  SourceLoginState build(String key, String type) {
    _key = key;
    _type = type;
    return const SourceLoginState();
  }

  /// 初始化数据
  ///
  /// 对应原项目: initData(intent, success, error)
  Future<void> initData() async {
    final key = _key;
    final type = _type;
    state = state.copyWith(isLoading: true);

    try {
      BaseSource? source; // 使用 BaseSource 类型

      // 根据类型获取对应的书源
      switch (type) {
        case 'bookSource':
          source = await _appDb.bookSourceDao.getBookSource(key);
          break;
        case 'rssSource':
          source = await _appDb.rssSourceDao.getByKey(key);
          break;
        case 'httpTTS':
          final id = int.tryParse(key);
          if (id != null) {
            source = await _appDb.httpTTSDao.get(id);
          }
          break;
        case 'autoTask':
          // 上游 SourceLoginViewModel.kt:61 —— 定时任务按 buildSource 转成书源
          final task = await AutoTask.get(key);
          if (task != null) source = AutoTask.buildSource(task);
          break;
        default:
          throw Exception('未知的书源类型: $type');
      }

      if (source == null) {
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('book_source_not_found'),
        );
        return;
      }

      // 获取 headerMap（对应原项目 Line 27-29）
      // 原项目: headerMap = runScriptWithContext { source?.getHeaderMap(true) ?: emptyMap() }
      // Flutter 实现: 直接调用 getHeaderMap(hasLoginHeader: true)
      final headerMap = source.getHeaderMap(hasLoginHeader: true);

      state = state.copyWith(
        source: source,
        headerMap: headerMap,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      AppLog().put('登录 UI 初始化失败\n$e', error: e, toast: true);
    }
  }
}
