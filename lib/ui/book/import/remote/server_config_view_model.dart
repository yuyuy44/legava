import 'dart:async';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/server.dart';
import 'package:legava/utils/app_i18n.dart';

part 'server_config_view_model.g.dart';

/// 服务器配置状态
class ServerConfigState {
  final Server? server;
  final bool isLoading;
  final String? error;

  const ServerConfigState({this.server, this.isLoading = false, this.error});

  ServerConfigState copyWith({Server? server, bool? isLoading, String? error}) {
    return ServerConfigState(
      server: server ?? this.server,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

/// 服务器配置 Notifier - 对应原 Android 项目的 ServerConfigViewModel
///
/// 原来是 family provider（`StateNotifierProvider.family<..., int?>`）。
/// 注解式 family 的写法是让 `build()` 直接接收 family 参数。
@Riverpod(keepAlive: true)
class ServerConfigViewModel extends _$ServerConfigViewModel {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  ServerConfigState build(int? id) {
    // 原 provider 在 id != null 时构造后立刻 init(id)；
    // build() 期间不允许读写 state，延迟到下一个 microtask
    if (id != null) {
      unawaited(Future.microtask(() {
        unawaited(init(id));
      }));
    }
    return const ServerConfigState();
  }

  /// 初始化服务器配置
  Future<void> init(int? id) async {
    // 如果 server 不为空，可能是旋转屏幕界面重新创建，不用更新数据
    if (state.server != null) return;

    state = state.copyWith(isLoading: true, error: null);

    try {
      Server? server;
      if (id != null) {
        server = await _appDb.serverDao.get(id);
      } else {
        server = Server();
      }

      state = state.copyWith(server: server, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('load_server_config_failed_arg', [e]),
        isLoading: false,
      );
    }
  }

  /// 保存服务器配置
  Future<void> save(Server server) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      // 删除旧配置
      if (state.server != null) {
        await _appDb.serverDao.deleteServer(server: state.server!);
      }

      // 保存新配置
      await _appDb.serverDao.insertServer(server: server);

      state = state.copyWith(server: server, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('save_error_arg', [e]),
        isLoading: false,
      );
      rethrow;
    }
  }
}
