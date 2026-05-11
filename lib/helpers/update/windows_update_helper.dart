/// Windows 更新助手
///
/// Windows 下载 EXE/MSI 并提示用户手动安装
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

/// Windows 更新助手
class WindowsUpdateHelper {
  /// 下载并引导安装
  ///
  /// Windows 没有统一的安装机制，需要用户手动运行安装程序
  static Future<void> downloadAndGuideInstall(
    String url,
    String fileName,
  ) async {
    try {
      // 步骤 1: 下载 EXE/MSI
      final filePath = await _downloadInstaller(url, fileName);

      // 步骤 2: 提示用户手动安装
      print('安装包已下载: $filePath');
      print('请双击文件进行安装');

      // 可选：自动打开文件所在目录
      await _openFolder(filePath);

      throw Exception(
        '安装包已下载到:\n$filePath\n\n'
        '请手动双击文件进行安装',
      );
    } catch (e) {
      throw Exception('Windows 更新失败: $e');
    }
  }

  /// 下载安装包
  static Future<String> _downloadInstaller(String url, String fileName) async {
    try {
      // 获取应用支持目录
      final dir = await getApplicationSupportDirectory();
      final filePath = '${dir.path}\\$fileName';

      // 使用 Dio 下载文件
      final dio = Dio();
      await dio.download(
        url,
        filePath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            final progress = (received / total * 100).toStringAsFixed(0);
            print('下载进度: $progress%');
          }
        },
      );

      print('安装包下载完成: $filePath');
      return filePath;
    } catch (e) {
      throw Exception('安装包下载失败: $e');
    }
  }

  /// 打开文件所在目录
  static Future<void> _openFolder(String filePath) async {
    try {
      // Windows: 使用 explorer 打开文件夹
      final folderPath = filePath.substring(0, filePath.lastIndexOf('\\'));
      await Process.run('explorer', [folderPath]);
    } catch (e) {
      print('无法打开文件夹: $e');
    }
  }
}
