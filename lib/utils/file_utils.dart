import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:charset/charset.dart'; // gbk
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/utils/app_charset.dart';
import 'package:legava/utils/convert_extensions.dart'; // ConvertUtils.formatFileSize
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:intl/intl.dart';
import 'package:mime/mime.dart' as mime;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// 文件工具类 - 对应原 Android 项目的 FileUtils.kt
///
/// 严格对齐原项目方法签名（同步为主），同时保留 Flutter 特有的异步便捷方法。
/// 原项目方法采用同步实现以与 Java/Kotlin 调用方保持一致；
/// Dart 的 File/Directory API 也提供同步变体，因此本类同步方法直接调用同步 API。
class FileUtils {
  // ==================== Flutter 特有方法 ====================

  /// 获取应用文档目录
  static Future<String> getAppDocumentsPath() async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }

  /// 获取缓存目录（异步）
  static Future<String> getCachePath() async {
    final directory = await getTemporaryDirectory();
    return directory.path;
  }

  /// 缓存路径（同步版本，需先调用 [initCachePath] 初始化）
  static String? _cachedCachePath;

  /// 初始化缓存路径（在应用启动时调用）
  static Future<void> initCachePath() async {
    _cachedCachePath = await getCachePath();
  }

  /// 获取缓存路径（同步）
  static String get cachePath {
    if (_cachedCachePath == null) {
      throw StateError('FileUtils.initCachePath() must be called first');
    }
    return _cachedCachePath!;
  }

  /// 获取文件对象（同步，基于 [cachePath]）
  static File getFile(String relativePath) {
    final fullPath = path.join(cachePath, relativePath);
    return File(fullPath);
  }

  /// 检查路径是否在目录内（安全检查）
  ///
  /// ⚠️ 2026-09-25 修正：原先只做 `startsWith(dir)`，有两个绕过：
  ///   1. **前缀相同的兄弟目录**：`isInDirectory('/safe/dir_evil/x', '/safe/dir')`
  ///      返回 true——只要目录路径结尾不带分隔符，同前缀的兄弟目录都能进；
  ///   2. **`..` 穿越**：`/safe/dir/../evil/x` 开头仍是 `/safe/dir`，同样被放过。
  ///
  /// 现在先 [path.normalize] 解析掉 `..`，再要求以「目录 + 分隔符」为前缀。
  ///
  /// 唯一调用点是 `JsExtensions.getFile()`，即**书源 JS 传入路径的安全边界**，
  /// 绕过它意味着第三方书源 JS 能读到缓存目录之外的文件。
  ///
  /// 注：Windows 上路径大小写不敏感，这里未做大小写折叠——
  /// 那只会让"换个大小写访问同一目录"成立，不构成越权。
  static bool isInDirectory(String filePath, String directoryPath) {
    try {
      final file = path.normalize(File(filePath).absolute.path);
      final dir = path.normalize(Directory(directoryPath).absolute.path);
      // 目录本身不算"在目录内"
      if (file == dir) {
        return false;
      }
      final prefix = dir.endsWith(path.separator) ? dir : dir + path.separator;
      return file.startsWith(prefix);
    } catch (_) {
      return false;
    }
  }

  /// 获取文件扩展名（不含点）- Flutter 特有方法
  ///
  /// 与 [getExtension] 区别：未找到扩展名时返回空串而非原项目的 "ext"。
  static String getSuffix(String filePath) {
    final ext = path.extension(filePath);
    return ext.isNotEmpty ? ext.substring(1) : '';
  }

  /// 保存缓存文件（异步）- Flutter 特有方法
  static Future<String> saveCacheFile(String fileName, Uint8List bytes) async {
    final filePath = path.join(await getCachePath(), fileName);
    final file = File(filePath);
    await file.writeAsBytes(bytes);
    return fileName;
  }

  /// 获取缓存文件路径（异步）- Flutter 特有方法
  ///
  /// 对应原项目 CacheManager：先查文件缓存，再查数据库缓存
  static Future<String?> getCacheFilePath(String key) async {
    // 1. 查找文件缓存（对应原项目 ACache.get().getAsFile(key)）
    final cacheDir = await getCachePath();
    final file = File(path.join(cacheDir, key));
    if (await file.exists()) {
      return file.path;
    }
    // 2. 查找 flutter_cache_manager 中的缓存
    try {
      final fileInfo = await DefaultCacheManager().getFileFromCache(key);
      if (fileInfo != null) {
        return fileInfo.file.path;
      }
    } catch (_) {}
    return null;
  }

  /// 检测编码并解码 - Flutter 特有方法
  static String detectEncodingAndDecode(Uint8List bytes) {
    // 简单实现：先尝试UTF-8，失败则使用GBK
    try {
      return utf8.decode(bytes);
    } catch (_) {
      try {
        return gbk.decode(bytes.toList());
      } catch (_) {
        return latin1.decode(bytes);
      }
    }
  }

  /// 获取外部存储目录（Android）
  static Future<String?> getExternalStoragePath() async {
    try {
      final directories = await getExternalStorageDirectory();
      return directories?.path;
    } catch (e) {
      return null;
    }
  }

  // ==================== 对应原项目 FileUtils.kt 方法 ====================

  /// 创建文件（如果不存在）- 对应原项目 FileUtils.createFileIfNotExist
  ///
  /// [filePath] 文件完整路径
  /// 返回：File 对象
  static File createFileIfNotExistFromPath(String filePath) {
    final file = File(filePath);
    try {
      if (!file.existsSync()) {
        // 创建父类文件夹
        createFolderIfNotExistFromPath(file.parent.path);
        file.createSync();
      }
    } catch (e) {
      // 对应原项目 e.printOnDebug()
    }
    return file;
  }

  /// 创建文件（如果不存在）- 对应原项目 FileUtils.createFileIfNotExist(root, subDirFiles)
  ///
  /// [root] 根目录
  /// [subDirFiles] 子路径分段列表
  static File createFileIfNotExist(String root, List<String> subDirFiles) {
    final filePath = getPath(root, subDirFiles);
    return createFileIfNotExistFromPath(filePath);
  }

  /// 创建文件夹（如果不存在）- 对应原项目 FileUtils.createFolderIfNotExist(filePath)
  static Directory createFolderIfNotExistFromPath(String filePath) {
    final dir = Directory(filePath);
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  /// 创建文件夹（如果不存在）- 对应原项目 FileUtils.createFolderIfNotExist(root, subDirs)
  static Directory createFolderIfNotExist(String root, List<String> subDirs) {
    final filePath = getPath(root, subDirs);
    return createFolderIfNotExistFromPath(filePath);
  }

  /// 创建文件（覆盖已存在）- 对应原项目 FileUtils.createFileWithReplace
  ///
  /// 如果文件已存在，先删除再创建。
  static File createFileWithReplace(String filePath) {
    final file = File(filePath);
    if (!file.existsSync()) {
      // 创建父类文件夹
      createFolderIfNotExistFromPath(file.parent.path);
      file.createSync();
    } else {
      file.deleteSync();
      file.createSync();
    }
    return file;
  }

  /// 是否为本地绝对路径（兼容 POSIX 与 Windows 盘符/UNC 路径）。
  static bool isAbsolutePath(String path) {
    if (path.startsWith('/') || path.startsWith('\\')) return true;
    if (RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path)) return true;
    return false;
  }

  /// 把 `file://` URI 转为平台文件路径；非 file URI 原样返回。
  static String filePathFromUri(String path) {
    final uri = Uri.tryParse(path);
    if (uri != null && uri.isScheme('file')) return uri.toFilePath();
    return path;
  }

  /// 获取路径 - 对应原项目 FileUtils.getPath(rootPath, vararg subDirFiles)
  ///
  /// [rootPath] 根路径
  /// [subDirFiles] 子路径分段列表（对齐 Kotlin vararg）
  /// 返回：拼接后的完整路径
  ///
  /// 注意：原项目使用 `File.separator`，Flutter 使用 [Platform.pathSeparator] 以支持多平台。
  static String getPath(String rootPath, [List<String>? subDirFiles]) {
    final buffer = StringBuffer(rootPath);
    final sep = Platform.pathSeparator;
    subDirFiles?.forEach((it) {
      if (it.isNotEmpty) {
        if (!buffer.toString().endsWith(sep)) {
          buffer.write(sep);
        }
        buffer.write(it);
      }
    });
    return buffer.toString();
  }

  /// 获取 SD 卡路径 - 对应原项目 FileUtils.getSdCardPath
  ///
  /// **平台限制**: Flutter 无 Environment.getExternalStorageDirectory() 等价 API。
  /// 使用 [getExternalStoragePath] 替代（异步）。
  /// 此同步方法返回空字符串以保持调用方兼容。
  static String getSdCardPath() {
    return '';
  }

  /// 将目录分隔符统一为平台默认的分隔符，并为目录结尾添加分隔符
  /// 对应原项目 FileUtils.separator
  static String separator(String inputPath) {
    var result = inputPath;
    final sep = Platform.pathSeparator;
    // 将所有反斜杠替换为平台分隔符（原项目只替换 \）
    result = result.replaceAll('\\', sep);
    if (!result.endsWith(sep)) {
      result += sep;
    }
    return result;
  }

  /// 关闭流，忽略异常 - 对应原项目 FileUtils.closeSilently
  ///
  /// Dart 中可使用 `use` 自动管理，但保留此方法以对齐原项目 API。
  static void closeSilently(dynamic c) {
    if (c == null) return;
    try {
      if (c is IOSink) {
        unawaited(c.close());
      } else if (c is StreamSubscription) {
        unawaited(c.cancel());
      } else if (c is StreamSink) {
        unawaited(c.close());
      }
    } catch (_) {}
  }

  /// 列出指定目录下的所有子目录 - 对应原项目 FileUtils.listDirs
  ///
  /// [startDirPath] 起始目录
  /// [excludeDirs] 排除的目录名列表
  /// [sortType] 排序方式（默认按名称升序）
  static List<Directory> listDirs(
    String startDirPath, {
    List<String>? excludeDirs,
    int sortType = byNameAsc,
  }) {
    final dirList = <Directory>[];
    final startDir = Directory(startDirPath);
    if (!startDir.existsSync()) return dirList;

    final excludeNames = excludeDirs?.toSet() ?? <String>{};

    try {
      final entities = startDir.listSync();
      for (final entity in entities) {
        if (entity is Directory) {
          final name = path.basename(entity.path);
          if (!excludeNames.contains(name)) {
            dirList.add(entity.absolute);
          }
        }
      }
    } catch (_) {
      return dirList;
    }

    return sortDirectories(dirList, sortType);
  }

  /// 列出指定目录下的所有子目录及文件 - 对应原项目 FileUtils.listDirsAndFiles
  ///
  /// [startDirPath] 起始目录
  /// [allowExtensions] 允许的扩展名列表（null 表示全部）
  static List<FileSystemEntity>? listDirsAndFiles(
    String startDirPath, {
    List<String>? allowExtensions,
  }) {
    final files = listFiles(startDirPath, allowExtensions: allowExtensions);
    final dirs = listDirs(startDirPath);
    if (files == null) return null;
    return [...dirs.map((d) => d as FileSystemEntity), ...files];
  }

  /// 列出指定目录下的所有文件 - 对应原项目 FileUtils.listFiles(startDirPath, filterPattern, sortType)
  ///
  /// [startDirPath] 起始目录
  /// [filterPattern] 文件名过滤正则（null 表示不过滤）
  /// [sortType] 排序方式（默认按名称升序）
  static List<File> listFilesWithPattern(
    String startDirPath, {
    RegExp? filterPattern,
    int sortType = byNameAsc,
  }) {
    final fileList = <File>[];
    final dir = Directory(startDirPath);
    if (!dir.existsSync()) return fileList;

    try {
      final entities = dir.listSync();
      for (final entity in entities) {
        if (entity is! File) continue;
        final name = path.basename(entity.path);
        if (filterPattern == null || filterPattern.hasMatch(name)) {
          fileList.add(entity.absolute);
        }
      }
    } catch (_) {
      return fileList;
    }

    return sortFiles(fileList, sortType);
  }

  /// 列出指定目录下的所有文件 - 对应原项目 FileUtils.listFiles(startDirPath, allowExtensions)
  ///
  /// [startDirPath] 起始目录
  /// [allowExtensions] 允许的扩展名列表（null 表示全部）
  static List<File>? listFiles(
    String startDirPath, {
    List<String>? allowExtensions,
    int sortType = byNameAsc,
  }) {
    if (allowExtensions == null) {
      return listFilesWithPattern(startDirPath, sortType: sortType);
    }

    final dir = Directory(startDirPath);
    if (!dir.existsSync()) return [];

    final fileList = <File>[];
    try {
      final entities = dir.listSync();
      for (final entity in entities) {
        if (entity is! File) continue;
        final ext = getExtension(path.basename(entity.path));
        if (allowExtensions.contains(ext)) {
          fileList.add(entity.absolute);
        }
      }
    } catch (_) {
      return null;
    }

    return sortFiles(fileList, sortType);
  }

  /// 列出指定目录下的所有文件（单扩展名过滤）- 对应原项目 FileUtils.listFiles(startDirPath, allowExtension)
  static List<File>? listFilesByExtension(
    String startDirPath,
    String? allowExtension,
  ) {
    if (allowExtension == null) {
      return listFiles(startDirPath);
    }
    return listFiles(startDirPath, allowExtensions: [allowExtension]);
  }

  /// 判断文件或目录是否存在 - 对应原项目 FileUtils.exist
  static bool exist(String path) {
    return File(path).existsSync();
  }

  /// 删除文件或目录 - 对应原项目 FileUtils.delete(file, deleteRootDir)
  ///
  /// [fileOrDir] 文件或目录
  /// [deleteRootDir] 是否删除根目录本身
  static bool delete(FileSystemEntity fileOrDir, {bool deleteRootDir = false}) {
    var result = false;
    if (fileOrDir is File) {
      // 是文件
      result = _deleteResolveEBUSY(fileOrDir);
    } else if (fileOrDir is Directory) {
      // 是目录
      try {
        final entities = fileOrDir.listSync();
        if (entities.isEmpty) {
          result = deleteRootDir && _deleteResolveEBUSY(fileOrDir);
        } else {
          for (final entity in entities) {
            delete(entity, deleteRootDir: deleteRootDir);
            result = _deleteResolveEBUSY(entity);
          }
        }
        if (deleteRootDir) {
          result = _deleteResolveEBUSY(fileOrDir);
        }
      } catch (_) {
        result = false;
      }
    }
    return result;
  }

  /// 删除文件或目录 - 对应原项目 FileUtils.delete(path, deleteRootDir)
  ///
  /// [pathStr] 文件或目录路径
  /// [deleteRootDir] 是否删除根目录本身（默认 true，对齐原项目 String 重载）
  static bool deletePath(String pathStr, {bool deleteRootDir = true}) {
    final entity = File(pathStr);
    if (entity.existsSync()) {
      return delete(entity, deleteRootDir: deleteRootDir);
    }
    final dir = Directory(pathStr);
    if (dir.existsSync()) {
      return delete(dir, deleteRootDir: deleteRootDir);
    }
    return false;
  }

  /// bug: open failed: EBUSY (Device or resource busy)
  /// fix: http://stackoverflow.com/questions/11539657/open-failed-ebusy-device-or-resource-busy
  ///
  /// Before you delete a Directory or File: rename it!
  /// 对应原项目 FileUtils.deleteResolveEBUSY
  static bool _deleteResolveEBUSY(FileSystemEntity entity) {
    final newPath = '${entity.path}${DateTime.now().millisecondsSinceEpoch}';
    try {
      if (entity is File) {
        entity.renameSync(newPath);
        final renamed = File(newPath);
        renamed.deleteSync();
        return true;
      } else if (entity is Directory) {
        entity.renameSync(newPath);
        final renamed = Directory(newPath);
        renamed.deleteSync(recursive: true);
        return true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  /// 复制文件或目录 - 对应原项目 FileUtils.copy(src: File, tar: File)
  ///
  /// [src] 源
  /// [tar] 目标
  static Future<bool> copy(FileSystemEntity src, FileSystemEntity tar) async {
    try {
      if (src is File) {
        await src.copy(tar.path);
      } else if (src is Directory) {
        if (!tar.existsSync()) {
          await (tar as Directory).create(recursive: true);
        }
        await for (final entity in src.list()) {
          final targetPath = path.join(tar.path, path.basename(entity.path));
          if (entity is File) {
            await entity.copy(targetPath);
          } else if (entity is Directory) {
            await copy(entity, Directory(targetPath));
          }
        }
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 复制文件或目录 - 对应原项目 FileUtils.copy(src: String, tar: String)
  static Future<bool> copyPath(String src, String tar) async {
    final srcFile = File(src);
    if (srcFile.existsSync()) {
      return copy(srcFile, File(tar));
    }
    final srcDir = Directory(src);
    if (srcDir.existsSync()) {
      return copy(srcDir, Directory(tar));
    }
    return false;
  }

  /// 移动文件或目录 - 对应原项目 FileUtils.move(src: File, tar: File)
  static Future<bool> move(FileSystemEntity src, FileSystemEntity tar) async {
    return rename(src, tar);
  }

  /// 移动文件或目录 - 对应原项目 FileUtils.move(src: String, tar: String)
  static Future<bool> movePath(String src, String tar) async {
    return renamePath(src, tar);
  }

  /// 文件重命名 - 对应原项目 FileUtils.rename(src: File, tar: File)
  static Future<bool> rename(FileSystemEntity src, FileSystemEntity tar) async {
    try {
      await src.rename(tar.path);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 文件重命名 - 对应原项目 FileUtils.rename(oldPath, newPath)
  static Future<bool> renamePath(String oldPath, String newPath) async {
    final file = File(oldPath);
    if (file.existsSync()) {
      return rename(file, File(newPath));
    }
    final dir = Directory(oldPath);
    if (dir.existsSync()) {
      return rename(dir, Directory(newPath));
    }
    return false;
  }

  /// 读取文本文件 - 对应原项目 FileUtils.readText
  ///
  /// [filepath] 文件路径
  /// [charset] 字符集名称（默认 utf-8）
  /// 失败返回空串。
  static String readText(String filepath, {String charset = 'utf-8'}) {
    try {
      final data = readBytes(filepath);
      if (data != null) {
        return _decodeBytes(data, charset).trim();
      }
    } catch (_) {}
    return '';
  }

  /// 读取文件内容 - 对应原项目 FileUtils.readBytes
  ///
  /// 失败返回 null。
  static Uint8List? readBytes(String filepath) {
    final file = File(filepath);
    try {
      if (!file.existsSync()) return null;
      // 使用 readAsBytesSync，对应原项目的循环读取
      return file.readAsBytesSync();
    } catch (e) {
      return null;
    }
  }

  /// 保存文本内容 - 对应原项目 FileUtils.writeText
  ///
  /// [filepath] 文件路径
  /// [content] 文本内容
  /// [charset] 字符集名称（默认 utf-8）
  static bool writeText(
    String filepath,
    String content, {
    String charset = 'utf-8',
  }) {
    try {
      final bytes = _encodeString(content, charset);
      return writeBytes(filepath, bytes);
    } catch (_) {
      return false;
    }
  }

  /// 保存文件内容 - 对应原项目 FileUtils.writeBytes
  ///
  /// [filepath] 文件路径
  /// [data] 字节数据
  static bool writeBytes(String filepath, Uint8List data) {
    final file = File(filepath);
    try {
      if (!file.existsSync()) {
        file.parent.createSync(recursive: true);
        file.createSync();
      }
      final raf = file.openSync(mode: FileMode.write);
      try {
        raf.writeFromSync(data);
        return true;
      } finally {
        raf.closeSync();
      }
    } catch (e) {
      return false;
    }
  }

  /// 保存文件内容（从输入流）- 对应原项目 FileUtils.writeInputStream(file, data)
  ///
  /// [file] 目标文件
  /// [data] 输入流
  static Future<bool> writeStream(File file, Stream<List<int>> data) async {
    try {
      if (!file.existsSync()) {
        file.parent.createSync(recursive: true);
        file.createSync();
      }
      final sink = file.openWrite();
      try {
        await for (final chunk in data) {
          sink.add(chunk);
        }
        await sink.flush();
        return true;
      } finally {
        await sink.close();
      }
    } catch (e) {
      return false;
    }
  }

  /// 保存文件内容（从输入流）- 对应原项目 FileUtils.writeInputStream(filepath, data)
  static Future<bool> writeStreamToPath(
    String filepath,
    Stream<List<int>> data,
  ) async {
    return writeStream(File(filepath), data);
  }

  /// 追加文本内容 - 对应原项目 FileUtils.appendText
  ///
  /// 如果文件不存在则创建。以追加模式写入，不覆盖已有内容。
  static Future<bool> appendText(String filepath, String content) async {
    try {
      final file = File(filepath);
      if (!file.existsSync()) {
        await file.create(recursive: true);
      }
      await file.writeAsString(content, mode: FileMode.append);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 获取文件大小 - 对应原项目 FileUtils.getLength
  ///
  /// 如果文件不存在或不是文件，返回 0。
  static int getLength(String filepath) {
    final file = File(filepath);
    if (!file.existsSync()) return 0;
    try {
      final stat = file.statSync();
      if (stat.type != FileSystemEntityType.file) return 0;
      return stat.size;
    } catch (_) {
      return 0;
    }
  }

  /// 获取文件或网址的名称（包括后缀）- 对应原项目 FileUtils.getName
  ///
  /// [pathStr] 路径或 URL（可空）
  /// 返回：文件名（含扩展名），路径为 null 返回空串
  static String getName(String? pathStr) {
    if (pathStr == null) return '';
    final pos = pathStr.lastIndexOf(Platform.pathSeparator);
    // 同时兼容 URL 的 / 分隔符
    final pos2 = pathStr.lastIndexOf('/');
    final finalPos = pos > pos2 ? pos : pos2;
    return finalPos >= 0 ? pathStr.substring(finalPos + 1) : pathStr;
  }

  /// 获取文件名（不包括扩展名）- 对应原项目 FileUtils.getNameExcludeExtension
  static String getNameExcludeExtension(String pathStr) {
    try {
      final fileName = path.basename(pathStr);
      final lastIndexOf = fileName.lastIndexOf('.');
      if (lastIndexOf != -1) {
        return fileName.substring(0, lastIndexOf);
      }
      return fileName;
    } catch (e) {
      return '';
    }
  }

  /// 获取格式化后的文件大小 - 对应原项目 FileUtils.getSize
  ///
  /// 调用 [formatFileSize] 格式化 [getLength] 的结果。
  static String getSize(String filepath) {
    return formatFileSize(getLength(filepath));
  }

  /// 获取文件后缀（不包括 "."）- 对应原项目 FileUtils.getExtension
  ///
  /// 未找到扩展名时返回 "ext"（对齐原项目默认值）。
  static String getExtension(String pathOrUrl) {
    final dotPos = pathOrUrl.lastIndexOf('.');
    return dotPos >= 0 ? pathOrUrl.substring(dotPos + 1) : 'ext';
  }

  /// 获取文件的 MIME 类型 - 对应原项目 FileUtils.getMimeType
  ///
  /// Flutter 使用 `mime` 包替代 Android MimeTypeMap。
  /// 无法识别时返回 `*/*`。
  static String getMimeType(String pathOrUrl) {
    return mime.lookupMimeType(pathOrUrl) ?? '*/*';
  }

  /// 获取格式化后的文件/目录最后修改时间 - 对应原项目 FileUtils.getDateTime(path, format)
  ///
  /// [filepath] 文件路径
  /// [format] 时间格式（默认 'yyyy年MM月dd日HH:mm'，对齐原项目）
  static String getDateTime(
    String filepath, {
    String format = 'yyyy年MM月dd日HH:mm',
  }) {
    final file = File(filepath);
    return _formatDateTime(file.statSync().modified, format);
  }

  /// 获取格式化后的文件/目录最后修改时间 - 对应原项目 FileUtils.getDateTime(file, format)
  static String getDateTimeFromFile(
    File file, {
    String format = 'yyyy年MM月dd日HH:mm',
  }) {
    return _formatDateTime(file.statSync().modified, format);
  }

  /// 比较两个文件的最后修改时间 - 对应原项目 FileUtils.compareLastModified
  ///
  /// 返回：1 表示 path1 较新，-1 表示 path2 较新，0 表示相同
  static int compareLastModified(String path1, String path2) {
    final stamp1 = File(path1).statSync().modified.millisecondsSinceEpoch;
    final stamp2 = File(path2).statSync().modified.millisecondsSinceEpoch;
    if (stamp1 > stamp2) return 1;
    if (stamp1 < stamp2) return -1;
    return 0;
  }

  /// 创建多级别的目录 - 对应原项目 FileUtils.makeDirs(path)
  static bool makeDirs(String pathStr) {
    try {
      Directory(pathStr).createSync(recursive: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 创建多级别的目录 - 对应原项目 FileUtils.makeDirs(file)
  static bool makeDirsFromDir(Directory dir) {
    try {
      dir.createSync(recursive: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  // ==================== Flutter 异步便捷方法（保留向后兼容）====================

  /// 创建目录（如果不存在）- 异步便捷方法
  static Future<bool> createDirIfNotExist(String dirPath) async {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 删除文件或目录 - 异步便捷方法
  ///
  /// 内部调用同步 [deletePath] 以对齐原项目行为。
  static Future<bool> deleteFile(String filePath) async {
    return deletePath(filePath);
  }

  /// 获取文件大小 - 异步便捷方法
  ///
  /// 内部调用同步 [getLength] 以对齐原项目行为。
  static Future<int> getFileSize(String filePath) async {
    return getLength(filePath);
  }

  /// 格式化文件大小
  ///
  /// 对应原项目 `FileUtils.getSize` 里的 `ConvertUtils.formatFileSize(fileSize)`
  /// ——原项目**没有**另一套 `B/KB/MB/GB` 的写法。改前这里自己写了一份
  /// （`toStringAsFixed(2)` + 大写单位），与原项目输出完全不同：
  ///
  /// | 字节数 | 原项目 | 改前 |
  /// |---|---|---|
  /// | 1500 | `1.46 kb` | `1.46 KB`（单位不同） |
  /// | 1500000 | `1.43 M` | `1.43 MB` |
  /// | 0 | `0` | `0 B` |
  /// | 2 GiB | `2 G` | `2.00 GB`（小数位也不同） |
  ///
  /// 单位表是 `b / kb / M / G / T`（大小写不一致是原项目原文），
  /// 小数位走 `DecimalFormat("#,##0.##")`（最多两位、末尾 0 不输出）。
  static String formatFileSize(int bytes) {
    return ConvertUtils.formatFileSize(bytes);
  }

  /// 检查文件是否存在 - 异步便捷方法
  static Future<bool> fileExists(String filePath) async {
    try {
      final file = File(filePath);
      return await file.exists();
    } catch (e) {
      return false;
    }
  }

  /// 获取文件扩展名（含点）- Flutter 便捷方法
  ///
  /// 与 [getExtension] 区别：返回值含点号（如 ".jpg"），且未找到时返回空串。
  static String getFileExtension(String filePath) {
    return path.extension(filePath).toLowerCase();
  }

  /// 获取文件名（不含扩展名）- Flutter 便捷方法
  ///
  /// 与 [getNameExcludeExtension] 等价。
  static String getFileNameWithoutExtension(String filePath) {
    return path.basenameWithoutExtension(filePath);
  }

  /// 获取完整文件名 - Flutter 便捷方法
  ///
  /// 与 [getName] 等价，但不处理 URL。
  static String getFileName(String filePath) {
    return path.basename(filePath);
  }

  /// 复制文件 - 异步便捷方法
  static Future<bool> copyFile(String sourcePath, String targetPath) async {
    try {
      final source = File(sourcePath);
      if (!await source.exists()) return false;
      await source.copy(targetPath);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 复制目录（递归）- 对应原项目 FileUtils.copy(src: File, tar: File) 中的目录复制
  ///
  /// [src] 源目录
  /// [tar] 目标目录
  static Future<bool> copyDirectory(Directory src, Directory tar) async {
    return copy(src, tar);
  }

  /// 移动文件 - 异步便捷方法
  static Future<bool> moveFile(String sourcePath, String targetPath) async {
    return renamePath(sourcePath, targetPath);
  }

  /// 读取文件内容为字符串 - 异步便捷方法
  ///
  /// 与 [readText] 区别：返回 Future，且默认不裁剪空白。
  static Future<String?> readFileAsString(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return null;
      return await file.readAsString();
    } catch (e) {
      return null;
    }
  }

  /// 写入字符串到文件 - 异步便捷方法
  static Future<bool> writeStringToFile(String filePath, String content) async {
    try {
      final file = File(filePath);
      await file.writeAsString(content);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 写入字节数组到文件 - 异步便捷方法
  ///
  /// 内部调用同步 [writeBytes] 以保持行为一致。
  static Future<bool> writeBytesAsync(String filePath, Uint8List bytes) async {
    return writeBytes(filePath, bytes);
  }

  /// 读取文件为字节数组 - 异步便捷方法
  ///
  /// 与 [readBytes] 区别：返回 Future。
  static Future<Uint8List?> readBytesAsync(String filepath) async {
    try {
      final file = File(filepath);
      if (!await file.exists()) return null;
      return await file.readAsBytes();
    } catch (e) {
      return null;
    }
  }

  /// 获取目录下所有文件 - 异步便捷方法
  static Future<List<File>> getFilesInDirectory(String dirPath) async {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) return [];
      final entities = await dir.list().toList();
      return entities.whereType<File>().toList();
    } catch (e) {
      return [];
    }
  }

  /// 本应用在系统临时目录下创建的缓存目录
  ///
  /// 注意：**绝不能**删除整个系统临时目录——`getTemporaryDirectory()` 返回的
  /// 就是 Windows 的 `%TEMP%`，那里还放着 media_kit、flutter_cache_manager
  /// 等依赖的运行时文件。整体删除会让它们之后都无法写入（表现为启动即报
  /// `errno 5 拒绝访问`，且重启、重装应用都无效，因为坏的是那个目录本身）。
  static const List<String> _ownedCacheDirs = [
    'libCachedImageData',
    'video_cache',
    'shareJs',
    'readConfig',
    'acache',
  ];

  /// 清理缓存目录 - Flutter 特有方法
  ///
  /// 只清理本应用创建的缓存子目录，不碰临时目录里的其他内容。
  static Future<bool> clearCache() async {
    var ok = true;
    try {
      final tempDir = await getTemporaryDirectory();
      if (!await tempDir.exists()) return true;
      for (final name in _ownedCacheDirs) {
        final dir = Directory('${tempDir.path}/$name');
        try {
          if (await dir.exists()) {
            await dir.delete(recursive: true);
          }
        } catch (e) {
          // 单个目录被占用不该影响其余缓存，记下继续
          ok = false;
          AppLog().put('clearCache 删除 $name 失败', error: e);
        }
      }
    } catch (e) {
      return false;
    }
    return ok;
  }

  /// 获取安全的文件路径（处理特殊字符）- Flutter 特有方法
  static String getSafeFilePath(String fileName) {
    return fileName.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
  }

  // ==================== 排序常量（对应原项目 FileUtils.kt Line 106-117）====================

  /// 按名称升序
  static const int byNameAsc = 0;

  /// 按名称降序
  static const int byNameDesc = 1;

  /// 按时间升序（原项目默认为最新优先）
  static const int byTimeAsc = 2;

  /// 按时间降序
  static const int byTimeDesc = 3;

  /// 按大小升序
  static const int bySizeAsc = 4;

  /// 按大小降序
  static const int bySizeDesc = 5;

  /// 按扩展名升序
  static const int byExtensionAsc = 6;

  /// 按扩展名降序
  static const int byExtensionDesc = 7;

  // ==================== 排序工具方法 ====================

  /// 按指定方式排序文件列表 - 对应原项目 FileUtils.listFiles 中的排序逻辑
  ///
  /// [files] 待排序的文件列表
  /// [sortType] 排序类型（byNameAsc/byNameDesc/byTimeAsc 等）
  /// 返回：排序后的新列表（不修改原列表）
  static List<File> sortFiles(List<File> files, int sortType) {
    final sorted = List<File>.from(files);
    // Flutter 优化：预缓存 statSync 数据，避免排序比较器内 O(N log N)×4 次系统调用
    // 原项目 Java File.isDirectory()/length() 是轻量属性访问，Dart statSync() 每次做系统调用
    final statCache = {for (final f in sorted) f.path: f.statSync()};
    bool isDir(File f) =>
        statCache[f.path]?.type == FileSystemEntityType.directory;

    switch (sortType) {
      case byNameAsc:
        sorted.sort((f1, f2) => _compareByNameCached(f1, f2, isDir));
        break;
      case byNameDesc:
        sorted.sort((f1, f2) => _compareByNameCached(f1, f2, isDir));
        return sorted.reversed.toList();
      case byTimeAsc:
        sorted.sort((f1, f2) => _compareByTimeCached(f1, f2, isDir, statCache));
        break;
      case byTimeDesc:
        sorted.sort((f1, f2) => _compareByTimeCached(f1, f2, isDir, statCache));
        return sorted.reversed.toList();
      case bySizeAsc:
        sorted.sort((f1, f2) => _compareBySizeCached(f1, f2, isDir, statCache));
        break;
      case bySizeDesc:
        sorted.sort((f1, f2) => _compareBySizeCached(f1, f2, isDir, statCache));
        return sorted.reversed.toList();
      case byExtensionAsc:
        sorted.sort((f1, f2) => _compareByNameCached(f1, f2, isDir));
        break;
      case byExtensionDesc:
        sorted.sort((f1, f2) => _compareByNameCached(f1, f2, isDir));
        return sorted.reversed.toList();
    }
    return sorted;
  }

  /// 按指定方式排序目录列表 - 与 sortFiles 类似，但操作 Directory
  static List<Directory> sortDirectories(List<Directory> dirs, int sortType) {
    final sorted = List<Directory>.from(dirs);
    // Flutter 优化：预缓存 statSync 数据，避免排序比较器内重复系统调用
    final statCache = {for (final d in sorted) d.path: d.statSync()};

    switch (sortType) {
      case byNameAsc:
        sorted.sort(_compareDirByName);
        break;
      case byNameDesc:
        sorted.sort(_compareDirByName);
        return sorted.reversed.toList();
      case byTimeAsc:
        sorted.sort((d1, d2) => _compareDirByTimeCached(d1, d2, statCache));
        break;
      case byTimeDesc:
        sorted.sort((d1, d2) => _compareDirByTimeCached(d1, d2, statCache));
        return sorted.reversed.toList();
      case bySizeAsc:
        sorted.sort((d1, d2) => _compareDirBySizeCached(d1, d2, statCache));
        break;
      case bySizeDesc:
        sorted.sort((d1, d2) => _compareDirBySizeCached(d1, d2, statCache));
        return sorted.reversed.toList();
      case byExtensionAsc:
        sorted.sort(_compareDirByName);
        break;
      case byExtensionDesc:
        sorted.sort(_compareDirByName);
        return sorted.reversed.toList();
    }
    return sorted;
  }

  // ==================== 缓存版比较方法（Flutter 优化） ====================
  // 预缓存 statSync 结果，避免排序比较器内 O(N log N)×4 次系统调用
  // 原项目 Java File.isDirectory()/length() 是轻量属性访问，Dart statSync() 每次做系统调用

  /// 按名称比较（使用预缓存的 isDir 判断）
  static int _compareByNameCached(File f1, File f2, bool Function(File) isDir) {
    final isDir1 = isDir(f1);
    final isDir2 = isDir(f2);
    if (isDir1 && !isDir2) return -1;
    if (!isDir1 && isDir2) return 1;
    return f1.path.toLowerCase().compareTo(f2.path.toLowerCase());
  }

  /// 按时间比较（使用预缓存的 stat 数据）
  static int _compareByTimeCached(
    File f1,
    File f2,
    bool Function(File) isDir,
    Map<String, FileStat> statCache,
  ) {
    final isDir1 = isDir(f1);
    final isDir2 = isDir(f2);
    if (isDir1 && !isDir2) return -1;
    if (!isDir1 && isDir2) return 1;
    final t1 =
        statCache[f1.path]?.modified ?? DateTime.fromMillisecondsSinceEpoch(0);
    final t2 =
        statCache[f2.path]?.modified ?? DateTime.fromMillisecondsSinceEpoch(0);
    return t1.isAfter(t2) ? -1 : 1;
  }

  /// 按大小比较（使用预缓存的 stat 数据）
  static int _compareBySizeCached(
    File f1,
    File f2,
    bool Function(File) isDir,
    Map<String, FileStat> statCache,
  ) {
    final isDir1 = isDir(f1);
    final isDir2 = isDir(f2);
    if (isDir1 && !isDir2) return -1;
    if (!isDir1 && isDir2) return 1;
    final s1 = statCache[f1.path]?.size ?? 0;
    final s2 = statCache[f2.path]?.size ?? 0;
    return s1 < s2 ? -1 : 1;
  }

  // ==================== 私有辅助方法 ====================

  /// Directory 按名称比较
  static int _compareDirByName(Directory d1, Directory d2) {
    return d1.path.toLowerCase().compareTo(d2.path.toLowerCase());
  }

  /// Directory 按时间比较（使用预缓存的 stat 数据）
  static int _compareDirByTimeCached(
    Directory d1,
    Directory d2,
    Map<String, FileStat> statCache,
  ) {
    final t1 =
        statCache[d1.path]?.modified ?? DateTime.fromMillisecondsSinceEpoch(0);
    final t2 =
        statCache[d2.path]?.modified ?? DateTime.fromMillisecondsSinceEpoch(0);
    return t1.isAfter(t2) ? -1 : 1;
  }

  /// Directory 按大小比较（使用预缓存的 stat 数据）
  static int _compareDirBySizeCached(
    Directory d1,
    Directory d2,
    Map<String, FileStat> statCache,
  ) {
    final s1 = statCache[d1.path]?.size ?? 0;
    final s2 = statCache[d2.path]?.size ?? 0;
    return s1 < s2 ? -1 : 1;
  }

  /// 格式化日期时间
  ///
  /// 使用 intl 包以支持中文格式（'yyyy年MM月dd日HH:mm'）
  static String _formatDateTime(DateTime time, String format) {
    try {
      return DateFormat(format).format(time);
    } catch (e) {
      return time.toString();
    }
  }

  /// 按字符集名称解码字节
  ///
  /// [charset] 字符集名称（utf-8/gbk/latin1 等）
  /// 按字符集名称解码。
  ///
  /// 原项目 `FileUtils.readText` 是 `String(data, Charset.forName(charset))`
  /// ——任意合法编码名都行。这里原先只认 utf-8/gbk/latin1 三种，
  /// 其余静默降级。统一改用 [AppCharset.getByName]（约 330 个编码名，
  /// 大小写不敏感，另含 legava 自带的 Big5 / EUC-KR 码表），
  /// 与 http_utils / js_extensions / Book.fileCharset 同一套。
  static String _decodeBytes(Uint8List data, String charset) {
    final encoding = AppCharset.getByName(charset, utf8) ?? utf8;
    try {
      return encoding.decode(data);
    } catch (_) {
      // 解码失败时依次回退（保持原语义）
      try {
        return utf8.decode(data, allowMalformed: true);
      } catch (_) {
        return latin1.decode(data);
      }
    }
  }

  /// 按字符集名称编码字符串
  ///
  /// [charset] 字符集名称（utf-8/gbk/latin1 等）
  static Uint8List _encodeString(String content, String charset) {
    // 与 [_decodeBytes] 同理：原项目是 `content.toByteArray(charset(charset))`，
    // 支持任意编码名，不再只认 utf-8/gbk/latin1。
    final encoding = AppCharset.getByName(charset, utf8) ?? utf8;
    try {
      return Uint8List.fromList(encoding.encode(content));
    } catch (_) {
      return Uint8List.fromList(utf8.encode(content));
    }
  }
}
