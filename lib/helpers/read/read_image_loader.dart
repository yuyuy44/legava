/// 正文图片解码缓存
///
/// 原项目用 Glide + Bitmap，`ImageColumn.draw` 里可以**同步**取 Bitmap 绘制。
/// Flutter 的图片解码是异步的，而排版层是在 Canvas 上直接画的，所以必须
/// 「先解码成 ui.Image，再在 ImageColumn.draw 里同步绘制」。
///
/// 此前这块是空的：`ImageColumn.loadImage()` 是空实现、注释里提到的
/// `ContentTextView._loadImage` 与 `_TextPagePainter._drawImageColumn`
/// 都不存在 —— 结果 `_cachedImage` 永远是 null，`draw` 直接 return，
/// **所有正文图片从不显示**。非漫画源（bookSourceType=0）的图集类书源
/// 整章空白就是这个原因。
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../data/entities/book.dart';
import '../book/book_help.dart';
import '../image_loader.dart';

class ReadImageLoader {
  ReadImageLoader._();

  /// 正在加载的请求（同一 URL 只发一次）
  static final Map<String, Future<ui.Image?>> _inFlight = {};

  /// 已解码的图片
  static final Map<String, ui.Image> _decoded = {};

  /// 解码缓存上限：一页图片通常十几张，留几页余量即可
  static const int _maxDecoded = 60;

  /// 已解码的图片（未加载完返回 null）
  static ui.Image? cached(String src) => _decoded[src];

  /// 加载并解码；失败返回 null（不抛，避免拖垮绘制）
  ///
  /// 加载顺序对齐原项目 ImageProvider.getImage：
  /// 1. 内存解码缓存命中 → 直接返回
  /// 2. [BookHelp] 的磁盘缓存（按书分目录，重进章节不重复下载）
  /// 3. 都没有 → 带书源域名 Referer 下载并回写磁盘
  ///
  /// Referer 取 [book].origin：图床普遍校验防盗链，缺了就是 403。
  static Future<ui.Image?> load(String src, {required Book book}) {
    final hit = _decoded[src];
    if (hit != null) return Future.value(hit);

    return _inFlight.putIfAbsent(src, () async {
      try {
        final bytes = await _loadBytes(src, book);
        if (bytes == null) return null;
        final image = await _decode(bytes);
        if (image == null) return null;
        _decoded[src] = image;
        _trim();
        return image;
      } catch (_) {
        return null;
      } finally {
        // 用 removeWhere：Map.remove 返回被移除的 Future，
        // 直接当语句会被 lint 判成「Future 未 await」
        _inFlight.removeWhere((key, _) => key == src);
      }
    });
  }

  /// 取图片字节：磁盘缓存优先，未命中才走网络
  ///
  /// 网络请求与 `ImageProviderManager.cacheImage` 的兜底一致——
  /// 图床普遍校验 Referer，缺了就是 403。
  static Future<Uint8List?> _loadBytes(String src, Book book) async {
    final referer = book.origin;
    try {
      final file = await BookHelp.getImage(book, src);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty) return bytes;
      }
      // 磁盘未命中：下载（带防盗链头）并回写，下次重进章节不再请求
      final fetched = await ImageLoader().load(
        src,
        headers: {'Referer': referer},
      );
      if (fetched != null && fetched.isNotEmpty) {
        try {
          await BookHelp.writeImage(book, src, fetched);
        } catch (_) {
          // 回写失败不影响本次显示
        }
        return fetched;
      }
      return null;
    } catch (_) {
      // 本地文件系统异常（权限等）→ 退化为纯网络
      return ImageLoader().load(src, headers: {'Referer': referer});
    }
  }

  static Future<ui.Image?> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  /// 超出上限时按插入顺序淘汰最旧的
  static void _trim() {
    if (_decoded.length <= _maxDecoded) return;
    final keys = _decoded.keys.take(_decoded.length - _maxDecoded).toList();
    for (final key in keys) {
      _decoded.remove(key);
    }
  }

  static void clear() => _decoded.clear();
}
