import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive_io.dart';

/// 压缩/解压工具类 - 对应原 Android 项目的 ArchiveUtils.kt 和 ZipUtils.kt
/// 
/// 支持 ZIP、GZIP、TAR.GZ 等格式
class ArchiveUtils {
  /// 检查文件名是否为压缩包格式（对应原项目 ArchiveUtils.isArchive）
  static bool isArchive(String fileName) {
    final lowerName = fileName.toLowerCase();
    const archiveExtensions = [
      '.zip',
      '.tar',
      '.tar.gz',
      '.tgz',
      '.rar',
      '.7z',
    ];
    return archiveExtensions.any((ext) => lowerName.endsWith(ext));
  }

  /// 压缩文件或目录为 ZIP
  static Future<void> zip(String sourcePath, String zipPath) async {
    final encoder = ZipFileEncoder();
    encoder.create(zipPath);
    try {
      final source = File(sourcePath);
      if (source.existsSync()) {
        // 是文件
        await encoder.addFile(source);
      } else {
        // 是目录
        final dir = Directory(sourcePath);
        await _addDirectoryToZip(encoder, dir, '');
      }
    } finally {
      // 必须 await close 以同步释放输出文件句柄; addFile/close 均为 Future<void>,
      // 不 await 会导致 close 先于 addFile 写入执行 → 输出流关闭后写入 → errno 5。
      try {
        await encoder.close();
      } catch (_) {}
    }
  }

  /// 递归添加目录到 ZIP
  static Future<void> _addDirectoryToZip(
    ZipFileEncoder encoder,
    Directory dir,
    String parentPath,
  ) async {
    await for (final entity in dir.list()) {
      final relativePath = parentPath.isEmpty
          ? entity.path.split('/').last
          : '$parentPath/${entity.path.split('/').last}';

      if (entity is File) {
        await encoder.addFile(entity);
      } else if (entity is Directory) {
        await _addDirectoryToZip(encoder, entity, relativePath);
      }
    }
  }

  /// 解压 ZIP 文件
  static Future<void> unzip(String zipPath, String destPath) async {
    final bytes = await File(zipPath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    // 确保目标目录存在
    final destDir = Directory(destPath);
    if (!destDir.existsSync()) {
      destDir.createSync(recursive: true);
    }

    // 解压所有文件
    for (final file in archive) {
      final filename = file.name;
      final filePath = '$destPath/$filename';

      if (file.isFile) {
        final outFile = File(filePath);
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(file.content as List<int>);
      } else {
        await Directory(filePath).create(recursive: true);
      }
    }
  }

  /// 解压 ZIP 文件（同步版本）
  ///
  /// 与原项目对齐：`JsExtensions.unzipFile` / `unArchiveFile` 在 Rhino 里是
  /// **同步**返回路径的（`fun unArchiveFile(zipPath: String): String`），
  /// 书源写成 `var dir = java.unzipFile(path);` 拿到的是字符串。
  /// 本端若注册成异步，JS 拿到的是 Promise，后续 `getTxtInFolder(dir)` 直接失效。
  /// 解压是纯本地 IO，用同步 API 即可，无需 Future。
  static void unzipSync(String zipPath, String destPath) {
    final bytes = File(zipPath).readAsBytesSync();
    final archive = ZipDecoder().decodeBytes(bytes);

    final destDir = Directory(destPath);
    if (!destDir.existsSync()) {
      destDir.createSync(recursive: true);
    }

    for (final file in archive) {
      final filePath = '$destPath/${file.name}';

      if (file.isFile) {
        final outFile = File(filePath);
        if (!outFile.parent.existsSync()) {
          outFile.parent.createSync(recursive: true);
        }
        outFile.writeAsBytesSync(file.content as List<int>);
      } else {
        final dir = Directory(filePath);
        if (!dir.existsSync()) {
          dir.createSync(recursive: true);
        }
      }
    }
  }

  /// 压缩为 TAR.GZ
  static Future<void> tarGz(String sourcePath, String tarGzPath) async {
    final archive = Archive();

    final source = File(sourcePath);
    if (source.existsSync()) {
      // 是文件
      final bytes = await source.readAsBytes();
      archive.addFile(ArchiveFile(source.path.split('/').last, bytes.length, bytes));
    } else {
      // 是目录
      await _addDirectoryToArchive(archive, Directory(sourcePath), '');
    }

    // archive 4.x: 先编码为 tar，再 gzip 压缩
    final tarBytes = TarEncoder().encode(archive);
    final gzipped = const GZipEncoder().encode(tarBytes);
    await File(tarGzPath).writeAsBytes(gzipped);
  }

  /// 递归添加目录到 Archive
  static Future<void> _addDirectoryToArchive(
    Archive archive,
    Directory dir,
    String parentPath,
  ) async {
    await for (final entity in dir.list()) {
      final name = entity.path.split('/').last;
      final relativePath = parentPath.isEmpty ? name : '$parentPath/$name';

      if (entity is File) {
        final bytes = await entity.readAsBytes();
        archive.addFile(ArchiveFile(relativePath, bytes.length, bytes));
      } else if (entity is Directory) {
        await _addDirectoryToArchive(archive, entity, relativePath);
      }
    }
  }

  /// 解压 TAR.GZ
  static Future<void> unTarGz(String tarGzPath, String destPath) async {
    final bytes = await File(tarGzPath).readAsBytes();
    final gzipArchive = const GZipDecoder().decodeBytes(bytes);
    final archive = TarDecoder().decodeBytes(gzipArchive);

    // 确保目标目录存在
    final destDir = Directory(destPath);
    if (!destDir.existsSync()) {
      destDir.createSync(recursive: true);
    }

    // 解压所有文件
    for (final file in archive) {
      final filename = file.name;
      final filePath = '$destPath/$filename';

      if (file.isFile) {
        final outFile = File(filePath);
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(file.content as List<int>);
      } else {
        await Directory(filePath).create(recursive: true);
      }
    }
  }

  /// 获取 ZIP 文件中的文件列表
  static Future<List<String>> getZipFileList(String zipPath) async {
    final bytes = await File(zipPath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    return archive.map((file) => file.name).toList();
  }

  /// 获取文件大小（压缩前/后）
  static Future<Map<String, int>> getCompressionRatio(String sourcePath, String zipPath) async {
    final sourceSize = await _getPathSize(sourcePath);
    final zipSize = await File(zipPath).length();

    return {
      'original': sourceSize,
      'compressed': zipSize,
      'ratio': sourceSize > 0 ? ((1 - zipSize / sourceSize) * 100).round() : 0,
    };
  }

  /// 获取路径大小（文件或目录）
  static Future<int> _getPathSize(String path) async {
    final entity = FileSystemEntity.typeSync(path);
    
    if (entity == FileSystemEntityType.file) {
      return await File(path).length();
    } else if (entity == FileSystemEntityType.directory) {
      int totalSize = 0;
      final dir = Directory(path);
      await for (final entity in dir.list(recursive: true)) {
        if (entity is File) {
          totalSize += await entity.length();
        }
      }
      return totalSize;
    }
    
    return 0;
  }

  // ==================== GZIP 支持 ====================

  /// 压缩字节数组为 GZIP
  static Uint8List gzipBytes(Uint8List data) {
    const encoder = GZipEncoder();
    final compressed = encoder.encode(data);
    return Uint8List.fromList(compressed);
  }

  /// 解压 GZIP 字节数组
  static Uint8List ungzipBytes(Uint8List data) {
    const decoder = GZipDecoder();
    final decompressed = decoder.decodeBytes(data);
    return Uint8List.fromList(decompressed);
  }

  /// 压缩文件为 GZIP
  static Future<void> gzipFile(String sourcePath, String gzipPath) async {
    final file = File(sourcePath);
    final data = await file.readAsBytes();
    final compressed = gzipBytes(data);
    
    final gzipFile = File(gzipPath);
    await gzipFile.writeAsBytes(compressed);
  }

  /// 解压 GZIP 文件
  static Future<void> ungzipFile(String gzipPath, String destPath) async {
    final file = File(gzipPath);
    final data = await file.readAsBytes();
    final decompressed = ungzipBytes(data);
    
    final destFile = File(destPath);
    await destFile.writeAsBytes(decompressed);
  }

  // ==================== ZIP 高级功能 ====================

  /// 压缩字节数组为 ZIP
  static Uint8List zipBytes(Uint8List data, String fileName) {
    final archive = Archive();
    archive.addFile(ArchiveFile(fileName, data.length, data));
    
    final encoder = ZipEncoder();
    final compressed = encoder.encode(archive);
    return Uint8List.fromList(compressed);
  }

  /// 解压 ZIP 字节数组
  static Map<String, Uint8List> unzipBytes(Uint8List data) {
    final archive = ZipDecoder().decodeBytes(data);
    final result = <String, Uint8List>{};
    
    for (final file in archive) {
      if (file.isFile) {
        result[file.name] = Uint8List.fromList(file.content as List<int>);
      }
    }
    
    return result;
  }

  /// 从 ZIP 中提取指定文件
  static Future<Uint8List?> extractFileFromZip(
    String zipPath,
    String fileName,
  ) async {
    final file = File(zipPath);
    final data = await file.readAsBytes();
    final archive = ZipDecoder().decodeBytes(data);
    
    for (final f in archive) {
      if (f.name == fileName && f.isFile) {
        return Uint8List.fromList(f.content as List<int>);
      }
    }
    
    return null;
  }

  /// 批量压缩文件为 ZIP
  static Future<void> zipFiles(List<String> filePaths, String zipPath) async {
    final encoder = ZipFileEncoder();
    encoder.create(zipPath);
    try {
      for (final path in filePaths) {
        final file = File(path);
        if (file.existsSync()) {
          await encoder.addFile(file);
        }
      }
    } finally {
      // 必须 await close 以同步释放输出文件句柄 (见 zip 方法注释)
      try {
        await encoder.close();
      } catch (_) {}
    }
  }

  /// 解压 ZIP 并过滤文件
  static Future<List<String>> unzipWithFilter(
    String zipPath,
    String destPath,
    bool Function(String fileName) filter,
  ) async {
    final file = File(zipPath);
    final data = await file.readAsBytes();
    final archive = ZipDecoder().decodeBytes(data);

    final destDir = Directory(destPath);
    if (!destDir.existsSync()) {
      destDir.createSync(recursive: true);
    }

    final extractedFiles = <String>[];

    for (final f in archive) {
      if (!filter(f.name)) continue;

      final filePath = '$destPath/${f.name}';

      if (f.isFile) {
        final outFile = File(filePath);
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(f.content as List<int>);
        extractedFiles.add(filePath);
      } else {
        await Directory(filePath).create(recursive: true);
      }
    }

    return extractedFiles;
  }

  /// 解压压缩文件并返回解压后的文件列表（对应原项目 ArchiveUtils.deCompress）
  ///
  /// [archiveFile] 压缩文件
  /// [filter] 文件名过滤函数（可选）
  /// 返回解压后的 File 列表
  static Future<List<File>> deCompress(
    File archiveFile, {
    bool Function(String)? filter,
  }) async {
    final fileName = archiveFile.path.toLowerCase();
    final bytes = await archiveFile.readAsBytes();

    Archive? archive;
    if (fileName.endsWith('.zip')) {
      archive = ZipDecoder().decodeBytes(bytes);
    } else if (fileName.endsWith('.tar.gz') || fileName.endsWith('.tgz')) {
      final gzipBytes = const GZipDecoder().decodeBytes(bytes);
      archive = TarDecoder().decodeBytes(gzipBytes);
    } else if (fileName.endsWith('.tar')) {
      archive = TarDecoder().decodeBytes(bytes);
    } else {
      return [];
    }

    if (archive.isEmpty) return [];

    // 创建临时解压目录
    final tempDir = Directory(
      '${Directory.systemTemp.path}/legado_archive_${DateTime.now().millisecondsSinceEpoch}',
    );
    if (!tempDir.existsSync()) {
      tempDir.createSync(recursive: true);
    }

    final extractedFiles = <File>[];

    for (final file in archive) {
      if (!file.isFile) continue;
      final name = file.name;
      if (filter != null && !filter(name)) continue;

      final filePath = '${tempDir.path}/${name.split('/').last}';
      final outFile = File(filePath);
      await outFile.parent.create(recursive: true);
      await outFile.writeAsBytes(file.content as List<int>);
      extractedFiles.add(outFile);
    }

    return extractedFiles;
  }
}
