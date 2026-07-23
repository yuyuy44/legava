import 'package:flutter_riverpod/legacy.dart';
import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/entities/server.dart';
import 'package:legava_flutter/utils/app_i18n.dart';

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
class ServerConfigViewModel extends StateNotifier<ServerConfigState> {
  ServerConfigViewModel() : super(const ServerConfigState());

  /// 初始化服务器配置
  Future<void> init(int? id) async {
    // 如果 server 不为空，可能是旋转屏幕界面重新创建，不用更新数据
    if (state.server != null) return;

    state = state.copyWith(isLoading: true, error: null);

    try {
      Server? server;
      if (id != null) {
        server = await appDb.serverDao.get(id);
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
        await appDb.serverDao.deleteServer(server: state.server!);
      }

      // 保存新配置
      await appDb.serverDao.insertServer(server: server);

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

/// Provider
final serverConfigProvider =
    StateNotifierProvider.family<
      ServerConfigViewModel,
      ServerConfigState,
      int?
    >((ref, id) {
      final notifier = ServerConfigViewModel();
      if (id != null) {
        notifier.init(id);
      }
      return notifier;
    });
