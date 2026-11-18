import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:legava/constants/app_log.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/read_record.dart';
import 'package:legava/utils/app_paths.dart';
import 'package:legava/utils/md5_utils.dart';
import 'package:legava/utils/network_utils.dart';

/// 阅读记录封面快照（对应上游 `ReadRecordCoverCache`）
///
/// 书架封面由 Glide/网络缓存管理，会被淘汰或随书源变化；历史记录需要
/// 独立持有自己的副本，否则书被删/换封面后阅读记录缩略图变空白。
/// 用内容 MD5 命名 + 临时文件原子 rename，避免重复与半成品。
class ReadRecordCoverCache {
  ReadRecordCoverCache._();

  static const String directory = 'readRecordCovers';

  static final Set<String> _pending = <String>{};
  static const int _maxConcurrent = 2;
  static int _running = 0;
  static final Queue<_Request> _queue = Queue<_Request>();

  /// 请求为记录下载封面快照；失败静默，后续阅读会话可重试。
  static void request(ReadRecord record, {String? sourceOrigin}) {
    final path = record.coverUrl;
    if (path == null || path.trim().isEmpty) return;
    if (_ownedFile(path) != null) return;
    final key = '${record.deviceId}|${record.bookName}|${record.author}|$path';
    if (!_pending.add(key)) return;

    _queue.add(
      _Request(
        record: record,
        sourceOrigin: sourceOrigin,
        key: key,
      ),
    );
    _pump();
  }

  static void _pump() {
    while (_running < _maxConcurrent && _queue.isNotEmpty) {
      final req = _queue.removeFirst();
      _running++;
      unawaited(_run(req).whenComplete(() {
        _running--;
        _pending.remove(req.key);
        _pump();
      }));
    }
  }

  static Future<void> _run(_Request req) async {
    try {
      final root = await AppPaths.ensureSub(directory);
      final source = await _download(
        req.record.coverUrl!,
        req.sourceOrigin,
        root,
      );
      if (source == null) return;
      final installed = await _installPersistentCover(source, root);
      if (installed == null) return;

      // 下载期间记录可能已改封面/被删，条件更新避免写回过期快照
      await appDb.readRecordDao.updateCoverIfUnchanged(
        deviceId: req.record.deviceId,
        bookName: req.record.bookName,
        author: req.record.author,
        expected: req.record.coverUrl!,
        coverUrl: installed.path,
      );
    } catch (e) {
      AppLog().put('阅读记录封面快照失败', error: e);
    }
  }

  static Future<File?> _download(
    String url,
    String? sourceOrigin,
    String root,
  ) async {
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      final local = File(url);
      return local.isAbsolute && await local.exists() ? local : null;
    }
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url)).timeout(
        const Duration(seconds: 10),
      );
      if (sourceOrigin != null && sourceOrigin.isNotEmpty) {
        request.headers.set(
          'Referer',
          NetworkUtils.getAbsoluteURL(sourceOrigin, ''),
        );
      }
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      if (response.statusCode != 200) return null;
      final bytes = await response.fold<BytesBuilder>(
        BytesBuilder(copy: false),
        (builder, chunk) => builder..add(chunk),
      );
      final data = bytes.takeBytes();
      if (data.isEmpty) return null;
      final tmp = File(
        '$root/.${DateTime.now().microsecondsSinceEpoch}.part',
      );
      await tmp.writeAsBytes(data);
      return tmp;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  /// 内容寻址安装：MD5.cover，临时文件原子 rename
  static Future<File?> _installPersistentCover(File source, String root) async {
    try {
      if (await source.length() == 0) return null;
      final digest = await MD5Utils.md5EncodeFileStream(source);
      final target = File('$root/$digest.cover');
      if (await target.exists()) {
        await source.delete();
        return target;
      }
      final pending = File('$root/.$digest-${DateTime.now().microsecondsSinceEpoch}.part');
      await source.copy(pending.path);
      await pending.rename(target.path);
      await source.delete();
      return target;
    } catch (_) {
      return null;
    }
  }

  /// 从书架快照复制本地封面到缓存目录（对应上游 retainLocal）
  static Future<String?> retainLocal(String? path) async {
    if (path == null || path.trim().isEmpty) return path;
    if (_ownedFile(path) != null) return path;
    final source = File(path);
    if (!source.isAbsolute || !await source.exists()) return path;
    try {
      final root = await AppPaths.ensureSub(directory);
      final installed = await _installPersistentCover(source, root);
      return installed?.path ?? path;
    } catch (_) {
      return path;
    }
  }

  /// 清理未被任何阅读记录引用的快照文件（对应上游 prune）
  static Future<int> prune() async {
    try {
      final root = await AppPaths.ensureSub(directory);
      final dir = Directory(root);
      final referenced = <String>{};
      for (final record in await appDb.readRecordDao.all) {
        final owned = _ownedFile(record.coverUrl);
        if (owned != null) referenced.add(owned.path);
      }
      var deleted = 0;
      await for (final entity in dir.list()) {
        if (entity is File &&
            entity.path.endsWith('.cover') &&
            !referenced.contains(entity.path)) {
          await entity.delete();
          deleted++;
        } else if (entity is File && entity.path.endsWith('.part')) {
          await entity.delete();
          deleted++;
        }
      }
      return deleted;
    } catch (e) {
      AppLog().put('清理阅读记录封面快照失败', error: e);
      return 0;
    }
  }

  /// 判断路径是否属于本缓存目录（防误删/误判）
  static File? _ownedFile(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    final file = File(path);
    if (!file.isAbsolute) return null;
    final parent = file.uri.pathSegments.length < 2
        ? null
        : file.parent.path.replaceAll('\\', '/');
    if (parent == null) return null;
    return parent.endsWith('/$directory') ? file : null;
  }
}

class _Request {
  _Request({
    required this.record,
    required this.sourceOrigin,
    required this.key,
  });

  final ReadRecord record;
  final String? sourceOrigin;
  final String key;
}
