/// URI 扩展方法
///
/// 对应原 Android 项目: io/legado/app/utils/UriExtensions.kt
///
/// 提供 URI 的判断、读取和写入扩展方法。
/// 原项目大量依赖 Android 的 ContentResolver 和 DocumentFile，
/// Flutter 中使用 dart:io 的 File 和 Uri 替代实现。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// URI 扩展方法
extension UriExtensions on Uri {
  /// 是否为 content:// 协议（Android 特有）
  ///
  /// Flutter 中始终返回 false，因为 content:// 是 Android 特有的 URI scheme
  bool isContentScheme() => scheme == 'content';

  /// 是否为 file:// 协议
  bool isFileScheme() => scheme == 'file';

  /// 读取 URI 对应文件的字节数组
  ///
  /// 对应原项目 Uri.readBytes(context)
  ///
  /// [uri] 要读取的 URI
  ///
  /// 返回文件的字节数组
  static Future<Uint8List> readBytes(Uri uri) async {
    if (uri.isContentScheme()) {
      // Flutter 不支持 content:// 协议，抛出异常
      throw UnsupportedError('content:// scheme is not supported on this platform');
    }

    final file = File.fromUri(uri);
    if (!await file.exists()) {
      throw FileSystemException('文件不存在', uri.path);
    }

    return await file.readAsBytes();
  }

  /// 读取 URI 对应文件的文本内容
  ///
  /// 对应原项目 Uri.readText(context)
  ///
  /// [uri] 要读取的 URI
  /// [encoding] 编码，默认为 utf-8
  static Future<String> readText(Uri uri, {Encoding encoding = utf8}) async {
    final bytes = await readBytes(uri);
    return encoding.decode(bytes);
  }

  /// 将字节数组写入 URI 对应的文件
  ///
  /// 对应原项目 Uri.writeBytes(context, byteArray)
  ///
  /// [uri] 目标 URI
  /// [bytes] 要写入的字节数组
  static Future<bool> writeBytes(Uri uri, Uint8List bytes) async {
    if (uri.isContentScheme()) {
      throw UnsupportedError('content:// scheme is not supported on this platform');
    }

    try {
      final file = File.fromUri(uri);
      await file.writeAsBytes(bytes);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 将文本写入 URI 对应的文件
  ///
  /// 对应原项目 Uri.writeText(context, text, charset)
  ///
  /// [uri] 目标 URI
  /// [text] 要写入的文本
  /// [encoding] 编码，默认为 utf-8
  static Future<bool> writeText(
    Uri uri,
    String text, {
    Encoding encoding = utf8,
  }) async {
    return writeBytes(uri, Uint8List.fromList(encoding.encode(text)));
  }

  /// 获取 URI 对应文件的输入流
  ///
  /// 对应原项目 Uri.inputStream(context)
  static Future<InputStream> inputStream(Uri uri) async {
    if (uri.isContentScheme()) {
      throw UnsupportedError('content:// scheme is not supported on this platform');
    }

    final file = File.fromUri(uri);
    if (!await file.exists()) {
      throw FileSystemException('文件不存在', uri.path);
    }

    return FileInputStream(file);
  }

  /// 获取 URI 对应文件的输出流
  ///
  /// 对应原项目 Uri.outputStream(context)
  static Future<OutputStream> outputStream(Uri uri) async {
    if (uri.isContentScheme()) {
      throw UnsupportedError('content:// scheme is not supported on this platform');
    }

    final file = File.fromUri(uri);
    return FileOutputStream(file);
  }
}

/// 简单的输入流抽象（对应原项目 InputStream）
abstract class InputStream {
  Future<Uint8List> readBytes();
  Future<void> close();
}

/// 简单的输出流抽象（对应原项目 OutputStream）
abstract class OutputStream {
  Future<void> writeBytes(Uint8List bytes);
  Future<void> close();
}

/// 文件输入流实现
class FileInputStream implements InputStream {
  final File _file;
  RandomAccessFile? _raf;

  FileInputStream(this._file);

  @override
  Future<Uint8List> readBytes() async {
    _raf ??= await _file.open();
    final length = await _file.length();
    return await _raf!.read(length);
  }

  @override
  Future<void> close() async {
    await _raf?.close();
    _raf = null;
  }
}

/// 文件输出流实现
class FileOutputStream implements OutputStream {
  final File _file;
  IOSink? _sink;

  FileOutputStream(this._file);

  @override
  Future<void> writeBytes(Uint8List bytes) async {
    _sink ??= _file.openWrite();
    _sink!.add(bytes);
  }

  @override
  Future<void> close() async {
    await _sink?.close();
    _sink = null;
  }
}
