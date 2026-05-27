import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/server.dart';

/// 服务器列表 Notifier - 对应原 Android 项目的 ServersViewModel
class ServersViewModel extends StateNotifier<List<Server>> {
  ServersViewModel() : super(const []);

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

/// Provider
final serversProvider = StateNotifierProvider<ServersViewModel, List<Server>>(
  (ref) => ServersViewModel(),
);
