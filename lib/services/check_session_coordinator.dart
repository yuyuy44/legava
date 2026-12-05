/// 校验会话协调器
///
/// 统一 UI、Web API、MCP 三条入口的会话标识与停止归属语义。
/// `Debug` 仍是唯一的会话状态源；这里不重复保存 isChecking/sessionId，
/// 只负责把“哪一次请求拥有哪个会话”收敛成一组可复用方法。
library;

import 'dart:convert';
import 'dart:math';

import '../data/entities/book_source_part.dart';
import '../models/debug.dart';
import 'check_source_service.dart';

class CheckSessionCoordinator {
  CheckSessionCoordinator._();

  /// 进程级 token 前缀：区分本进程会话与重启前的旧 token。
  static final String processToken = _randomToken();

  static String _randomToken() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// 申请校验会话；`Debug` 的闸门仍负责调试/校验互斥。
  static int? acquire() => Debug.tryStartCheckSession();

  /// 启动已申请的会话。
  ///
  /// 失败时只结束本次会话，不影响其它入口；服务内部若已结束会返回 false。
  static bool start(List<BookSourcePart> sources, {required int session}) {
    final started = CheckSourceService().start(sources, sessionId: session);
    if (!started) {
      Debug.finishChecking(session);
    }
    return started;
  }

  /// 当前会话 token；无进行中的校验时返回 null。
  static String? currentToken() {
    final session = Debug.currentCheckSession();
    return session == null ? null : tokenFor(session);
  }

  static String tokenFor(int session) => '$processToken:$session';

  /// 校验 token 是否属于本进程，并返回其中携带的会话 id。
  static int? sessionFromToken(String? token) {
    if (token == null || token.isEmpty) return null;
    final prefix = '$processToken:';
    if (!token.startsWith(prefix)) return null;
    return int.tryParse(token.substring(prefix.length));
  }

  /// 会话是否仍由本工具/页面持有。
  static bool owns(int session) => Debug.currentCheckSession() == session;

  /// 停止指定会话，但绝不停止其它入口发起的校验。
  static bool stop(int session) {
    if (!owns(session)) return false;
    final service = CheckSourceService();
    if (service.isRunning) {
      service.stop();
    } else {
      Debug.finishChecking(session);
    }
    return true;
  }

  /// 异常收尾：服务已接管则 stop，否则只结束会话令牌。
  static void abandon(int session) {
    if (!owns(session)) return;
    final service = CheckSourceService();
    if (service.isRunning) {
      service.stop();
    } else {
      Debug.finishChecking(session);
    }
  }
}
