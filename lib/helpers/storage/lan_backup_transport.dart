/// 局域网备份的传输层：发送端 HTTP 服务 + 接收端下载客户端
///
/// 对应原项目: help/storage/LanBackupTransfer.kt Line 324-429
/// （download / downloadFromHost 与 internal class LanBackupServer）
///
/// 上游服务端用 NanoHTTPD、客户端用 HttpURLConnection；本端用 dart:io 的
/// [HttpServer] / [HttpClient] 对应。端点、状态码、校验口径保持一致。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

import 'lan_backup_cipher.dart';
import 'lan_backup_descriptor.dart';

/// 局域网传输的公共常量与小工具
class LanBackupTransport {
  const LanBackupTransport._();

  /// 下载路径前缀
  static const String pathPrefix = '/backup/';

  /// 连接超时（对应原项目 CONNECT_TIMEOUT_MS）
  static const Duration connectTimeout = Duration(seconds: 10);

  /// 读取超时（对应原项目 READ_TIMEOUT_MS）
  static const Duration readTimeout = Duration(minutes: 5);

  /// 常量时间比较（对应原项目 tokensEqual / MessageDigest.isEqual）
  ///
  /// 令牌比较必须常量时间，否则可被逐字节计时攻击破解。长度不同会提前返回，
  /// 这点与上游一致（只泄漏长度，不泄漏内容）。
  static bool constantTimeEquals(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// 字符串版常量时间比较（先转 UTF-8 字节）
  static bool tokensEqual(String a, String b) => constantTimeEquals(
        Uint8List.fromList(utf8.encode(a)),
        Uint8List.fromList(utf8.encode(b)),
      );
}

/// 发送端的一次性 HTTP 服务（对应原项目 LanBackupServer）
///
/// 绑定到随机端口（端口 0），只服务 `GET /backup/<token>`：
/// - 方法不是 GET → 405
/// - 路径不对或令牌不符 → 404（不泄露文件是否存在）
/// - 会话过期 → 410
/// - 否则以 `application/octet-stream` 返回加密后的备份文件
class LanBackupServer {
  LanBackupServer({
    required this.file,
    required this.token,
    required this.expiresAt,
    this.now,
  });

  /// 待发送的**已加密**备份文件
  final String file;

  /// 会话令牌
  final String token;

  /// 会话过期时间（毫秒时间戳）
  final int expiresAt;

  /// 取当前时间，便于测试固定时钟
  final int Function()? now;

  HttpServer? _server;

  /// 实际监听端口（start 之后才有值）
  int get port => _server?.port ?? 0;

  bool get isRunning => _server != null;

  /// 启动并返回端口（对应原项目 NanoHTTPD(0) 的随机端口语义）
  Future<int> start({InternetAddress? address}) async {
    if (_server != null) return port;
    _server = await HttpServer.bind(address ?? InternetAddress.anyIPv4, 0);
    unawaited(
      _server!.listen(_handle, onError: (_) {}, cancelOnError: false)
          .asFuture<void>()
          .catchError((_) {}),
    );
    return port;
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    await server?.close(force: true);
  }

  int _currentMillis() =>
      now?.call() ?? DateTime.now().millisecondsSinceEpoch;

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    try {
      if (request.method != 'GET') {
        await _reject(response, HttpStatus.methodNotAllowed);
        return;
      }

      final path = request.uri.path;
      if (!path.startsWith(LanBackupTransport.pathPrefix)) {
        await _reject(response, HttpStatus.notFound);
        return;
      }
      final requestedToken =
          path.substring(LanBackupTransport.pathPrefix.length);
      if (!LanBackupTransport.tokensEqual(token, requestedToken)) {
        await _reject(response, HttpStatus.notFound);
        return;
      }
      if (_currentMillis() > expiresAt) {
        await _reject(response, HttpStatus.gone);
        return;
      }

      final source = File(file);
      if (!await source.exists()) {
        await _reject(response, HttpStatus.notFound);
        return;
      }

      final length = await source.length();
      response.statusCode = HttpStatus.ok;
      response.headers.contentType = ContentType.binary;
      response.headers.set('Cache-Control', 'no-store');
      response.headers
          .set('Content-Disposition', 'attachment; filename=backup.enc');
      response.contentLength = length;
      await response.addStream(source.openRead());
      await response.close();
    } catch (_) {
      try {
        response.statusCode = HttpStatus.internalServerError;
        await response.close();
      } catch (_) {
        // 连接可能已断开，忽略
      }
    }
  }

  Future<void> _reject(HttpResponse response, int status) async {
    response.statusCode = status;
    response.headers.contentType = ContentType.text;
    response.contentLength = 0;
    await response.close();
  }
}

/// 接收端下载客户端（对应原项目 download / downloadFromHost）
class LanBackupClient {
  LanBackupClient({
    this.httpClient,
    this.now,
    this.connectTimeout = LanBackupTransport.connectTimeout,
    this.readTimeout = LanBackupTransport.readTimeout,
  });

  /// 外部注入的客户端（便于测试）；为空时内部创建，并在结束后关闭
  final HttpClient? httpClient;
  final int Function()? now;
  final Duration connectTimeout;
  final Duration readTimeout;

  /// 按 hosts 顺序逐个尝试下载，任一成功即返回
  ///
  /// 对应原项目 Line 324-338：多网卡下每个地址都试一遍，全部失败才抛错。
  /// 每次尝试前删除输出文件，避免上一轮的残片被当成完整文件。
  Future<void> download({
    required LanBackupDescriptor descriptor,
    required String outputPath,
    void Function(int received, int total)? onProgress,
    FutureOr<bool> Function()? isCancelled,
  }) async {
    Object? lastError;
    for (final host in descriptor.hosts) {
      if (isCancelled != null && await isCancelled()) {
        throw const LanBackupTransferException('传输已取消');
      }
      final output = File(outputPath);
      if (await output.exists()) await output.delete();
      try {
        await downloadFromHost(
          descriptor: descriptor,
          host: host,
          outputPath: outputPath,
          onProgress: onProgress,
          isCancelled: isCancelled,
        );
        return;
      } catch (error) {
        if (isCancelled != null && await isCancelled()) rethrow;
        lastError = error;
      }
    }
    throw LanBackupTransferException('无法连接发送设备', lastError);
  }

  /// 从单个主机下载（对应原项目 downloadFromHost Line 340-386）
  ///
  /// 三重校验，任一不符即视为失败：
  /// 1. 响应头 Content-Length 必须等于声明大小（下载前拦截）
  /// 2. 接收过程中累计字节不得超过声明大小（防服务端发超量数据撑爆磁盘）
  /// 3. 接收完成后长度必须相等，且 SHA-256 必须一致
  Future<void> downloadFromHost({
    required LanBackupDescriptor descriptor,
    required String host,
    required String outputPath,
    void Function(int received, int total)? onProgress,
    FutureOr<bool> Function()? isCancelled,
  }) async {
    final client = httpClient ?? _createClient();
    final ownClient = httpClient == null;
    try {
      final uri = Uri.parse(
        'http://$host:${descriptor.port}'
        '${LanBackupTransport.pathPrefix}${descriptor.token}',
      );

      final request = await client
          .getUrl(uri)
          .timeout(connectTimeout, onTimeout: () =>
              throw const LanBackupTransferException('连接发送设备超时'));
      request.followRedirects = false;
      // 要求服务端不做压缩：Content-Length 才能等于文件原始大小
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');

      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw LanBackupTransferException(
          _statusMessage(response.statusCode),
        );
      }
      if (response.contentLength != descriptor.size) {
        throw const LanBackupTransferException('备份文件大小不一致');
      }

      final expected =
          LanBackupHex.decode(descriptor.sha256, expectedLength: 64);
      final digest = _DigestSink();
      final digestSink = crypto.sha256.startChunkedConversion(digest);

      final output = await File(outputPath).open(mode: FileMode.write);
      var received = 0;
      try {
        await for (final chunk in response.timeout(readTimeout)) {
          if (isCancelled != null && await isCancelled()) {
            throw const LanBackupTransferException('传输已取消');
          }
          received += chunk.length;
          if (received > descriptor.size) {
            throw const LanBackupTransferException('接收数据超过声明大小');
          }
          digestSink.add(chunk);
          await output.writeFrom(chunk);
          onProgress?.call(received, descriptor.size);
        }
      } finally {
        await output.close();
        digestSink.close();
      }

      if (received != descriptor.size) {
        throw const LanBackupTransferException('备份文件未接收完整');
      }
      final actual = Uint8List.fromList(digest.value!.bytes);
      if (!LanBackupTransport.constantTimeEquals(actual, expected)) {
        throw const LanBackupTransferException('备份文件摘要不一致');
      }
    } finally {
      if (ownClient) {
        client.close(force: true);
      }
    }
  }

  /// 不走系统代理（对应原项目 Proxy.NO_PROXY）
  ///
  /// 分两行写是必须的：级联里 `..findProxy = (_) => 'DIRECT'` 的箭头函数体
  /// 会把后面的 `..connectionTimeout` 一起吞掉。
  HttpClient _createClient() {
    final client = HttpClient()..findProxy = (Uri _) => 'DIRECT';
    client.connectionTimeout = connectTimeout;
    return client;
  }

  String _statusMessage(int status) => switch (status) {
        HttpStatus.gone => '传输会话已过期',
        HttpStatus.notFound => '发送设备拒绝了下载请求',
        _ => '发送设备拒绝了下载请求',
      };
}

/// 收集分块摘要的最终结果
///
/// 用自实现的 Sink 而非 convert 包的 AccumulatorSink，只为少引一个依赖。
class _DigestSink implements Sink<crypto.Digest> {
  crypto.Digest? value;

  @override
  void add(crypto.Digest data) => value = data;

  @override
  void close() {}
}

/// 传输失败（对应原项目 IOException / IllegalArgumentException）
class LanBackupTransferException implements Exception {
  const LanBackupTransferException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() =>
      cause == null ? message : '$message: $cause';
}
