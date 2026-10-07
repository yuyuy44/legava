/// 局域网备份的会话编排：发送端准备、接收端落地
///
/// 对应原项目: help/storage/LanBackupTransfer.kt Line 95-181
/// （prepare / receive）
///
/// 这一层把数据层、加解密层、传输层串起来，并负责**失败时的清理**：
/// 上游在任一环节出错都会停服务并递归删除临时目录，避免留下明文备份。
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import 'package:legava/utils/system_utils.dart'; // SystemUtils

import 'lan_backup_cipher.dart';
import 'lan_backup_descriptor.dart';
import 'lan_backup_transport.dart';

/// 一次发送会话（对应原项目 LanBackupSession）
class LanBackupSession {
  LanBackupSession({
    required this.descriptor,
    required this.server,
    required this.directory,
  });

  final LanBackupDescriptor descriptor;
  final LanBackupServer server;

  /// 会话拥有的临时目录（含 backup.enc），关闭时会一并删除
  final String directory;

  /// 二维码内容
  String get qrText => descriptor.toQrText();

  /// 停止服务并删除临时目录
  Future<void> close() async {
    await server.stop();
    final dir = Directory(directory);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }
}

/// 局域网备份的编排入口（对应原项目 internal object LanBackupTransfer）
class LanBackupTransfer {
  const LanBackupTransfer._();

  /// 供 prepare / receive 使用的磁盘空间查询实现
  ///
  /// 查不到可用空间时返回极大值以**跳过检查**：只有 Android 实现了原生查询，
  /// 若此时返回 0，局域网备份在其它平台上会直接不可用。
  static Future<int> freeSpaceOf(String path) async {
    final free = await SystemUtils.freeSpaceBytes(path);
    return free ?? 0x3FFFFFFFFFFFFFFF;
  }

  /// 取本机私网 IPv4 地址，最多 8 个（对应原项目 prepare Line 100-105）
  ///
  /// 只保留私网地址：这是描述层校验的硬性要求，也避免把公网地址写进二维码。
  static Future<List<String>> localSiteLocalAddresses() async {
    final result = <String>[];
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          final host = addr.address;
          if (LanBackupDescriptor.isSiteLocalAddress(host) &&
              !result.contains(host)) {
            result.add(host);
          }
        }
      }
    } catch (_) {
      // 取不到网卡信息时返回空表，由调用方报"未找到可用的局域网地址"
    }
    return result.take(8).toList();
  }

  /// 准备发送会话（对应原项目 prepare Line 95-149）
  ///
  /// 流程：生成一次性密钥 → 加密备份 → **删除明文备份** → 起服务 → 生成描述。
  /// 任一环节失败都会停服务并删除临时目录，不会留下明文。
  static Future<LanBackupSession> prepare({
    required String backupFilePath,
    required String deviceName,
    List<String>? hosts,
    int? now,
    Future<int> Function(String path)? freeSpaceOf,
  }) async {
    final backupFile = File(backupFilePath);
    if (!await backupFile.exists()) {
      throw const LanBackupTransferException('备份文件不存在');
    }
    final directory = p.dirname(backupFilePath);
    final current = now ?? DateTime.now().millisecondsSinceEpoch;

    final addresses = hosts ?? await localSiteLocalAddresses();
    if (addresses.isEmpty) {
      throw const LanBackupTransferException('未找到可用的局域网地址');
    }

    LanBackupServer? server;
    try {
      final plainLength = await backupFile.length();
      // 加密会多出 16 字节 GCM 标签，故明文上限要减 16
      if (plainLength < 1 ||
          plainLength >
              LanBackupProtocol.maxEncryptedBytes -
                  LanBackupCipher.macBits ~/ 8) {
        throw const LanBackupTransferException('备份文件超过局域网传输上限');
      }
      final free = await (freeSpaceOf?.call(directory) ??
          Future.value(1 << 62));
      if (free < plainLength + 16 + LanBackupProtocol.minFreeSpaceBytes) {
        throw const LanBackupTransferException('存储空间不足');
      }

      final key = LanBackupHex.randomBytes(LanBackupCipher.keyBytes);
      final iv = LanBackupHex.randomBytes(LanBackupCipher.ivBytes);
      final token = LanBackupHex.encode(
        LanBackupHex.randomBytes(16),
      ); // 16 字节 → 32 位十六进制
      final expiresAt = current + LanBackupProtocol.sessionMs;

      final encryptedFile = File(p.join(directory, 'backup.enc'));
      final plain = await backupFile.readAsBytes();
      await encryptedFile
          .writeAsBytes(LanBackupCipher.encrypt(plain, key, iv, token));

      // 明文备份必须删掉：留在磁盘上等于白加密
      await backupFile.delete();

      final encryptedLength = await encryptedFile.length();
      if (encryptedLength < 17 ||
          encryptedLength > LanBackupProtocol.maxEncryptedBytes) {
        throw const LanBackupTransferException('备份文件超过局域网传输上限');
      }

      final activeServer = LanBackupServer(
        file: encryptedFile.path,
        token: token,
        expiresAt: expiresAt,
      );
      await activeServer.start();
      server = activeServer;

      final descriptor = LanBackupDescriptor(
        hosts: addresses,
        port: activeServer.port,
        token: token,
        key: LanBackupHex.encode(key),
        iv: LanBackupHex.encode(iv),
        size: encryptedLength,
        sha256: LanBackupHex.sha256Hex(await encryptedFile.readAsBytes()),
        deviceName: deviceName.length > 80
            ? deviceName.substring(0, 80)
            : deviceName,
        expiresAt: expiresAt,
      );
      descriptor.validate(now: current);

      return LanBackupSession(
        descriptor: descriptor,
        server: activeServer,
        directory: directory,
      );
    } catch (error) {
      await server?.stop();
      final dir = Directory(directory);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
      if (error is LanBackupTransferException) rethrow;
      throw LanBackupTransferException('准备局域网备份失败', error);
    }
  }

  /// 接收并落地备份（对应原项目 receive Line 151-181）
  ///
  /// 流程：解析二维码 → 下载密文 → 解密 → 校验压缩包 → 返回。
  /// 失败会删除整个接收目录，不留残片。
  static Future<ReceivedLanBackup> receive({
    required String qrText,
    required String cacheDirectory,
    LanBackupClient? client,
    int? now,
    Future<int> Function(String path)? freeSpaceOf,
    void Function(int received, int total)? onProgress,
    FutureOr<bool> Function()? isCancelled,
  }) async {
    final descriptor = LanBackupDescriptor.decode(qrText, now: now);
    final directory = p.join(
      cacheDirectory,
      'lan_backup',
      'receive',
      _randomId(),
    );
    final dir = Directory(directory);
    await dir.create(recursive: true);
    if (!await dir.exists()) {
      throw const LanBackupTransferException('无法创建接收目录');
    }

    try {
      // 密文 + 解密后的 zip 同时存在，故按两倍算
      final required = descriptor.size * 2 + LanBackupProtocol.minFreeSpaceBytes;
      final free = await (freeSpaceOf?.call(directory) ?? Future.value(1 << 62));
      if (free < required) {
        throw const LanBackupTransferException('存储空间不足');
      }

      final encryptedFile = File(p.join(directory, 'backup.enc'));
      final zipFile = File(p.join(directory, 'backup.zip'));

      await (client ?? LanBackupClient()).download(
        descriptor: descriptor,
        outputPath: encryptedFile.path,
        onProgress: onProgress,
        isCancelled: isCancelled,
      );

      final encrypted = await encryptedFile.readAsBytes();
      await zipFile.writeAsBytes(
        LanBackupCipher.decrypt(
          encrypted,
          LanBackupHex.decode(descriptor.key, expectedLength: 64),
          LanBackupHex.decode(descriptor.iv, expectedLength: 24),
          descriptor.token,
        ),
      );

      final uncompressedBytes = await validateBackupArchive(zipFile.path);
      await encryptedFile.delete();

      return ReceivedLanBackup(
        descriptor: descriptor,
        file: zipFile.path,
        uncompressedBytes: uncompressedBytes,
      );
    } catch (error) {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
      if (error is LanBackupTransferException) rethrow;
      throw LanBackupTransferException('接收局域网备份失败', error);
    }
  }

  /// 校验备份压缩包（对应原项目 validateBackupArchive Line 266-295）
  ///
  /// 解压前先做三件事：限制条目数、限制解压后总大小、拒绝路径穿越。
  /// 这三项都是防恶意压缩包（zip bomb / zip slip）的必要措施。
  static Future<int> validateBackupArchive(
    String filePath, {
    int maxEntries = LanBackupProtocol.maxEntries,
    int maxBytes = LanBackupProtocol.maxUncompressedBytes,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const LanBackupTransferException('备份文件不存在');
    }
    final bytes = await file.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    var entryCount = 0;
    var totalBytes = 0;
    for (final entry in archive) {
      entryCount++;
      if (entryCount > maxEntries) {
        throw const LanBackupTransferException('备份条目过多');
      }
      resolveArchiveEntryFile('validation', entry.name);
      if (!entry.isFile) continue;
      totalBytes += entry.size;
      if (totalBytes > maxBytes) {
        throw const LanBackupTransferException('备份解压后过大');
      }
    }
    if (entryCount == 0) {
      throw const LanBackupTransferException('备份压缩包为空');
    }
    return totalBytes;
  }

  /// 把压缩包内的相对路径解析到目标目录内（对应原项目 resolveArchiveEntryFile）
  ///
  /// 若条目名含 `../` 或绝对路径，拼接后会跑到目标目录之外——即 zip slip
  /// 攻击。这里用规范化后的路径做包含判断，越界即拒绝。
  static String resolveArchiveEntryFile(String root, String entryName) {
    final rootPath = p.canonicalize(p.absolute(root));
    final target = p.canonicalize(p.join(rootPath, entryName));
    if (!p.isWithin(rootPath, target)) {
      throw LanBackupTransferException('备份包含非法路径: $entryName');
    }
    return target;
  }

  static String _randomId() {
    final rnd = Random.secure();
    return List.generate(
      16,
      (_) => rnd.nextInt(16).toRadixString(16),
    ).join();
  }
}
