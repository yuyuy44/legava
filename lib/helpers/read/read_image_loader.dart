/// 正文图片解码缓存
///
/// 原项目用 Glide + Bitmap，`ImageColumn.draw` 里可以**同步**取 Bitmap 绘制。
/// Flutter 的图片解码是异步的，而排版层是在 Canvas 上直接画的，所以必须
/// 「先解码成 ui.Image，再在 ImageColumn.draw 里同步绘制」。
///
/// 本模块在排版前完成解码并缓存 `ui.Image`，供 `ImageColumn.draw`
/// 同步绘制；解码失败时保留原有的空图占位行为。
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../data/entities/book.dart';
import '../book/book_help.dart';
import '../image_loader.dart';

class ReadImageLoader {
  ReadImageLoader._();

  /// 正在加载的请求（同一本书的同一 URL 只发一次）
  static final Map<String, Future<ui.Image?>> _inFlight = {};

  /// 已解码的图片
  static final Map<String, ui.Image> _decoded = {};

  /// 正在被 Widget 持有的图片引用数；淘汰时不能 dispose 仍被引用的图片。
  static final Map<String, int> _retained = {};

  /// 已从主缓存淘汰、但仍被 Widget 持有的图片。
  static final Map<String, ui.Image> _evicted = {};

  /// 解码缓存上限：一页图片通常十几张，留几页余量即可
  static const int _maxDecoded = 60;

  /// 缓存 key 必须包含书标识：同一 src 在不同书/书源可能对应不同图片。
  static String keyOf(String src, Book book) => '${book.bookUrl}|$src';

  /// 已解码的图片（未加载完返回 null）
  static ui.Image? cached(String src, {String? bookUrl}) =>
      _decoded[bookUrl == null ? src : '$bookUrl|$src'];

  /// Widget 持有图片期间调用，避免淘汰时释放正在显示的 ui.Image。
  static ui.Image? retain(String src, {required Book book}) {
    final key = keyOf(src, book);
    final image = _decoded[key] ?? _evicted[key];
    if (image == null) return null;
    _retained[key] = (_retained[key] ?? 0) + 1;
    return image;
  }

  /// Widget 释放图片时调用；引用归零后释放已淘汰的图片。
  static void release(String src, {required Book book}) {
    final key = keyOf(src, book);
    final remaining = (_retained[key] ?? 1) - 1;
    if (remaining > 0) {
      _retained[key] = remaining;
      return;
    }
    _retained.remove(key);
    final evicted = _evicted.remove(key);
    evicted?.dispose();
  }

  /// 加载并解码；失败返回 null（不抛，避免拖垮绘制）
  ///
  /// 加载顺序对齐原项目 ImageProvider.getImage：
  /// 1. 内存解码缓存命中 → 直接返回
  /// 2. [BookHelp] 的磁盘缓存（按书分目录，重进章节不重复下载）
  /// 3. 都没有 → 带书源域名 Referer 下载并回写磁盘
  ///
  /// Referer 取 [book].origin：图床普遍校验防盗链，缺了就是 403。
  static Future<ui.Image?> load(String src, {required Book book}) {
    final key = keyOf(src, book);
    final hit = _decoded[key];
    if (hit != null) return Future.value(hit);

    return _inFlight.putIfAbsent(key, () async {
      try {
        final bytes = await _loadBytes(src, book);
        if (bytes == null) return null;
        final image = await _decode(bytes);
        if (image == null) return null;
        _decoded[key] = image;
        _trim();
        return image;
      } catch (_) {
        return null;
      } finally {
        // 用 removeWhere：Map.remove 返回被移除的 Future，
        // 直接当语句会被 lint 判成「Future 未 await」
        _inFlight.removeWhere((candidate, _) => candidate == key);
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
      final image = _decoded.remove(key);
      if (image == null) continue;
      if ((_retained[key] ?? 0) > 0) {
        _evicted[key] = image;
      } else {
        image.dispose();
      }
    }
  }

  /// 清掉全部解码缓存；仍被持有的图片延后到 release 时释放。
  static void clear() {
    for (final entry in _decoded.entries) {
      if ((_retained[entry.key] ?? 0) > 0) {
        _evicted[entry.key] = entry.value;
      } else {
        entry.value.dispose();
      }
    }
    _decoded.clear();
    _inFlight.clear();
  }
}
