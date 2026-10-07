import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/storage/lan_backup_cipher.dart';
import 'package:legava/helpers/storage/lan_backup_descriptor.dart';
import 'package:legava/helpers/storage/lan_backup_transport.dart';

/// 建一个真实的服务端 + 描述（hosts 用回环地址；validate 会拒绝回环，
/// 因此这里直接构造，不走 decode）
class _Fixture {
  _Fixture(this.dir) {
    file = File('${dir.path}/backup.enc');
  }

  final Directory dir;
  late final File file;
  LanBackupServer? server;

  static const token = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'; // 32 位

  Future<Uint8List> writeFile(List<int> bytes) async {
    await file.writeAsBytes(bytes);
    return Uint8List.fromList(bytes);
  }

  Future<LanBackupDescriptor> start({
    int? expiresAt,
    String host = '127.0.0.1',
    List<String>? hosts,
  }) async {
    final bytes = await file.readAsBytes();
    server = LanBackupServer(
      file: file.path,
      token: token,
      expiresAt: expiresAt ??
          DateTime.now().millisecondsSinceEpoch + 60 * 1000,
    );
    final port = await server!.start(address: InternetAddress.loopbackIPv4);
    return LanBackupDescriptor(
      hosts: hosts ?? [host],
      port: port,
      token: token,
      key: 'bb' * 32,
      iv: 'cc' * 12,
      size: bytes.length,
      sha256: LanBackupHex.sha256Hex(Uint8List.fromList(bytes)),
      expiresAt: server!.expiresAt,
    );
  }

  Future<void> stop() async {
    await server?.stop();
    server = null;
  }
}

void main() {
  late Directory dir;
  late _Fixture fixture;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('lan_backup_test');
    fixture = _Fixture(dir);
  });

  tearDown(() async {
    await fixture.stop();
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  final payload =
      Uint8List.fromList(utf8.encode('encrypted backup payload 加密内容'));

  group('端到端往返', () {
    test('下载内容与源文件一致', () async {
      await fixture.writeFile(payload);
      final descriptor = await fixture.start();
      final output = '${dir.path}/received.enc';

      await LanBackupClient().download(
        descriptor: descriptor,
        outputPath: output,
      );

      expect(await File(output).readAsBytes(), payload);
    });

    test('进度回调累计到声明大小', () async {
      await fixture.writeFile(payload);
      final descriptor = await fixture.start();
      final output = '${dir.path}/received.enc';
      final progress = <int>[];

      await LanBackupClient().download(
        descriptor: descriptor,
        outputPath: output,
        onProgress: (received, total) {
          expect(total, descriptor.size);
          progress.add(received);
        },
      );

      expect(progress.last, descriptor.size);
    });
  });

  group('服务端拒绝', () {
    test('令牌不符返回 404', () async {
      await fixture.writeFile(payload);
      final descriptor = await fixture.start();
      final output = '${dir.path}/received.enc';

      final wrong = LanBackupDescriptor(
        hosts: descriptor.hosts,
        port: descriptor.port,
        token: 'dddddddddddddddddddddddddddddddd',
        key: descriptor.key,
        iv: descriptor.iv,
        size: descriptor.size,
        sha256: descriptor.sha256,
        expiresAt: descriptor.expiresAt,
      );

      expect(
        () => LanBackupClient().downloadFromHost(
          descriptor: wrong,
          host: '127.0.0.1',
          outputPath: output,
        ),
        throwsA(
          isA<LanBackupTransferException>().having(
            (e) => e.message,
            'message',
            '发送设备拒绝了下载请求',
          ),
        ),
      );
    });

    test('会话过期返回 410', () async {
      await fixture.writeFile(payload);
      // expiresAt 设在过去
      final descriptor = await fixture.start(
        expiresAt: DateTime.now().millisecondsSinceEpoch - 1000,
      );
      final output = '${dir.path}/received.enc';

      expect(
        () => LanBackupClient().downloadFromHost(
          descriptor: descriptor,
          host: '127.0.0.1',
          outputPath: output,
        ),
        throwsA(
          isA<LanBackupTransferException>().having(
            (e) => e.message,
            'message',
            '传输会话已过期',
          ),
        ),
      );
    });
  });

  group('客户端校验', () {
    test('声明大小不符则失败', () async {
      await fixture.writeFile(payload);
      final descriptor = await fixture.start();
      final wrong = LanBackupDescriptor(
        hosts: descriptor.hosts,
        port: descriptor.port,
        token: descriptor.token,
        key: descriptor.key,
        iv: descriptor.iv,
        size: descriptor.size + 1, // 与 Content-Length 不一致
        sha256: descriptor.sha256,
        expiresAt: descriptor.expiresAt,
      );

      expect(
        () => LanBackupClient().downloadFromHost(
          descriptor: wrong,
          host: '127.0.0.1',
          outputPath: '${dir.path}/received.enc',
        ),
        throwsA(
          isA<LanBackupTransferException>().having(
            (e) => e.message,
            'message',
            '备份文件大小不一致',
          ),
        ),
      );
    });

    test('声明摘要不符则失败', () async {
      await fixture.writeFile(payload);
      final descriptor = await fixture.start();
      final wrong = LanBackupDescriptor(
        hosts: descriptor.hosts,
        port: descriptor.port,
        token: descriptor.token,
        key: descriptor.key,
        iv: descriptor.iv,
        size: descriptor.size,
        sha256: 'ee' * 32, // 摘要不对
        expiresAt: descriptor.expiresAt,
      );

      expect(
        () => LanBackupClient().downloadFromHost(
          descriptor: wrong,
          host: '127.0.0.1',
          outputPath: '${dir.path}/received.enc',
        ),
        throwsA(
          isA<LanBackupTransferException>().having(
            (e) => e.message,
            'message',
            '备份文件摘要不一致',
          ),
        ),
      );
    });

    test('全部主机不可达则报无法连接', () async {
      await fixture.writeFile(payload);
      final descriptor = await fixture.start();
      final unreachable = LanBackupDescriptor(
        hosts: const ['192.0.2.1'], // TEST-NET-1，必然不可达
        port: descriptor.port,
        token: descriptor.token,
        key: descriptor.key,
        iv: descriptor.iv,
        size: descriptor.size,
        sha256: descriptor.sha256,
        expiresAt: descriptor.expiresAt,
      );

      expect(
        () => LanBackupClient(
          connectTimeout: const Duration(milliseconds: 300),
        ).download(
          descriptor: unreachable,
          outputPath: '${dir.path}/received.enc',
        ),
        throwsA(
          isA<LanBackupTransferException>().having(
            (e) => e.message,
            'message',
            '无法连接发送设备',
          ),
        ),
      );
    });
  });

  group('多主机回退', () {
    test('第一个失败则尝试第二个', () async {
      await fixture.writeFile(payload);
      final descriptor = await fixture.start(
        hosts: const ['192.0.2.1', '127.0.0.1'],
      );
      final output = '${dir.path}/received.enc';

      await LanBackupClient(
        connectTimeout: const Duration(milliseconds: 300),
      ).download(descriptor: descriptor, outputPath: output);

      expect(await File(output).readAsBytes(), payload);
    });

    test('下载前删除上一次的残片', () async {
      await fixture.writeFile(payload);
      final descriptor = await fixture.start();
      final output = '${dir.path}/received.enc';
      await File(output).writeAsString('上一轮残留');

      await LanBackupClient().download(
        descriptor: descriptor,
        outputPath: output,
      );

      expect(await File(output).readAsBytes(), payload);
    });
  });

  group('常量时间比较', () {
    test('相同为真、不同为假', () {
      final a = Uint8List.fromList([1, 2, 3]);
      final b = Uint8List.fromList([1, 2, 3]);
      final c = Uint8List.fromList([1, 2, 4]);
      expect(LanBackupTransport.constantTimeEquals(a, b), isTrue);
      expect(LanBackupTransport.constantTimeEquals(a, c), isFalse);
    });

    test('长度不同为假', () {
      expect(
        LanBackupTransport.constantTimeEquals(
          Uint8List(3),
          Uint8List(4),
        ),
        isFalse,
      );
    });

    test('字符串版一致', () {
      expect(LanBackupTransport.tokensEqual('abc', 'abc'), isTrue);
      expect(LanBackupTransport.tokensEqual('abc', 'abd'), isFalse);
    });
  });
}
