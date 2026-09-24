import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/server.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'servers_view_model.g.dart';

/// 服务器列表 Notifier - 对应原 Android 项目的 ServersViewModel
@Riverpod(keepAlive: true)
class ServersViewModel extends _$ServersViewModel {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  List<Server> build() => const [];

  /// 加载服务器列表
  Future<void> loadServers() async {
    try {
      final servers = await _appDb.serverDao.all;
      state = servers;
    } catch (e) {
      // 错误处理由调用方负责
      rethrow;
    }
  }

  /// 删除服务器
  Future<void> delete(Server server) async {
    try {
      await _appDb.serverDao.deleteServer(server: server);
      state = state.where((s) => s.id != server.id).toList();
    } catch (e) {
      // 错误处理由调用方负责
      rethrow;
    }
  }
}

