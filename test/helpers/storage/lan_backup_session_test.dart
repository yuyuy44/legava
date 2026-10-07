import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/storage/lan_backup_cipher.dart';
import 'package:legava/helpers/storage/lan_backup_descriptor.dart';
import 'package:legava/helpers/storage/lan_backup_session.dart';
import 'package:legava/helpers/storage/lan_backup_transport.dart';
import 'package:path/path.dart' as p;

/// 造一个合法的最小备份 zip（receive 末尾会校验它）
Uint8List buildZip() {
  final archive = Archive();
  final content = Uint8List.fromList(utf8.encode('{"books":[]}'));
  archive.addFile(ArchiveFile('books.json', content.length, content));
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('lan_session_test');
  });

  tearDown(() {
    try {
      root.deleteSync(recursive: true);
    } catch (_) {}
  });

  /// 建目录并写入待发送的备份文件
  Future<String> prepareBackupFile(String name, [Uint8List? bytes]) async {
    final dir = Directory(p.join(root.path, name))..createSync();
    final file = File(p.join(dir.path, 'backup.zip'));
    await file.writeAsBytes(bytes ?? buildZip());
    return file.path;
  }

  const bigSpace = 1 << 40;

  group('prepare', () {
    test('生成描述、加密文件并删除明文', () async {
      final backupPath = await prepareBackupFile('send');

      final session = await LanBackupTransfer.prepare(
        backupFilePath: backupPath,
        deviceName: '测试设备',
        hosts: const ['192.168.1.50'],
        freeSpaceOf: (_) async => bigSpace,
      );
      addTearDown(session.close);

      // 明文必须已删除
      expect(await File(backupPath).exists(), isFalse);

      final enc = File(p.join(session.directory, 'backup.enc'));
      expect(await enc.exists(), isTrue);

      // 描述与实际文件一致
      final encBytes = await enc.readAsBytes();
      expect(session.descriptor.size, encBytes.length);
      expect(session.descriptor.sha256, LanBackupHex.sha256Hex(encBytes));
      expect(session.descriptor.deviceName, '测试设备');
      expect(session.descriptor.port, greaterThanOrEqualTo(1024));
      expect(session.descriptor.token.length, 32);
    });

    test('密文可用描述里的密钥还原为原文', () async {
      final zip = buildZip();
      final backupPath = await prepareBackupFile('send2', zip);

      final session = await LanBackupTransfer.prepare(
        backupFilePath: backupPath,
        deviceName: '',
        hosts: const ['192.168.1.50'],
        freeSpaceOf: (_) async => bigSpace,
      );
      addTearDown(session.close);

      final encBytes =
          await File(p.join(session.directory, 'backup.enc')).readAsBytes();
      final restored = LanBackupCipher.decrypt(
        encBytes,
        LanBackupHex.decode(session.descriptor.key, expectedLength: 64),
        LanBackupHex.decode(session.descriptor.iv, expectedLength: 24),
        session.descriptor.token,
      );
      expect(restored, zip);
    });

    test('设备名超 80 字会截断', () async {
      final backupPath = await prepareBackupFile('send3');
      final session = await LanBackupTransfer.prepare(
        backupFilePath: backupPath,
        deviceName: '设' * 100,
        hosts: const ['192.168.1.50'],
        freeSpaceOf: (_) async => bigSpace,
      );
      addTearDown(session.close);
      expect(session.descriptor.deviceName.length, 80);
    });

    test('备份文件不存在则失败', () async {
      expect(
        () => LanBackupTransfer.prepare(
          backupFilePath: p.join(root.path, 'none.zip'),
          deviceName: '',
          hosts: const ['192.168.1.50'],
        ),
        throwsA(
          isA<LanBackupTransferException>().having(
            (e) => e.message,
            'message',
            '备份文件不存在',
          ),
        ),
      );
    });

    test('无可用局域网地址则失败', () async {
      final backupPath = await prepareBackupFile('send4');
      expect(
        () => LanBackupTransfer.prepare(
          backupFilePath: backupPath,
          deviceName: '',
          hosts: const [],
        ),
        throwsA(
          isA<LanBackupTransferException>().having(
            (e) => e.message,
            'message',
            '未找到可用的局域网地址',
          ),
        ),
      );
    });

    test('空间不足则失败并清掉临时目录', () async {
      final backupPath = await prepareBackupFile('send5');
      final dir = p.dirname(backupPath);
      Object? error;
      try {
        await LanBackupTransfer.prepare(
          backupFilePath: backupPath,
          deviceName: '',
          hosts: const ['192.168.1.50'],
          freeSpaceOf: (_) async => 0,
        );
      } catch (e) {
        error = e;
      }
      expect(error, isA<LanBackupTransferException>());
      expect((error! as LanBackupTransferException).message, '存储空间不足');
      expect(await Directory(dir).exists(), isFalse);
    });

    test('close 会删除临时目录', () async {
      final backupPath = await prepareBackupFile('send6');
      final session = await LanBackupTransfer.prepare(
        backupFilePath: backupPath,
        deviceName: '',
        hosts: const ['192.168.1.50'],
        freeSpaceOf: (_) async => bigSpace,
      );
      final dir = session.directory;
      await session.close();
      expect(await Directory(dir).exists(), isFalse);
    });
  });

  group('validateBackupArchive', () {
    test('返回解压后总大小', () async {
      final file = File(p.join(root.path, 'ok.zip'));
      await file.writeAsBytes(buildZip());
      final total = await LanBackupTransfer.validateBackupArchive(file.path);
      expect(total, greaterThan(0));
    });

    test('空压缩包被拒', () async {
      final file = File(p.join(root.path, 'empty.zip'));
      await file.writeAsBytes(Uint8List.fromList(ZipEncoder().encode(Archive())));
      expect(
        () => LanBackupTransfer.validateBackupArchive(file.path),
        throwsA(
          isA<LanBackupTransferException>().having(
            (e) => e.message,
            'message',
            '备份压缩包为空',
          ),
        ),
      );
    });

    test('条目过多被拒', () async {
      final file = File(p.join(root.path, 'many.zip'));
      await file.writeAsBytes(buildZip());
      expect(
        () => LanBackupTransfer.validateBackupArchive(file.path, maxEntries: 0),
        throwsA(
          isA<LanBackupTransferException>().having(
            (e) => e.message,
            'message',
            '备份条目过多',
          ),
        ),
      );
    });

    test('解压后过大被拒', () async {
      final file = File(p.join(root.path, 'big.zip'));
      await file.writeAsBytes(buildZip());
      expect(
        () => LanBackupTransfer.validateBackupArchive(file.path, maxBytes: 0),
        throwsA(
          isA<LanBackupTransferException>().having(
            (e) => e.message,
            'message',
            '备份解压后过大',
          ),
        ),
      );
    });

    test('文件不存在被拒', () async {
      expect(
        () => LanBackupTransfer.validateBackupArchive(
          p.join(root.path, 'nope.zip'),
        ),
        throwsA(isA<LanBackupTransferException>()),
      );
    });
  });

  group('resolveArchiveEntryFile（zip slip 防护）', () {
    test('正常相对路径放行', () {
      final resolved = LanBackupTransfer.resolveArchiveEntryFile(
        p.join(root.path, 'validation'),
        'books/books.json',
      );
      expect(p.isWithin(p.canonicalize(p.join(root.path, 'validation')), resolved),
          isTrue);
    });

    test('含 ../ 的越界路径被拒', () {
      expect(
        () => LanBackupTransfer.resolveArchiveEntryFile(
          p.join(root.path, 'validation'),
          '../../etc/passwd',
        ),
        throwsA(isA<LanBackupTransferException>()),
      );
    });

    test('绝对路径被拒', () {
      expect(
        () => LanBackupTransfer.resolveArchiveEntryFile(
          p.join(root.path, 'validation'),
          p.absolute('/etc/passwd'),
        ),
        throwsA(isA<LanBackupTransferException>()),
      );
    });
  });

  group('完整收发往返', () {
    test('prepare 后 receive 能还原出同一个 zip', () async {
      // 需要本机真实私网地址：描述层强制要求私网，回环地址会被拒
      final self = await LanBackupTransfer.localSiteLocalAddresses();
      if (self.isEmpty) {
        markTestSkipped('本机没有可用的私网地址，跳过端到端用例');
        return;
      }

      final zip = buildZip();
      final backupPath = await prepareBackupFile('roundtrip', zip);
      final session = await LanBackupTransfer.prepare(
        backupFilePath: backupPath,
        deviceName: '发送端',
        freeSpaceOf: (_) async => bigSpace,
      );

      final received = await LanBackupTransfer.receive(
        qrText: session.qrText,
        cacheDirectory: root.path,
        client: LanBackupClient(
          connectTimeout: const Duration(seconds: 5),
        ),
        freeSpaceOf: (_) async => bigSpace,
      );
      addTearDown(session.close);

      expect(await File(received.file).readAsBytes(), zip);
      expect(received.uncompressedBytes, greaterThan(0));
      expect(received.descriptor.deviceName, '发送端');
    }, skip: false);

    test('二维码无效则失败', () async {
      expect(
        () => LanBackupTransfer.receive(
          qrText: 'not a qr',
          cacheDirectory: root.path,
        ),
        throwsA(isA<Object>()),
      );
    });

    test('过期的会话被拒', () async {
      final old = DateTime.now().millisecondsSinceEpoch - 10 * 60 * 1000;
      final stale = LanBackupDescriptor(
        hosts: const ['192.168.1.50'],
        port: 8080,
        token: 'aa' * 16,
        key: 'bb' * 32,
        iv: 'cc' * 12,
        size: 100,
        sha256: 'dd' * 32,
        expiresAt: old,
      );
      expect(
        () => LanBackupTransfer.receive(
          qrText: stale.toQrText(),
          cacheDirectory: root.path,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
