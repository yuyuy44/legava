/// 图片工具类 - 对应原 Android 项目的 utils/ImageUtils.kt
///
/// 负责加密图片的解密
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import '../constants/app_log.dart';
import '../data/entities/book.dart';
import '../data/entities/book_source.dart';
import 'js_engine/js_engine_manager.dart'; // JsEngineManager

/// 图片工具类
class ImageUtils {
  /// JS引擎管理器（单例）
  static JsEngineManager? _jsManager;

  /// 获取JS引擎管理器（懒初始化）
  static Future<JsEngineManager> _getJsManager() async {
    _jsManager ??= await JsEngineManager.create();
    return _jsManager!;
  }

  /// 解密图片（对应原项目 decode）
  ///
  /// [src] 图片URL
  /// [bytes] 图片字节数据
  /// [isCover] 是否为封面（根据这个执行书源中不同的解密规则）
  /// [source] 书源对象
  /// [book] 书籍对象（可选）
  ///
  /// 返回: 解密后的字节数据，如果解密失败返回null，如果解密规则为空返回原数据
  static Future<Uint8List?> decodeAsync(
    String src,
    Uint8List bytes,
    bool isCover,
    BookSource? source, {
    Book? book,
  }) async {
    // 1. 获取解密规则JS
    final ruleJs = _getRuleJs(source, isCover);

    // 2. 如果规则为空，直接返回原数据
    if (ruleJs == null || ruleJs.isEmpty) {
      return bytes;
    }

    // 3. 执行JS解密（对应原项目 source.evalJS）
    try {
      // 获取JS引擎管理器
      final jsManager = await _getJsManager();

      // 创建JS引擎并注册JsExtensions
      final jsRuntime = jsManager.createEngine('image_decode', source: source);

      // 准备JS上下文变量
      // 将bytes转换为base64字符串，方便在JS中处理
      final bytesBase64 = base64Encode(bytes);

      // 构建完整的JS脚本
      final script =
          '''
        var book = ${jsonEncode(book?.toJson() ?? {})};
        var src = ${jsonEncode(src)};
        var result = "$bytesBase64";  // base64字符串
        
        // 执行用户提供的解密规则
        $ruleJs
      ''';

      // 执行JS
      final jsResult = jsRuntime.evaluate(script);

      // 获取返回值
      final result = jsResult.stringResult;

      // 如果返回的是base64字符串，解码为bytes
      if (result.isNotEmpty) {
        try {
          // 尝试base64解码
          final decodedBytes = base64Decode(result);
          return Uint8List.fromList(decodedBytes);
        } catch (e) {
          AppLog().putDebug('$src 解密结果不是有效的base64', error: e);
          return null;
        }
      }

      // 如果返回类型不正确，返回null表示解密失败
      return null;
    } catch (e) {
      AppLog().putDebug('$src 解密错误', error: e);
      return null; // 解密失败返回null
    }
  }

  /// 解密图片（同步版本，用于同步上下文）
  ///
  /// 注意：此方法会阻塞当前线程，仅在必要时使用
  ///
  /// 对应原项目: ImageUtils.decode(...): ByteArray?
  ///
  /// 由于 Dart 中 JS 执行是异步的，此方法使用 Completer 模拟同步行为
  /// 调用者需要使用 await 或 then() 来获取结果
  static Future<Uint8List?> decode(
    String src,
    Uint8List bytes,
    bool isCover,
    BookSource? source, {
    Book? book,
  }) async {
    try {
      // 获取解密规则JS
      final ruleJs = _getRuleJs(source, isCover);

      // 如果没有解密规则，直接返回原数据
      if (ruleJs == null || ruleJs.isEmpty) {
        return bytes;
      }

      // 调用异步版本的 decodeAsync
      return await decodeAsync(src, bytes, isCover, source, book: book);
    } catch (e) {
      AppLog().putDebug('$src 解密错误', error: e);
      return null; // 解密失败返回null
    }
  }

  /// 获取解密规则JS（对应原项目 getRuleJs）
  ///
  /// [source] 书源对象
  /// [isCover] 是否为封面
  ///
  /// 返回: 解密规则JS字符串
  static String? _getRuleJs(BookSource? source, bool isCover) {
    if (source == null) {
      return null;
    }

    if (isCover) {
      // 封面使用coverDecodeJs
      return source.coverDecodeJs;
    } else {
      // 章节图片使用contentRule.imageDecode
      return source.ruleContent?.imageDecode;
    }
  }

  /// 检查是否跳过解密（对应原项目 skipDecode）
  ///
  /// [source] 书源对象
  /// [isCover] 是否为封面
  ///
  /// 返回: true表示跳过解密（规则为空），false表示需要解密
  static bool skipDecode(BookSource? source, bool isCover) {
    final ruleJs = _getRuleJs(source, isCover);
    return ruleJs == null || ruleJs.isEmpty;
  }
}
