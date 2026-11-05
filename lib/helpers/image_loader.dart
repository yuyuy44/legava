/// 图片加载器 - 对应原项目的 help/glide/ImageLoader.kt
///
/// Flutter优化方案：
/// - 使用 cached_network_image 包替代 Glide
/// - 提供与原项目一致的API接口
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter/foundation.dart' show mapEquals, SynchronousFuture;
import 'package:http/http.dart' as http;

import 'http/http_stack_config.dart';
import 'http/sync_http_worker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:legava/utils/svg_utils.dart';
import 'package:legava/utils/http_header_utils.dart';
import 'package:legava/utils/sync_http_rust.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/string_extensions.dart';

/// 图片加载器
class ImageLoader {
  /// 单例实例
  static final ImageLoader _instance = ImageLoader._internal();

  factory ImageLoader() => _instance;

  ImageLoader._internal();

  /// 统一加载入口，自动判断 path 类型
  ///
  /// 对应原项目: ImageLoader.load(context, path)
  ///
  /// 自动判断逻辑（与原项目一致）：
  /// - 如果是 data: URI，直接解码 base64
  /// - 如果是 http/https URL，使用网络请求加载
  /// - 如果是 content:// scheme，Flutter 不支持（返回 null）
  /// - 否则视为文件路径，从文件读取
  ///
  /// [path] 图片路径（data: URI / http(s) URL / 文件路径）
  /// [headers] HTTP请求头（可选）
  ///
  /// 返回: 图片字节数据，失败返回 null
  Future<Uint8List?> load(String? path, {Map<String, String>? headers}) async {
    if (path == null || path.isEmpty) {
      return null;
    }

    try {
      // 1. data: URI - 直接解码 base64（对应原项目 path.isDataUrl()）
      if (path.isDataUrl()) {
        return _loadDataUrl(path);
      }

      // 2. http/https URL - 使用网络请求加载（对应原项目 path.isAbsUrl()）
      if (path.isAbsUrl()) {
        return await loadImageBytes(path, headers: headers);
      }

      // 3. content:// scheme - Flutter 不支持（对应原项目 path.isContentScheme()）
      if (path.isContentScheme()) {
        debugPrint('ImageLoader: content:// scheme 在 Flutter 中不支持');
        return null;
      }

      // 4. 文件路径（对应原项目 else 分支 Glide.with(context).load(File(path))）
      return await loadFile(path);
    } catch (e) {
      debugPrint('ImageLoader: 加载图片失败: $e');
      return null;
    }
  }

  /// 从本地文件加载图片
  ///
  /// 对应原项目: ImageLoader.loadFile(context, path)
  ///
  /// 如果是 SVG 文件，使用 SvgUtils 转换为 PNG 字节数据。
  ///
  /// [filePath] 文件路径
  ///
  /// 返回: 图片字节数据，失败返回 null
  Future<Uint8List?> loadFile(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        debugPrint('ImageLoader: 文件不存在: $filePath');
        return null;
      }

      final bytes = await file.readAsBytes();
      final uint8Bytes = Uint8List.fromList(bytes);

      // 如果是 SVG 文件，使用 SvgUtils 处理
      if (filePath.toLowerCase().endsWith('.svg')) {
        // 获取 SVG 原始尺寸用于渲染
        final size = SvgUtils.getSizeFromBytes(uint8Bytes);
        if (size != null) {
          final pngBytes = await SvgUtils.createImageFromBytes(
            uint8Bytes,
            size.width,
            size.height,
          );
          if (pngBytes != null) {
            return pngBytes;
          }
        }
        // SvgUtils.createImageFromBytes 渲染失败时返回原始 SVG 字节
        // 调用方可使用 SvgPicture 组件直接渲染原始 SVG 字节
        debugPrint('ImageLoader: SVG 渲染失败，返回原始 SVG 字节');
        return uint8Bytes;
      }

      return uint8Bytes;
    } catch (e) {
      debugPrint('ImageLoader: 从文件加载图片失败: $e');
      return null;
    }
  }

  /// 从字节数组加载图片
  ///
  /// 对应原项目: ImageLoader.load(context, bytes)
  ///
  /// [bytes] 图片字节数据
  ///
  /// 返回: 图片字节数据（原样返回，用于统一接口）
  Future<Uint8List?> loadBytes(Uint8List bytes) async {
    try {
      if (bytes.isEmpty) {
        return null;
      }
      return bytes;
    } catch (e) {
      debugPrint('ImageLoader: 从字节数组加载图片失败: $e');
      return null;
    }
  }

  /// 解析 data: URI（对应原项目 Glide 处理 data URL 的逻辑）
  ///
  /// 格式: data:image/png;base64,xxxx
  Uint8List? _loadDataUrl(String dataUrl) {
    try {
      final commaIndex = dataUrl.indexOf(',');
      if (commaIndex < 0) {
        return null;
      }
      final base64Data = dataUrl.substring(commaIndex + 1);
      return base64Decode(base64Data);
    } catch (e) {
      debugPrint('ImageLoader: 解析 data URL 失败: $e');
      return null;
    }
  }

  /// 从URL加载图片字节数据
  ///
  /// 对应原项目: ImageLoader.loadBitmap()
  ///
  /// [url] 图片URL
  /// [headers] HTTP请求头（可选）
  /// 返回: 图片字节数据，失败返回null
  Future<Uint8List?> loadImageBytes(
    String url, {
    Map<String, String>? headers,
  }) async {
    // 封面同样走单栈：部分站点对图片也校验 token / 指纹，
    // 用 dart:io 抓会 403，或者回一张「请开启 JS」的占位图。
    if (HttpStackConfig.rulesUseRust) {
      try {
        final r = await SyncHttpWorker.instance.request(
          SyncHttpRequest(
            url: url,
            headers: headers,
            timeout: const Duration(seconds: 30),
          ),
        );
        if (r == null) {
          debugPrint(
            'ImageLoader: 加载图片失败: ${SyncHttpWorker.instance.lastError}',
          );
          return null;
        }
        if (r.code != 200) {
          debugPrint('ImageLoader: 加载图片失败，状态码: ${r.code}');
          return null;
        }
        return r.bodyBytes;
      } catch (e) {
        debugPrint('ImageLoader: 加载图片异常: $e');
        return null;
      }
    }

    try {
      final client = http.Client();
      try {
        final response = await client.get(Uri.parse(url), headers: headers);

        if (response.statusCode == 200) {
          return response.bodyBytes;
        } else {
          debugPrint('ImageLoader: 加载图片失败，状态码: ${response.statusCode}');
          return null;
        }
      } finally {
        client.close();
      }
    } catch (e) {
      debugPrint('ImageLoader: 加载图片异常: $e');
      return null;
    }
  }

  /// 只查磁盘缓存（未命中返回 null）
  Future<Uint8List?> readCachedBytes(String url) async {
    try {
      final info = await DefaultCacheManager().getFileFromCache(
        coverCacheKey(url),
      );
      if (info != null) return await info.file.readAsBytes();
    } catch (_) {
      // 缓存不可用就当未命中
    }
    return null;
  }

  /// 带磁盘缓存的字节加载（封面用）
  ///
  /// 先查 `DefaultCacheManager`（沿用 cached_network_image 的缓存目录，
  /// 老缓存仍能命中），未命中再用 Rust 抓并回填。
  Future<Uint8List?> loadImageBytesCached(
    String url, {
    Map<String, String>? headers,
  }) async {
    final cached = await readCachedBytes(url);
    if (cached != null) return cached;
    final bytes = await loadImageBytes(url, headers: headers);
    if (bytes != null && bytes.isNotEmpty) {
      try {
        await DefaultCacheManager().putFile(coverCacheKey(url), bytes);
      } catch (_) {
        // 回填失败不影响本次显示
      }
    }
    return bytes;
  }

  /// 从缓存加载图片
  ///
  /// [url] 图片URL
  /// 返回: 图片字节数据，缓存未命中返回null
  Future<Uint8List?> loadFromCache(String url) async {
    try {
      // 尝试从 cached_network_image 的缓存中获取
      final fileInfo = await DefaultCacheManager().getFileFromCache(
        coverCacheKey(url),
      );

      if (fileInfo != null) {
        return await fileInfo.file.readAsBytes();
      }

      return null;
    } catch (e) {
      debugPrint('ImageLoader: 从缓存加载图片失败: $e');
      return null;
    }
  }

  /// 保存图片到缓存
  ///
  /// [url] 图片URL
  /// [bytes] 图片字节数据
  Future<void> saveToCache(String url, Uint8List bytes) async {
    try {
      // 保存到 cached_network_image 的缓存
      await DefaultCacheManager().putFile(coverCacheKey(url), bytes);
    } catch (e) {
      debugPrint('ImageLoader: 保存图片到缓存失败: $e');
    }
  }

  /// 清除缓存
  ///
  /// 对应原项目: Glide.clearDiskCache() + clearMemoryCache()
  Future<void> clearCache() async {
    try {
      // 清除内存缓存
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();

      // 清除磁盘缓存（cached_network_image）
      await DefaultCacheManager().emptyCache();

      debugPrint('ImageLoader: 缓存已清除');
    } catch (e) {
      debugPrint('ImageLoader: 清除缓存失败: $e');
    }
  }

  /// 获取缓存大小（字节）
  ///
  /// 对应原项目: Glide.getDiskCacheSize()
  Future<int> getCacheSize() async {
    try {
      // 获取临时目录（cached_network_image 的默认缓存位置）
      final tempDir = await getTemporaryDirectory();
      final cacheDir = Directory('${tempDir.path}/libCachedImageData');

      if (!await cacheDir.exists()) {
        return 0;
      }

      // 计算总大小
      var totalSize = 0;
      await for (final entity in cacheDir.list(recursive: true)) {
        if (entity is File) {
          try {
            totalSize += await entity.length();
          } catch (e) {
            // 忽略无法访问的文件
          }
        }
      }

      return totalSize;
    } catch (e) {
      debugPrint('ImageLoader: 获取缓存大小失败: $e');
      return 0;
    }
  }

  /// 构建网络图片Widget
  ///
  /// 这是Flutter特有的优化方案，使用 cached_network_image
  ///
  /// [url] 图片URL
  /// [width] 宽度
  /// [height] 高度
  /// [fit] 填充方式
  /// [placeholder] 占位图
  /// [errorWidget] 错误图
  Widget buildNetworkImage({
    required String url,
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
    Widget? placeholder,
    Widget? errorWidget,
  }) {
    // 不用 CachedNetworkImage：它内部用 dart:io 直连，绕过了单栈，
    // 对做指纹校验的站点会拿不到封面。这里用 Rust 抓字节 + 同一份磁盘缓存。
    return Image(
      image: RustNetworkImageProvider(url),
      width: width,
      height: height,
      fit: fit,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) return child;
        return placeholder ?? const Center(child: CircularProgressIndicator());
      },
      errorBuilder: (context, error, stackTrace) =>
          errorWidget ?? const Icon(Icons.error),
    );
  }
}

/// 走 Rust 单栈的图片 provider
///
/// 为什么不用 `CachedNetworkImageProvider`：它内部是 flutter_cache_manager
/// 自己的 `HttpClient`（dart:io），与 `java.ajax`/书源请求的 Rust 栈指纹不同。
/// 做指纹校验的站点上，封面会 403 或返回占位图。
///
/// 缓存仍复用 `DefaultCacheManager`（见 [ImageLoader.loadImageBytesCached]），
/// 所以磁盘缓存目录、老缓存都保持不变。
/// 图片请求超时
///
/// 比默认 30s 放宽：部分站点的图片服务器响应很慢（浏览器打开也要十几秒），
/// 30s 会直接把封面判死。
const Duration _imageTimeout = Duration(seconds: 60);

/// 普通封面的超时
///
/// 旧值 60s 会放大队头阻塞：一张卡住的图会占住整个 worker 一分钟，
/// 后面排队的封面全要等。封面这种小图 15s 还没回来基本可以判定失败，
/// 早失败早让位（漫画大图仍用 [_imageTimeout]）。
const Duration _coverTimeout = Duration(seconds: 15);

/// 图片请求的兜底头
///
/// 实测发现页封面发出的头**只有** `user-agent: ureq/2.12.1`，没有 Referer、
/// 也不是浏览器 UA。部分图床/CDN 会因此返回 403 或走风控慢路径
/// （curl 对照：完整浏览器 UA 200，短 UA 403），表现就是「列表文字秒出、
/// 封面半天不来」。这里统一补齐，调用方显式给的头优先。
Map<String, String> coverHeaders(
  String url, {
  Map<String, String>? headers,
  String? sourceOrigin,
}) {
  final out = <String, String>{};
  headers?.forEach((k, v) => out[k] = v);
  bool has(String name) =>
      out.keys.any((k) => k.toLowerCase() == name.toLowerCase());

  if (!has('User-Agent')) {
    String ua;
    try {
      ua = AppConfig.instance.userAgent;
    } catch (_) {
      // 配置还没初始化（测试/冷启动早期）时用固定的浏览器 UA
      ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
          'AppleWebKit/537.36 (KHTML, like Gecko) '
          'Chrome/120.0.0.0 Safari/537.36';
    }
    out['User-Agent'] = ua;
  }
  // Referer 只在知道书源地址时补。有些图床「无 Referer 放行、陌生 Referer
  // 反而 403」，拿封面 URL 自己当 Referer 会踩这个坑，所以不猜。
  if (!has('Referer') && sourceOrigin != null && sourceOrigin.isNotEmpty) {
    out['Referer'] = refererOf(sourceOrigin);
  }
  return out;
}

/// 易变的签名/过期参数（只影响鉴权，不影响图片内容）
///
/// 番茄系封面 URL 带 `x-expires`（见 data/app_database_schema.dart 注释），
/// 很多 CDN 还会带 `sign` / `q-signature` / `x-amz-*` / `x-cos-*` 等。
/// 这些参数每次刷新都会变，直接拿完整 URL 当缓存 key 会导致
/// 「刷新一次列表，全部封面重下一遍」。
///
/// **只剥签名类参数**：像 `w`、`h`、`x-oss-process` 这类会改变图片内容的
/// 参数、以及 `t` / `timestamp` / `token` 这类含义不明的参数一律保留，
/// 避免两个不同图片归一化成同一个 key 串图。
const Set<String> _volatileQueryParams = {
  'x-expires',
  'expires',
  'sign',
  'signature',
  'x-signature',
  'q-signature',
  'q-sign-time',
  'q-key-time',
  'q-header-list',
  'q-url-param-list',
  'q-ak',
  'ossaccesskeyid',
  'x-oss-signature',
  'x-oss-expires',
  'x-amz-signature',
  'x-amz-expires',
  'x-amz-date',
  'x-amz-credential',
  'x-amz-security-token',
  'x-amz-algorithm',
  'x-amz-signedheaders',
  'x-cos-security-token',
  'x-cos-signature',
  'x-cos-sign-time',
  'x-cos-key-time',
  'x-cos-sign-algorithm',
  'key-pair-id',
  'policy',
  'security-token',
  'auth_key',
};

/// 生成稳定的封面磁盘缓存 key
///
/// 请求仍用原始 URL，只有缓存 key 归一化。解析失败或没有易变参数时原样返回，
/// 保证老缓存（完整 URL 作 key）在这些情况下仍能命中。
String coverCacheKey(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return url;
  final params = uri.queryParameters;
  final hasVolatile = params.keys.any(
    (k) => _volatileQueryParams.contains(k.toLowerCase()),
  );
  if (!hasVolatile && uri.fragment.isEmpty) return url;

  final kept = Map<String, String>.from(params)
    ..removeWhere((k, _) => _volatileQueryParams.contains(k.toLowerCase()));
  final query = kept.isEmpty ? '' : Uri(queryParameters: kept).query;
  // Uri.replace(query:'', fragment:'') 会留下尾随的 "?#"，
  // 清掉才能让「无参数」和「只有签名参数」的 URL 归一成同一个 key。
  var out = uri.replace(query: query, fragment: '').toString();
  if (out.endsWith('#')) out = out.substring(0, out.length - 1);
  if (out.endsWith('?')) out = out.substring(0, out.length - 1);
  return out;
}

class RustNetworkImageProvider extends ImageProvider<RustNetworkImageProvider> {
  RustNetworkImageProvider(
    this.url, {
    this.headers,
    this.scale = 1.0,
    this.wantProgress = false,
    this.sourceOrigin,
    this.cancelId,
  });

  final String url;
  final Map<String, String>? headers;
  final double scale;

  /// 书源地址，用来生成 Referer（对应上游 sourceOriginOption）
  final String? sourceOrigin;

  /// 取消句柄：图片离屏且没人监听时，`RustNetworkImage` 用它中断下载
  final int? cancelId;

  /// 是否需要分块进度（条漫阅读器要，普通封面不要）
  ///
  /// 只有需要进度时才开独立的流式 isolate；普通封面走共享 worker 一次性取回，
  /// 避免一张图一个 isolate。
  final bool wantProgress;

  @override
  Future<RustNetworkImageProvider> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<RustNetworkImageProvider>(this);

  @override
  ImageStreamCompleter loadImage(
    RustNetworkImageProvider key,
    ImageDecoderCallback decode,
  ) {
    // 分块事件：`Image.loadingBuilder` 靠它拿到下载进度（条漫阅读器的百分比）
    final chunkEvents = StreamController<ImageChunkEvent>();
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode, chunkEvents),
      scale: key.scale,
      debugLabel: key.url,
      chunkEvents: chunkEvents.stream,
    );
  }

  Future<ui.Codec> _loadAsync(
    RustNetworkImageProvider key,
    ImageDecoderCallback decode,
    StreamController<ImageChunkEvent> chunkEvents,
  ) async {
    try {
      // 缓存命中：直接解码（此时没有「下载进度」可言）
      final cached = await ImageLoader().readCachedBytes(key.url);
      if (cached != null && cached.isNotEmpty) {
        return await decode(await ui.ImmutableBuffer.fromUint8List(cached));
      }

      // 未命中：走 Rust。**必须在 worker isolate 里读**——`RustSyncHttp`
      // 是阻塞 FFI，直接在 UI isolate 上读流会把界面冻住；图片服务器慢时
      // 表现就是「封面地址正确但一直不显示」。
      final effectiveHeaders = coverHeaders(
        key.url,
        headers: key.headers,
        sourceOrigin: key.sourceOrigin,
      );
      final timeout = key.wantProgress ? _imageTimeout : _coverTimeout;

      final Uint8List? bytes;
      if (key.wantProgress) {
        // 需要进度（条漫）：独立 isolate 流式读，逐块回传
        bytes = await SyncHttpWorker.instance.fetchStream(
          url: key.url,
          headers: effectiveHeaders,
          timeout: timeout,
          onChunk: (cumulative, total) {
            chunkEvents.add(
              ImageChunkEvent(
                cumulativeBytesLoaded: cumulative,
                expectedTotalBytes: total > 0 ? total : null,
              ),
            );
          },
        );
        if (bytes == null || bytes.isEmpty) {
          final reason = SyncHttpWorker.instance.lastError ?? '未知原因';
          throw StateError('图片加载失败: ${key.url} ($reason)');
        }
      } else {
        // 普通封面：共享 worker 一次性取回，不额外开 isolate
        final r = await SyncHttpWorker.instance.request(
          SyncHttpRequest(
            url: key.url,
            headers: effectiveHeaders,
            timeout: timeout,
            cancelId: key.cancelId,
          ),
        );
        if (r == null || r.code < 200 || r.code >= 300) {
          final reason =
              SyncHttpWorker.instance.lastError ?? 'HTTP ${r?.code}';
          throw StateError('图片加载失败: ${key.url} ($reason)');
        }
        if (r.bodyBytes.isEmpty) {
          throw StateError('图片内容为空: ${key.url}');
        }
        bytes = r.bodyBytes;
      }

      // 回填磁盘缓存（下次直接命中）
      try {
        await ImageLoader().saveToCache(key.url, bytes);
      } catch (_) {}
      return await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    } finally {
      await chunkEvents.close();
    }
  }

  @override
  bool operator ==(Object other) =>
      other is RustNetworkImageProvider &&
      other.url == url &&
      other.sourceOrigin == sourceOrigin &&
      mapEquals(other.headers, headers);

  @override
  int get hashCode => Object.hash(
        url,
        sourceOrigin,
        headers == null
            ? null
            : Object.hashAll(
                headers!.entries.map((e) => '${e.key}=${e.value}'),
              ),
      );

  @override
  String toString() => 'RustNetworkImageProvider("$url")';
}

/// `CachedNetworkImage` 的参数兼容替代品（内部走 Rust 单栈）
///
/// 为什么做成同名参数的包装：调用点遍布发现页、书架、漫画阅读器等，
/// 逐个改 `Image(image: ...)` 的样板容易漏 `frameBuilder` / `gaplessPlayback`，
/// 也容易把 `placeholder` 的语义写错。这里保持 `CachedNetworkImage` 的
/// 参数形状，调用方只改类名，行为集中在一处。
class RustNetworkImage extends StatefulWidget {
  const RustNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit,
    this.httpHeaders,
    this.sourceOrigin,
    this.cacheWidth,
    this.cacheHeight,
    this.placeholder,
    this.errorWidget,
    this.progressIndicatorBuilder,
    this.gaplessPlayback = true,
  });

  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final Map<String, String>? httpHeaders;

  /// 书源地址（用于生成 Referer）
  final String? sourceOrigin;

  /// 解码目标尺寸：列表封面必须给，否则按原图（常见 800×1200 ~ 4MB）解码。
  /// 组件会据此套 ResizeImage，漫画大图不传即可保持原分辨率。
  final int? cacheWidth;
  final int? cacheHeight;

  /// 与 `CachedNetworkImage` 同签名：(context, url)
  final Widget Function(BuildContext, String)? placeholder;

  /// 与 `CachedNetworkImage` 同签名：(context, url, error)
  final Widget Function(BuildContext, String, Object)? errorWidget;

  /// 下载进度（条漫阅读器按百分比显示）。
  ///
  /// `CachedNetworkImage` 的 `DownloadProgress` 是本端无法复用的私有类型，
  /// 这里换成 [RustImageProgress]，字段语义一致（`progress` 可为 null）。
  final Widget Function(BuildContext, String, RustImageProgress)?
      progressIndicatorBuilder;

  final bool gaplessPlayback;

  @override
  State<RustNetworkImage> createState() => _RustNetworkImageState();
}

class _RustNetworkImageState extends State<RustNetworkImage> {
  /// 取消句柄：只在「普通封面」（无进度需求）时分配
  int? _cancelId;

  /// 已成功出帧或已失败，都不该再取消
  bool _settled = false;

  static int _nextCancelId = 1;

  /// 同一张图可能同时出现在多个位置（列表 + 详情页）。
  /// `ImageStreamCompleter.hasListeners` 是 protected + visibleForTesting，
  /// 外部用不了，这里自己按 provider 做引用计数：没人用了才取消。
  ///
  /// 存 cancelId 集合而不是计数：两个 widget 各自持有一个 id，
  /// 最后离开时要把这一批 id 全部取消，否则「A 发起请求、B 最后离开」
  /// 会去取消一个没登记过的 id，实际请求照样跑完。
  static final Map<RustNetworkImageProvider, Set<int>> _activeRefs = {};

  /// 登记时用的 provider 实例（didUpdateWidget 之后 widget 已是新值，
  /// 必须记住旧实例才能正确注销）
  RustNetworkImageProvider? _registered;

  /// 未包装的 provider：引用计数按它算（值相等即同一张图）
  RustNetworkImageProvider _baseProvider() => RustNetworkImageProvider(
        widget.imageUrl,
        headers: widget.httpHeaders,
        wantProgress: widget.progressIndicatorBuilder != null,
        sourceOrigin: widget.sourceOrigin,
        cancelId: _cancelId,
      );

  ImageProvider _provider() {
    final provider = _baseProvider();
    return (widget.cacheWidth == null && widget.cacheHeight == null)
        ? provider
        : ResizeImage.resizeIfNeeded(
            widget.cacheWidth,
            widget.cacheHeight,
            provider,
          );
  }

  @override
  void initState() {
    super.initState();
    // 带进度的图（漫画条漫）不参与取消：阅读器有自己的预加载节奏
    if (widget.progressIndicatorBuilder == null) {
      final id = _nextCancelId++;
      _cancelId = id;
      _register(_baseProvider(), id);
    }
  }

  @override
  void didUpdateWidget(covariant RustNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed = oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.sourceOrigin != widget.sourceOrigin ||
        !mapEquals(oldWidget.httpHeaders, widget.httpHeaders) ||
        oldWidget.cacheWidth != widget.cacheWidth ||
        oldWidget.cacheHeight != widget.cacheHeight;
    if (changed) {
      // 换图：旧图不再由本 widget 使用，重新登记
      _settled = false;
      _unregister();
      final id = _cancelId;
      if (id != null) {
        _register(_baseProvider(), id);
      }
    }
  }

  void _register(RustNetworkImageProvider provider, int id) {
    (_activeRefs[provider] ??= <int>{}).add(id);
    _registered = provider;
  }

  /// 注销当前 widget 的登记，返回「已无人使用」时要取消的 id 集合
  Set<int> _unregister() {
    final cancelId = _cancelId;
    final provider = _registered;
    _registered = null;
    if (cancelId == null || provider == null) return const {};

    final set = _activeRefs[provider];
    if (set == null) return const {};
    set.remove(cancelId);
    if (set.isNotEmpty) return const {};

    _activeRefs.remove(provider);
    return {cancelId};
  }

  @override
  void dispose() {
    final settled = _settled;
    final provider = _registered ?? _baseProvider();
    final ids = _unregister();
    super.dispose();

    if (settled || ids.isEmpty) return;

    // 等这一帧的销毁走完再取消：本 State 的 dispose 早于子 Image 的 dispose，
    // 立刻取消会让本帧仍在使用的 Image 收到错误。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // 先摘掉缓存里的 pending 条目：否则被中断的 completer 会一直挂在
      // ImageCache 里，滚回来复用它，图片永远出不来。
      unawaited(_evictQuietly(provider));
      for (final id in ids) {
        RustSyncHttp.cancelRequest(id);
      }
    });
  }

  Future<void> _evictQuietly(ImageProvider provider) async {
    try {
      await provider.evict();
    } catch (_) {
      // 清缓存失败不影响取消
    }
  }

  @override
  Widget build(BuildContext context) {
    final withProgress = widget.progressIndicatorBuilder != null;
    return Image(
      // Image 组件本身没有 cacheWidth 参数，_provider() 里已显式套了 ResizeImage。
      image: _provider(),
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      gaplessPlayback: widget.gaplessPlayback,
      loadingBuilder: !withProgress
          ? null
          : (context, child, progress) {
              // progress 为 null 表示已解码完成
              if (progress == null) return child;
              return widget.progressIndicatorBuilder!(
                context,
                widget.imageUrl,
                RustImageProgress(
                  progress.cumulativeBytesLoaded,
                  progress.expectedTotalBytes,
                ),
              );
            },
      frameBuilder: withProgress
          ? null
          : (context, child, frame, wasSynchronouslyLoaded) {
              // 出帧即算加载结束，此后不该再取消
              if (wasSynchronouslyLoaded || frame != null) {
                _settled = true;
                return child;
              }
              return widget.placeholder?.call(context, widget.imageUrl) ??
                  const Center(child: CircularProgressIndicator());
            },
      errorBuilder: (context, error, stackTrace) {
        _settled = true;
        return widget.errorWidget?.call(context, widget.imageUrl, error) ??
            const Icon(Icons.error);
      },
    );
  }
}

/// 图片下载进度（对应 `CachedNetworkImage` 的 `DownloadProgress`）
class RustImageProgress {
  const RustImageProgress(this.downloadedBytes, this.totalBytes);

  final int downloadedBytes;

  /// 服务端没给 `Content-Length` 时为 null
  final int? totalBytes;

  /// 0..1；总大小未知时为 null
  double? get progress {
    final total = totalBytes;
    if (total == null || total <= 0) return null;
    return (downloadedBytes / total).clamp(0.0, 1.0);
  }
}
