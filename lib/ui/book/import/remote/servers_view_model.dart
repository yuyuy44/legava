import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/server.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'servers_view_model.g.dart';

/// 服务器列表 Notifier - 对应原 Android 项目的 ServersViewModel
@Riverpod(keepAlive: true)
class ServersViewModel extends _$ServersViewModel {
  @override
  List<Server> build() => const [];

  /// 加载服务器列表
  Future<void> loadServers() async {
    try {
      final servers = await appDb.serverDao.all;
      state = servers;
    } catch (e) {
      // 错误处理由调用方负责
      rethrow;
    }
  }

  /// 删除服务器
  Future<void> delete(Server server) async {
    try {
      await appDb.serverDao.deleteServer(server: server);
      state = state.where((s) => s.id != server.id).toList();
    } catch (e) {
      // 错误处理由调用方负责
      rethrow;
    }
  }
}

