/// CrashHandler 的「异常吸收」判据测试
///
/// 覆盖评审文档「待办 4」的修复点：quickjs_engine 的 `enableXhr()` 用
/// `pendingCalls.forEach((e) async {...})` 发请求，异步回调里的异常无人接管，
/// 会冒泡到根 zone 被 `PlatformDispatcher.onError` 接住。修复前，书源 JS 里
/// `fetch()` 一个不可达主机会让 App 把自己标记成"崩溃过"
/// （`LocalConfig.appCrash = true`），下次启动走进崩溃恢复流程——
/// 用户看到的现象是"用着用着被重置了"。
///
/// 这里直接断言 `shouldAbsorb`（纯函数），比"起一个服务再制造网络故障"
/// 稳定得多。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:legava/helpers/crash_handler.dart';

/// Android 特有异常：Dart 里没有对应类型，生产代码按运行时类型名匹配，
/// 所以测试也要造一个**同名**类。
class CannotDeliverBroadcastException implements Exception {}

/// 同上：Android 的 SecurityException 在 Dart 侧没有类型。
class SecurityException implements Exception {
  SecurityException(this.message);

  final String message;

  @override
  String toString() => 'SecurityException: $message';
}

void main() {
  // crash_handler 间接依赖 Flutter 全局对象（navigatorKey 等），先初始化 binding
  TestWidgetsFlutterBinding.ensureInitialized();

  final handler = CrashHandler();

  group('网络类异常：一律吸收，不算崩溃', () {
    test('dart:io 的 SocketException（DNS 失败 / 连接被拒）', () {
      expect(
        handler.shouldAbsorb(const SocketException('Failed host lookup')),
        isTrue,
      );
    });

    test('package:http 的 ClientException（包装了底层 SocketException）', () {
      expect(
        handler.shouldAbsorb(http.ClientException('Connection closed')),
        isTrue,
      );
    });

    test('TLS 握手失败', () {
      expect(
        handler.shouldAbsorb(const HandshakeException('bad certificate')),
        isTrue,
      );
      expect(handler.shouldAbsorb(const TlsException('tls error')), isTrue);
    });

    test('HttpException', () {
      expect(handler.shouldAbsorb(const HttpException('404')), isTrue);
    });

    test('TimeoutException', () {
      expect(handler.shouldAbsorb(TimeoutException('timeout')), isTrue);
    });

    test('WebSocketException', () {
      expect(
        handler.shouldAbsorb(const WebSocketException('socket closed')),
        isTrue,
      );
    });

    test('判据是类型名而不是消息文本——换任何消息都照样吸收', () {
      expect(
        handler.shouldAbsorb(
          const SocketException('来自 quickjs XHR 的未捕获异常'),
        ),
        isTrue,
      );
    });
  });

  group('Android 特有异常', () {
    test('CannotDeliverBroadcastException 吸收', () {
      expect(
        handler.shouldAbsorb(CannotDeliverBroadcastException()),
        isTrue,
      );
    });

    test('SecurityException 只有命中权限字符串才吸收', () {
      expect(
        handler.shouldAbsorb(
          SecurityException('xxx OBSERVE_GRANT_REVOKE_PERMISSIONS yyy'),
        ),
        isTrue,
      );
      expect(
        handler.shouldAbsorb(SecurityException('other permission')),
        isFalse,
      );
    });
  });

  group('WebView/Pigeon 销毁清理异常', () {
    test('webview_all finalizer 的 removeStrongReference channel-error 吸收', () {
      expect(
        handler.shouldAbsorb(
          PlatformException(
            code: 'channel-error',
            message:
                'Unable to establish connection on channel: '
                '"com.abandoft.pigeon.webview_all_wkwebview.'
                'PigeonInternalInstanceManager.removeStrongReference"',
          ),
        ),
        isTrue,
      );
    });

    test('其它 channel-error 不被误吸收', () {
      expect(
        handler.shouldAbsorb(
          PlatformException(
            code: 'channel-error',
            message: 'Unable to establish connection on channel: "foo"',
          ),
        ),
        isFalse,
      );
    });
  });

  group('真正的崩溃：不能被吸收', () {
    test('普通 Exception / StateError / ArgumentError', () {
      expect(handler.shouldAbsorb(Exception('boom')), isFalse);
      expect(handler.shouldAbsorb(StateError('bad state')), isFalse);
      expect(handler.shouldAbsorb(ArgumentError('bad arg')), isFalse);
    });

    test('OutOfMemoryError 仍是崩溃（吸收它会丢掉现场）', () {
      expect(handler.shouldAbsorb(const OutOfMemoryError()), isFalse);
    });

    test('只是消息里带网络字样也不算数——避免误吸收', () {
      expect(
        handler.shouldAbsorb(Exception('SocketException: 假装是网络错误')),
        isFalse,
      );
    });
  });
}
