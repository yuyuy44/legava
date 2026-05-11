/// ZIP 压缩工具 - 对应原项目的 ZipUtils
///
/// 功能：
/// - 压缩多个文件/目录到 ZIP 文件
/// - 解压 ZIP 文件
///
/// 使用 archive 包实现跨平台支持
library;

import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as path;

/// ZIP 压缩工具类
class ZipUtils {
  /// 压缩文件列表到 ZIP 文件
  ///
  /// 对应原项目: ZipUtils.zipFiles()
  ///
  /// [files] 要压缩的文件/目录列表
  /// [zipFile] 输出的 ZIP 文件路径
  static Future<void> zipFiles(
    List<FileSystemEntity> files,
    File zipFile,
  ) async {
    final encoder = ZipFileEncoder();
    encoder.create(zipFile.path);

    for (final entity in files) {
      if (await entity.exists()) {
        if (entity is Directory) {
          // 如果是目录，递归添加
          await encoder.addDirectory(entity);
        } else if (entity is File) {
          // 如果是文件，直接添加
          await encoder.addFile(entity);
        }
      }
    }

    await encoder.close();
  }

  /// 压缩文件列表到 ZIP 文件（简化版）
  ///
  /// [filePaths] 要压缩的文件路径列表
  /// [zipFilePath] 输出的 ZIP 文件路径
  static Future<void> zipFilesByPaths(
    List<String> filePaths,
    String zipFilePath,
  ) async {
    final files = filePaths.map((p) => File(p)).toList();
    final zipFile = File(zipFilePath);
    await zipFiles(files, zipFile);
  }

  /// 解压 ZIP 文件
  ///
  /// [zipFilePath] ZIP 文件路径
  /// [outputDir] 输出目录
  static Future<void> unzip(String zipFilePath, String outputDir) async {
    final bytes = await File(zipFilePath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    final outputDirectory = Directory(outputDir);
    if (!await outputDirectory.exists()) {
      await outputDirectory.create(recursive: true);
    }

    for (final file in archive) {
      final filename = file.name;
      if (file.isFile) {
        final data = file.content as List<int>;
        final outputFile = File(path.join(outputDir, filename));

        // 确保父目录存在
        await outputFile.parent.create(recursive: true);
        await outputFile.writeAsBytes(data);
      } else {
        // 创建目录
        final dir = Directory(path.join(outputDir, filename));
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
      }
    }
  }
}
