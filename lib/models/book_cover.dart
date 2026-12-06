/// 书籍封面管理 - 对应原 Android 项目的 BookCover.kt
///
/// 负责：
/// - 默认封面管理
/// - 封面加载配置
/// - 封面缓存
library;

import 'dart:io';

import '../utils/file_utils.dart';

import 'dart:convert'; // jsonDecode
import 'dart:ui' as ui; // ImageFilter

import 'package:flutter/services.dart'; // rootBundle, Uint8List

import '../utils/json_extensions.dart';

import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../data/app_database.dart'; // appDb
import '../data/entities/cache.dart';
import '../data/entities/book.dart'; // Book
import '../models/analyze_rule/analyze_url.dart'; // AnalyzeUrl
import '../models/analyze_rule/analyze_rule_tool.dart'; // AnalyzeRule
import '../helpers/cache_manager.dart'; // cacheGet, cachePut, cacheDelete
import '../helpers/default_data.dart'; // DefaultData
import '../helpers/image_loader.dart'; // ImageLoader
import '../helpers/config/app_config.dart'; // AppConfig
import '../utils/network_utils.dart'; // NetworkUtils
import '../constants/app_log.dart'; // AppLog

import 'package:legava/utils/http_header_utils.dart';

/// 封面规则数据类（对应原项目的 data class CoverRule）
///
/// 用于定义封面搜索和加载规则
class CoverRule {
  /// 是否启用
  bool enable;

  /// 搜索 URL
  String searchUrl;

  /// 封面提取规则
  String coverRule;

  /// 并发率限制
  String? concurrentRate;

  /// 登录 URL
  String? loginUrl;

  /// 登录 UI 配置
  String? loginUi;

  /// 请求头
  String? header;

  /// JS 库
  String? jsLib;

  /// 是否启用 Cookie Jar
  bool? enabledCookieJar;

  CoverRule({
    this.enable = true,
    required this.searchUrl,
    required this.coverRule,
    this.concurrentRate,
    this.loginUrl,
    this.loginUi,
    this.header,
    this.jsLib,
    this.enabledCookieJar = false,
  });

  /// 从 JSON 创建实例
  factory CoverRule.fromJson(Map<String, dynamic> json) {
    return CoverRule(
      enable: json['enable'] ?? true,
      searchUrl: json['searchUrl'] ?? '',
      coverRule: json['coverRule'] ?? '',
      concurrentRate: json['concurrentRate'],
      loginUrl: json['loginUrl'],
      loginUi: json['loginUi'],
      header: json['header'],
      jsLib: json['jsLib'],
      enabledCookieJar: json['enabledCookieJar'] ?? false,
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'enable': enable,
      'searchUrl': searchUrl,
      'coverRule': coverRule,
      'concurrentRate': concurrentRate,
      'loginUrl': loginUrl,
      'loginUi': loginUi,
      'header': header,
      'jsLib': jsLib,
      'enabledCookieJar': enabledCookieJar,
    };
  }

  /// 获取标签（对应原项目的 getTag()）
  String getTag() => searchUrl;

  /// 获取键（对应原项目的 getKey()）
  String getKey() => searchUrl;
}

/// 书籍封面管理器
class BookCover {
  /// 封面规则配置键
  static const String coverRuleConfigKey = 'legadoCoverRuleConfig';

  /// 配置文件名
  static const String configFileName = 'coverRule.json';

  /// 是否绘制书名
  static bool drawBookName = true;

  /// 是否绘制作者
  static bool drawBookAuthor = true;

  /// 默认封面路径
  static String? _defaultCoverPath;

  /// 默认封面图片字节缓存（避免 AssetImage 触发 rootBundle.load 被 drift 阻塞）
  static Uint8List? _defaultCoverBytes;

  /// 预加载默认封面图片字节（必须在 drift 初始化之前调用）
  ///
  /// 原因：AssetImage 解析时调用 rootBundle.load()，会被 drift 的
  /// NativeDatabase.createInBackground 后台 Isolate 干扰导致永久阻塞。
  /// 预加载字节后，_getDefaultImageProvider() 改用 MemoryImage 返回缓存字节。
  static Future<void> preloadDefaultCover() async {
    if (_defaultCoverBytes != null) return;
    try {
      final byteData = await rootBundle.load('assets/image_cover_default.jpg');
      _defaultCoverBytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
    } catch (e) {
      AppLog().put('BookCover.preloadDefaultCover 加载失败', error: e);
    }
  }

  /// 初始化
  static Future<void> init() async {
    await _loadConfig();
    // 更新默认封面（对应原项目 init { upDefaultCover() }）
    // 在 _loadConfig 之后调用，确保 SharedPreferences 中的主题相关配置生效
    upDefaultCover();
  }

  /// 加载配置
  static Future<void> _loadConfig() async {
    final cacheDao = appDb.cacheDao;
    // 从缓存加载配置
    final cache = await cacheDao.get(coverRuleConfigKey);

    if (cache != null &&
        cache.value.value != null &&
        cache.value.value!.isNotEmpty) {
      try {
        // 使用 JsonExtensions.parseJson()
        final config = JsonExtensions.parseJson(cache.value.value!);
        if (config != null) {
          drawBookName = JsonExtensions.getBool(
            config,
            'drawBookName',
            defaultValue: true,
          );
          drawBookAuthor = JsonExtensions.getBool(
            config,
            'drawBookAuthor',
            defaultValue: true,
          );
          _defaultCoverPath = JsonExtensions.getString(config, 'defaultCover');
          if (_defaultCoverPath!.isEmpty) _defaultCoverPath = null;
        }
      } catch (e) {
        // 原项目无 AppLog 调用
      }
    }
  }

  /// 更新默认封面（对应原项目 upDefaultCover Line 63-84）
  ///
  /// 根据当前主题（日间/夜间）从 SharedPreferences 读取对应的配置：
  /// - drawBookName: 夜间使用 coverShowNameN，日间使用 coverShowName
  /// - drawBookAuthor: 夜间使用 coverShowAuthorN，日间使用 coverShowAuthor
  /// - _defaultCoverPath: 夜间使用 defaultCoverDark，日间使用 defaultCover
  static void upDefaultCover() {
    final isNightTheme = AppConfig.instance.isNightTheme;
    drawBookName = isNightTheme
        ? AppConfig.instance.coverShowNameN
        : AppConfig.instance.coverShowName;
    drawBookAuthor = isNightTheme
        ? AppConfig.instance.coverShowAuthorN
        : AppConfig.instance.coverShowAuthor;
    final path = isNightTheme
        ? AppConfig.instance.defaultCoverDark
        : AppConfig.instance.defaultCover;
    _defaultCoverPath = (path == null || path.isEmpty) ? null : path;
  }

  /// 保存配置
  static Future<void> saveConfig() async {
    final cacheDao = appDb.cacheDao;
    final config = {
      'drawBookName': drawBookName,
      'drawBookAuthor': drawBookAuthor,
      'defaultCover': _defaultCoverPath,
    };

    // 使用 JsonExtensions.encodeCompact()
    await cacheDao.insert(
      cache: Cache(
        key: coverRuleConfigKey,
        value: JsonExtensions.encodeCompact(config),
      ).toCompanion(),
    );
  }

  /// 保存封面规则（对应原项目的 fun saveCoverRule(json: String)）
  ///
  /// [json] JSON 字符串格式的封面规则配置
  static Future<void> saveCoverRule(String json) async {
    try {
      final config = JsonExtensions.parseJson(json);
      if (config == null) {
        return;
      }

      drawBookName = JsonExtensions.getBool(
        config,
        'drawBookName',
        defaultValue: true,
      );
      drawBookAuthor = JsonExtensions.getBool(
        config,
        'drawBookAuthor',
        defaultValue: true,
      );
      _defaultCoverPath = JsonExtensions.getString(config, 'defaultCover');
      if (_defaultCoverPath!.isEmpty) _defaultCoverPath = null;

      // 保存到缓存
      await saveConfig();
    } catch (e) {
      // 原项目无 AppLog 调用
    }
  }

  /// 获取配置（对应原项目的 getConfig）
  static Map<String, dynamic>? getConfig() {
    return {
      'drawBookName': drawBookName,
      'drawBookAuthor': drawBookAuthor,
      'defaultCover': _defaultCoverPath,
    };
  }

  /// 更新默认封面
  static Future<void> updateDefaultCover(String? path) async {
    _defaultCoverPath = path;
    await saveConfig();
  }

  /// 获取默认封面 Widget
  static Widget getDefaultCoverWidget({
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey[300],
        image: _defaultCoverPath != null && _defaultCoverPath!.isNotEmpty
            ? DecorationImage(
                // ResizeImage 限制解码尺寸，对齐原项目 Glide 自动降采样
                image: ResizeImage(
                  FileImage(File(_defaultCoverPath!)),
                  width: 360,
                ),
                fit: fit,
              )
            : null,
      ),
      child: _defaultCoverPath == null || _defaultCoverPath!.isEmpty
          ? Icon(
              Icons.book,
              size: width != null ? width * 0.5 : 50,
              color: Colors.grey[600],
            )
          : null,
    );
  }

  /// 加载封面（返回 ImageProvider）
  static ImageProvider loadCover(String? path, {bool loadOnlyWifi = false}) {
    // 如果路径为空，返回默认封面
    if (path == null || path.isEmpty) {
      return _getDefaultImageProvider();
    }

    // 如果是本地文件
    if (FileUtils.isAbsolutePath(path)) {
      // ResizeImage 限制解码尺寸，对齐原项目 Glide 自动降采样
      return ResizeImage(FileImage(File(path)), width: 360);
    }

    // 如果是网络图片
    if (path.startsWith('http://') || path.startsWith('https://')) {
      // 走 Rust 单栈（封面同样受站点指纹校验影响），缓存仍复用
      // DefaultCacheManager，见 ImageLoader.loadImageBytesCached。
      //
      // 必须套 ResizeImage：本地/资源封面都限了 360 宽，网络封面之前没有，
      // 会按**原始分辨率**解码（常见 800×1200）。列表里十几张一起解码时
      // 是纯 CPU + 内存开销，网络再快也要等——对齐上游 Glide 的降采样。
      return ResizeImage(RustNetworkImageProvider(path), width: 360);
    }

    // 其他情况，尝试作为资产图片
    return ResizeImage(AssetImage(path), width: 360);
  }

  /// 加载漫画图片（对应原项目 loadManga Line 138-161）
  ///
  /// 使用 ImageLoader.load 统一入口加载漫画图片。
  /// 原项目使用 Glide 加载，设置 mangaOption=true、override 宽度为屏幕宽度、
  /// diskCacheStrategy ALL、skipMemoryCache true。
  ///
  /// [url] 图片路径/URL
  /// [loadOnlyWifi] 是否仅在 WiFi 下加载
  /// [sourceOrigin] 来源 URL，用作 Referer 请求头
  ///
  /// 返回: 图片字节数据，失败返回 null
  static Future<Uint8List?> loadManga(
    String? url, {
    bool loadOnlyWifi = false,
    String? sourceOrigin,
  }) async {
    if (url == null || url.isEmpty) {
      return null;
    }
    // 仅 WiFi 加载限制（对应原项目 OkHttpStreamFetcher Line 61-64:
    // if (loadOnlyWifi && !appCtx.isWifiConnect) { callback.onLoadFailed(...); return }
    if (loadOnlyWifi && !await NetworkUtils.isWifiConnect()) {
      return null;
    }
    // 构建请求头（对应原项目 sourceOriginOption -> Referer）
    Map<String, String>? headers;
    if (sourceOrigin != null) {
      headers = {'Referer': refererOf(sourceOrigin)};
    }
    return ImageLoader().load(url, headers: headers);
  }

  /// 预加载漫画图片（对应原项目 preloadManga Line 163-178）
  ///
  /// 异步预加载图片到缓存。原项目使用 Glide.downloadOnly() 预加载到磁盘缓存。
  ///
  /// [url] 图片路径/URL
  /// [loadOnlyWifi] 是否仅在 WiFi 下加载
  /// [sourceOrigin] 来源 URL，用作 Referer 请求头
  static Future<void> preloadManga(
    String? url, {
    bool loadOnlyWifi = false,
    String? sourceOrigin,
  }) async {
    if (url == null || url.isEmpty) return;

    try {
      // 仅 WiFi 加载限制（对应原项目 OkHttpStreamFetcher Line 61-64）
      if (loadOnlyWifi && !await NetworkUtils.isWifiConnect()) {
        return;
      }
      // 构建请求头（对应原项目 sourceOriginOption -> Referer）
      Map<String, String>? headers;
      if (sourceOrigin != null) {
        headers = {'Referer': refererOf(sourceOrigin)};
      }
      // 使用 ImageLoader 加载图片字节并保存到缓存（对应原项目 Glide.downloadOnly()）
      final bytes = await ImageLoader().load(url, headers: headers);
      if (bytes != null) {
        await ImageLoader().saveToCache(url, bytes);
      }
    } catch (e) {
      // 原项目无 AppLog 调用
    }
  }

  /// 加载模糊封面（对应原项目 loadBlur Line 183-203）
  ///
  /// 返回模糊处理的封面 Widget。原项目使用 BlurTransformation(25) + CenterCrop。
  /// Flutter 使用 dart:ui 的 ImageFilter.blur + ImageFiltered 实现模糊效果。
  ///
  /// 注意：与原项目返回 `RequestBuilder<Drawable>` 不同，Flutter 端返回 Widget，
  /// 因为 Flutter 的模糊效果在 Widget 层通过 ImageFiltered 实现，
  /// 无法直接在 ImageProvider 层应用模糊。
  ///
  /// 返回 [BlurCoverView]（StatefulWidget），可通过 GlobalKey 调用
  /// `BlurCoverViewState.reload()` 强制刷新模糊背景，用于详情页刷新按钮
  /// 同时刷新封面与模糊大背景（对应原项目 showCover 回调中重新加载 bg_book）。
  ///
  /// [url] 图片路径/URL
  /// [loadOnlyWifi] 是否仅在 WiFi 下加载
  /// [sourceOrigin] 来源 URL，用作 Referer 请求头
  /// [width] 宽度
  /// [height] 高度
  static Widget loadBlur(
    String? url, {
    bool loadOnlyWifi = false,
    String? sourceOrigin,
    double? width,
    double? height,
  }) {
    return BlurCoverView(
      url: url,
      loadOnlyWifi: loadOnlyWifi,
      sourceOrigin: sourceOrigin,
      width: width,
      height: height,
    );
  }

  /// 构建模糊封面 Widget（对应原项目 BlurTransformation(25) + CenterCrop）
  ///
  /// 使用 dart:ui ImageFilter.blur 实现高斯模糊。
  ///
  /// **sigma 值选择**：
  /// 原项目 `BlurTransformation(radius=25)` 使用 `Toolkit.blur(bitmap, 25)`，
  /// 底层为 RenderScript `ScriptIntrinsicBlur.setRadius(radius)`。
  /// RenderScript 的 radius 即高斯模糊的 sigma（范围 0..25），
  /// 故 Flutter `ImageFilter.blur(sigma=25)` 与原项目完全一致。
  ///
  /// **变换顺序对齐**：
  /// 原项目 Glide `.transform(BlurTransformation(25), CenterCrop())` 按顺序应用：
  /// 1. 先对完整位图应用 BlurTransformation（高斯模糊）
  /// 2. 再对模糊后的位图进行 CenterCrop（居中裁剪到目标尺寸）
  ///
  /// Flutter 实现相同效果：
  /// - 图片先以 `BoxFit.cover` 方式缩放填充（对应 Glide 降采样 + CenterCrop 的效果）
  /// - 使用 `ImageFilter.blur(tileMode: TileMode.clamp)` 对缩放后的图片进行模糊
  /// - `TileMode.clamp` 对应 RenderScript 的边缘重复模式，确保边缘模糊自然
  /// - 外层 `ClipRect` 裁剪掉模糊溢出的部分，对齐原项目的硬边界效果
  ///
  /// **结构说明**（严格对齐原项目 BookCover.loadBlur Line 183-203）：
  /// 原项目通过 `.thumbnail(loadBlur)` 使用默认封面模糊版本作为占位图，
  /// 实际图片加载完成后通过 `.transition(crossFade 1500)` 交叉淡入替换。
  /// Flutter 端使用 `FadeInImage` 实现相同行为：
  /// - `placeholder`: 默认封面（对应原项目 thumbnail = loadBlur）
  /// - `image`: 实际封面图片
  /// - `fadeInDuration: 1500ms`（对应原项目 crossFade 1500）
  /// - `ImageFiltered` 应用 `ImageFilter.blur(sigma=25)` 高斯模糊
  ///   （对应原项目 BlurTransformation(25)）
  /// - `RepaintBoundary` 隔离重绘范围，避免父级 rebuild 时重复计算
  /// 模糊半径，对齐原项目 `BlurTransformation(25)`
  ///
  /// 原项目链路：BlurTransformation(25) → Bitmap.stackBlur(25) →
  /// `Toolkit.blur(bitmap, radius = 25)`（RenderScript 语义，radius 取值 0..25）。
  static const double _blurRadius = 25.0;

  /// 高斯标准差，由 [_blurRadius] 换算而来
  ///
  /// RenderScript 的 radius 表示模糊「半径」，内部按 `sigma = radius / 3`
  /// 生成高斯核；而 Flutter 的 `ImageFilter.blur` 参数是标准差 sigma。
  /// 二者不是同一个量，不能把 radius 直接当作 sigma 传入。
  static const double _blurSigma = _blurRadius / 3;

  static Widget _buildBlurWidget(
    ImageProvider imageProvider, {
    double? width,
    double? height,
  }) {
    final defaultProvider = _getDefaultImageProvider();

    // 构建图片（带占位图淡入效果，对应原项目 thumbnail + crossFade 1500）
    // fit: BoxFit.cover 对应原项目的 CenterCrop 缩放效果
    final imageWidget = FadeInImage(
      placeholder: defaultProvider,
      image: imageProvider,
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 1500),
      imageErrorBuilder: (context, error, stackTrace) {
        return Image(
          image: defaultProvider,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        );
      },
    );

    // 应用模糊效果（对应原项目 BlurTransformation(25)）
    //
    // 原项目对位图做 Toolkit.blur(radius=25)（RenderScript 语义，radius 为
    // 模糊半径）；Flutter 的 ImageFilter.blur 取高斯标准差 sigma。
    // 两者不同名：此前直接传 sigma=25 使模糊强度约为原项目的 3 倍，
    // 背景糊到看不出封面内容，故按 sigma = radius / 3 换算（见 _blurSigma）。
    // tileMode: TileMode.clamp 确保边缘模糊自然，不出现透明边。
    // 注意：给 child 确定尺寸。ImageFiltered 不向 child 传递紧约束，
    // 若 child 尺寸解析为 0，模糊结果会被裁剪成空（背景完全不可见）。
    final blurredImage = ImageFiltered(
      imageFilter: ui.ImageFilter.blur(
        sigmaX: _blurSigma,
        sigmaY: _blurSigma,
        tileMode: TileMode.clamp,
      ),
      child: SizedBox.expand(child: imageWidget),
    );

    // 外层裁剪（对齐原项目 ImageView 边界 + Glide CenterCrop 的硬边界效果）
    // ClipRect 确保模糊后超出目标区域的部分被裁掉
    final croppedBlur = ClipRect(child: blurredImage);

    if (width != null || height != null) {
      return RepaintBoundary(
        child: SizedBox(width: width, height: height, child: croppedBlur),
      );
    }
    // 无显式尺寸时：填充父容器（用于 Stack with StackFit.expand 场景）
    return RepaintBoundary(child: croppedBlur);
  }

  /// 获取默认 ImageProvider
  static ImageProvider _getDefaultImageProvider() {
    if (_defaultCoverPath != null && _defaultCoverPath!.isNotEmpty) {
      // ResizeImage 限制解码尺寸，对齐原项目 Glide 自动降采样
      return ResizeImage(FileImage(File(_defaultCoverPath!)), width: 360);
    }

    // 优先使用预加载的字节（避免 AssetImage 触发 rootBundle.load 被 drift 阻塞）
    if (_defaultCoverBytes != null) {
      return MemoryImage(_defaultCoverBytes!);
    }

    // 返回占位图
    return const AssetImage('assets/image_cover_default.jpg');
  }

  /// 获取默认封面 ImageProvider（公开接口，供外部组件使用）
  ///
  /// 优先使用预加载字节避免 AssetImage 触发 rootBundle.load 被 drift 阻塞。
  static ImageProvider getDefaultCoverProvider() => _getDefaultImageProvider();

  /// 清除封面缓存（对应原项目的 clearCache）
  static Future<void> clearCache() async {
    try {
      // 清除 cached_network_image 的磁盘缓存
      await DefaultCacheManager().emptyCache();
    } catch (e) {
      // 原项目无 AppLog 调用
    }
  }

  /// 预加载封面（对应原项目的 preloadCover）
  ///
  /// [path] 图片路径
  /// [context] BuildContext（用于 precacheImage）
  static Future<void> preloadCover(String? path, BuildContext? context) async {
    if (path == null || path.isEmpty) return;

    try {
      // 如果是网络图片，预加载到缓存
      if (path.startsWith('http://') || path.startsWith('https://')) {
        final imageProvider = RustNetworkImageProvider(path);

        if (context != null) {
          // 使用 precacheImage 预加载到内存缓存
          await precacheImage(imageProvider, context);
        } else {
          // 没有 context 时，直接访问以触发缓存
          await imageProvider.evict();
        }
      }
    } catch (e) {
      // 原项目无 AppLog 调用
    }
  }

  /// 搜索封面（对应原项目 BookCover.searchCover Line 214-232）
  ///
  /// 使用封面规则配置搜索书籍封面
  ///
  /// [book] 书籍对象
  /// 返回: 封面 URL，如果未找到则返回 null
  static Future<String?> searchCover(Book book) async {
    try {
      // 1. 获取封面规则配置（对应原项目 Line 215）
      final config = await getCoverRule();
      if (!config.enable ||
          config.searchUrl.isEmpty ||
          config.coverRule.isEmpty) {
        return null;
      }

      // 2. 创建 AnalyzeUrl 并发起请求（对应原项目 Line 219-226）
      final analyzeUrl = AnalyzeUrl(
        mUrl: config.searchUrl,
        key: book.name,
        source: config,
      );
      final response = await analyzeUrl.getStrResponseAwait();

      // 3. 创建 AnalyzeRule 并解析封面 URL（对应原项目 Line 227-231）
      final analyzeRule = AnalyzeRule(ruleData: book);
      analyzeRule.setContent(response.body);
      analyzeRule.setRedirectUrl(response.url);
      final coverUrl = await analyzeRule.getStringAsync(
        config.coverRule,
        isUrl: true,
      );

      if (coverUrl.isNotEmpty) {
        return coverUrl;
      }

      return null;
    } catch (e) {
      // 原项目无 AppLog 调用
      return null;
    }
  }

  /// 获取封面规则（对应原项目 getCoverRule Line 205-207）
  ///
  /// **返回值**：
  /// - 如果缓存中有配置，返回缓存的配置
  /// - 否则返回默认配置（从 assets/defaultData/coverRule.json 加载）
  static Future<CoverRule> getCoverRule() async {
    final config = await getCoverRuleConfig();
    if (config != null) {
      return config;
    }
    return DefaultData.coverRule;
  }

  /// 获取封面规则配置（对应原项目 getConfig Line 209-212）
  ///
  /// 从 CacheManager 获取封面规则配置
  ///
  /// **返回值**：
  /// - 如果缓存中存在有效配置，返回 CoverRule 对象
  /// - 否则返回 null
  static Future<CoverRule?> getCoverRuleConfig() async {
    try {
      // 从 CacheManager 获取 JSON 字符串（对应原项目 CacheManager.get(coverRuleConfigKey)）
      final jsonStr = await cacheGet(coverRuleConfigKey);

      if (jsonStr == null || jsonStr.isEmpty) {
        return null;
      }

      // 解析 JSON（对应原项目 GSON.fromJsonObject<CoverRule>(json).getOrNull()）
      final jsonMap = jsonDecode(jsonStr) as Map<String, dynamic>;
      return CoverRule.fromJson(jsonMap);
    } catch (e) {
      // 原项目无 AppLog 调用
      return null;
    }
  }

  /// 保存封面规则（对应原项目 saveCoverRule Line 234-237）
  ///
  /// [config] 封面规则对象
  static Future<void> saveCoverRuleObj(CoverRule config) async {
    // 转换为 JSON（对应原项目 GSON.toJson(config)）
    final json = JsonExtensions.encode(config.toJson());
    await saveCoverRule(json);
  }

  /// 删除封面规则（对应原项目 delCoverRule Line 243-245）
  static Future<void> delCoverRule() async {
    // 从 CacheManager 删除（对应原项目 CacheManager.delete(coverRuleConfigKey)）
    await cacheDelete(coverRuleConfigKey);
  }
}

/// 模糊封面视图 - 对应原项目 BookCover.loadBlur 返回的模糊背景 Widget
///
/// 功能：
/// - 显示模糊处理后的封面图片（BlurTransformation(25) + CenterCrop 效果）
/// - 支持通过 GlobalKey 调用 [BlurCoverViewState.reload] 强制刷新
///   （清除图片缓存并重建 Widget，重新加载图片）
///
/// 用途：书籍详情页点击刷新按钮时，同时刷新封面（CoverImageView）和
/// 模糊大背景（BlurCoverView），对应原项目 showCover 回调中重新加载 bg_book。
///
/// 内部通过 [BookCover._buildBlurWidget] 构建模糊效果，
/// 通过 [BookCover._getDefaultImageProvider] 获取默认封面回退。
class BlurCoverView extends StatefulWidget {
  /// 图片路径/URL
  final String? url;

  /// 是否仅在 WiFi 下加载
  final bool loadOnlyWifi;

  /// 来源 URL，用作 Referer 请求头
  final String? sourceOrigin;

  /// 宽度
  final double? width;

  /// 高度
  final double? height;

  const BlurCoverView({
    super.key,
    this.url,
    this.loadOnlyWifi = false,
    this.sourceOrigin,
    this.width,
    this.height,
  });

  @override
  State<BlurCoverView> createState() => BlurCoverViewState();
}

/// 模糊封面视图 State
///
/// 提供 [reload] 方法供外部通过 GlobalKey 调用，强制刷新模糊背景。
class BlurCoverViewState extends State<BlurCoverView> {
  /// 解析当前 url 对应的 ImageProvider（对应原项目 ImageLoader.load(context, path)）
  ///
  /// 逻辑与原 BookCover.loadBlur 一致：
  /// - useDefaultCover 或 url 为空：返回默认封面
  /// - loadOnlyWifi 且非 WiFi：返回默认封面
  /// - http(s)://：RustNetworkImageProvider（带 Referer header）
  /// - /开头：FileImage
  /// - 其他：AssetImage
  ImageProvider _resolveProvider() {
    // 如果使用默认封面或 URL 为空，使用默认封面的模糊效果
    // （对应原项目 if (AppConfig.useDefaultCover) return loadBlur）
    if (AppConfig.instance.useDefaultCover ||
        widget.url == null ||
        widget.url!.isEmpty) {
      return BookCover._getDefaultImageProvider();
    }

    // 仅 WiFi 加载限制（对应原项目 OkHttpStreamFetcher Line 61-64:
    // loadOnlyWifi 且非 WiFi 时加载失败，回退到默认封面模糊效果）
    if (widget.loadOnlyWifi && !NetworkUtils.isWifiConnectSync) {
      return BookCover._getDefaultImageProvider();
    }

    // 构建请求头（对应原项目 sourceOriginOption -> Referer）
    final url = widget.url!;
    Map<String, String>? headers;
    if (widget.sourceOrigin != null) {
      headers = {'Referer': refererOf(widget.sourceOrigin)};
    }

    // 根据路径类型选择 ImageProvider
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return CachedNetworkImageProvider(url, headers: headers);
    } else if (FileUtils.isAbsolutePath(url)) {
      return FileImage(File(FileUtils.filePathFromUri(url)));
    } else {
      return AssetImage(url);
    }
  }

  /// 强制刷新模糊背景（功能增强：供外部通过 GlobalKey 调用）
  ///
  /// 用途：书籍详情页点击刷新按钮时，与 CoverImageView.reload() 同时调用，
  /// 刷新封面与模糊大背景，对应原项目 showCover 中重新加载 bg_book。
  ///
  /// - 清除图片缓存（网络图片重新下载，本地图片重新读取）
  /// - setState 触发重建，重新解析图片
  Future<void> reload() async {
    final url = widget.url;
    // useDefaultCover 时无网络图片缓存可清，直接重建
    if (url != null && url.isNotEmpty && !AppConfig.instance.useDefaultCover) {
      try {
        if (url.startsWith('http://') || url.startsWith('https://')) {
          final headers = widget.sourceOrigin != null
              ? {'Referer': refererOf(widget.sourceOrigin)}
              : null;
          await CachedNetworkImageProvider(url, headers: headers).evict();
        } else if (FileUtils.isAbsolutePath(url)) {
          await FileImage(File(FileUtils.filePathFromUri(url))).evict();
        }
      } catch (e) {
        // 缓存清除失败不阻塞重建
      }
    }
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return BookCover._buildBlurWidget(
      _resolveProvider(),
      width: widget.width,
      height: widget.height,
    );
  }
}
