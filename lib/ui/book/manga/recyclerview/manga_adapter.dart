import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/image_loader.dart';
import 'package:legava/utils/app_i18n.dart';

import '../entities/base_manga_page.dart';
import '../entities/reader_loading.dart';
import '../entities/epaper_transformation.dart';
import '../entities/grayscale_transformation.dart';
import '../config/manga_color_filter_config.dart';

/// 视图类型常量
class MangaViewType {
  static const int loadingView = 0;
  static const int contentView = 1;
}

/// DiffUtil 回调 - 用于差异对比
class MangaDiffCallback {
  /// 判断是否是同一个项目（基于 URL）
  static bool areItemsTheSame(dynamic oldItem, dynamic newItem) {
    if (oldItem is ReaderLoading && newItem is ReaderLoading) {
      return newItem.mMessage == oldItem.mMessage;
    } else if (oldItem is BaseMangaPage && newItem is BaseMangaPage) {
      return oldItem.imageUrl == newItem.imageUrl;
    }
    return false;
  }

  /// 判断内容是否相同
  static bool areContentsTheSame(dynamic oldItem, dynamic newItem) {
    if (oldItem is ReaderLoading && newItem is ReaderLoading) {
      return oldItem == newItem;
    } else if (oldItem is BaseMangaPage && newItem is BaseMangaPage) {
      return oldItem == newItem;
    }
    return false;
  }
}

/// 漫画适配器 - 对应原 Android 项目的 MangaAdapter.kt
///
/// 实现功能：
/// - 图片加载和管理
/// - DiffUtil 差异对比优化
/// - ViewHolder 类型管理（LOADING_VIEW, CONTENT_VIEW）
/// - 预加载支持（PreloadModelProvider）
/// - 色彩滤镜支持（setMangaImageColorFilter）
/// - EInk 电纸屏变换（enableMangaEInk, updateThreshold）
/// - 灰度变换（enableGray）
/// - 图片加载重试机制（loadImageWithRetry）
class MangaAdapter extends ChangeNotifier {
  final List<dynamic> _items = [];
  final List<Widget Function(BuildContext)> _footerViews = [];

  /// 是否横向滚动（对应原项目 isHorizontal）
  bool isHorizontal = false;

  /// 色彩滤镜配置（对应原项目 mConfig: MangaColorFilterConfig）
  MangaColorFilterConfig? _mConfig;

  /// 当前变换（对应原项目 mTransformation: BitmapTransformation?）
  /// Flutter 中使用 ColorFilter 替代 BitmapTransformation
  ColorFilter? _mTransformation;

  /// 当前 EInk 阈值（对应原项目 currentMangaEInkThreshold）
  int _currentMangaEInkThreshold = 0;

  List<dynamic> get items => _items;
  int get itemCount => getActualItemCount() + getFooterCount();
  bool get isEmpty => _items.isEmpty;
  bool get isNotEmpty => !isEmpty;

  /// 获取当前色彩滤镜配置
  MangaColorFilterConfig? get mConfig => _mConfig;

  /// 获取当前变换（ColorFilter）
  ColorFilter? get mTransformation => _mTransformation;

  /// 获取当前 EInk 阈值
  int get currentMangaEInkThreshold => _currentMangaEInkThreshold;

  /// 获取指定位置的项目
  dynamic getItem(int position) {
    if (position < 0 || position >= _items.length) return null;
    return _items[position];
  }

  /// 获取所有项目
  List<dynamic> getItems() => List.unmodifiable(_items);

  /// 提交列表数据（带 DiffUtil 优化）
  void submitList(List<dynamic> newItems, {VoidCallback? onComplete}) {
    // 简单的差异对比实现
    final shouldNotify = _shouldNotifyChange(newItems);

    _items.clear();
    _items.addAll(newItems);

    if (shouldNotify) {
      notifyListeners();
      onComplete?.call();
    }
  }

  /// 判断是否需要通知更新
  bool _shouldNotifyChange(List<dynamic> newItems) {
    if (_items.length != newItems.length) return true;

    for (int i = 0; i < _items.length; i++) {
      if (!MangaDiffCallback.areContentsTheSame(_items[i], newItems[i])) {
        return true;
      }
    }
    return false;
  }

  /// 添加底部视图
  void addFooterView(Widget Function(BuildContext) footerBuilder) {
    _footerViews.add(footerBuilder);
    notifyListeners();
  }

  /// 移除底部视图
  void removeFooterView(Widget Function(BuildContext) footerBuilder) {
    final index = _footerViews.indexOf(footerBuilder);
    if (index >= 0) {
      _footerViews.removeAt(index);
      notifyListeners();
    }
  }

  /// 获取底部视图数量
  int getFooterCount() => _footerViews.length;

  /// 获取实际项目数量（不含底部视图）
  int getActualItemCount() => _items.length;

  /// 判断是否为底部视图位置
  bool isFooter(int position) => position >= getActualItemCount();

  /// 获取视图类型
  int getItemViewType(int position) {
    if (isFooter(position)) {
      return 2 + position - getActualItemCount(); // TYPE_FOOTER_VIEW + offset
    }

    final item = getItem(position);
    if (item is BaseMangaPage) {
      return MangaViewType.contentView;
    } else if (item is ReaderLoading) {
      return MangaViewType.loadingView;
    }
    throw Exception('Unknown view type!');
  }

  /// 获取预加载项目（对应原项目 PreloadModelProvider.getPreloadItems）
  List<dynamic> getPreloadItems(int position) {
    if (isEmpty || position >= _items.length) {
      return [];
    }
    return _items.sublist(position, position + 1);
  }

  /// 获取预加载请求构建器（对应原项目 PreloadModelProvider.getPreloadRequestBuilder）
  String? getPreloadImageUrl(dynamic item) {
    if (item is BaseMangaPage) {
      return item.imageUrl;
    }
    return null;
  }

  // ==================== 色彩滤镜支持（对应原项目 setMangaImageColorFilter）====================

  /// 设置漫画图片色彩滤镜（对应原项目 setMangaImageColorFilter Line 248-251）
  ///
  /// 根据 [config] 中的 RGBA 值生成 ColorFilter.matrix
  /// 矩阵逻辑：将每个通道值减去配置值（反向调整）
  void setMangaImageColorFilter(MangaColorFilterConfig config) {
    _mConfig = config;
    notifyListeners();
  }

  /// 获取色彩滤镜 ColorFilter（对应原项目 PageViewHolder.setImageColorFilter Line 112-128）
  ///
  /// 根据 [_mConfig] 的 RGBA 值生成 ColorFilter.matrix
  /// 矩阵逻辑与原项目一致：每个通道乘以 (255 - config) / 255
  ColorFilter? getImageColorFilter() {
    final config = _mConfig;
    if (config == null) return null;
    if (config.r == 0 && config.g == 0 && config.b == 0 && config.a == 0) {
      return null;
    }

    // 校验 ARGB 值范围（对应原项目 require 块 Line 113-119）
    assert(
      config.r >= 0 &&
          config.r <= 255 &&
          config.g >= 0 &&
          config.g <= 255 &&
          config.b >= 0 &&
          config.b <= 255 &&
          config.a >= 0 &&
          config.a <= 255,
      'ARGB values must be between 0-255',
    );

    // 构建颜色矩阵（对应原项目 Line 121-126）
    final matrix = <double>[
      (255 - config.r) / 255.0,
      0,
      0,
      0,
      0,
      0,
      (255 - config.g) / 255.0,
      0,
      0,
      0,
      0,
      0,
      (255 - config.b) / 255.0,
      0,
      0,
      0,
      0,
      0,
      (255 - config.a) / 255.0,
      0,
    ];

    return ColorFilter.matrix(matrix);
  }

  // ==================== EInk 电纸屏变换（对应原项目 enableMangaEInk, updateThreshold）====================

  /// 启用/禁用 EInk 电纸屏模式（对应原项目 enableMangaEInk Line 253-261）
  ///
  /// [enable] 是否启用
  /// [value] 二值化阈值（0-255）
  void enableMangaEInk(bool enable, int value) {
    if (enable) {
      _currentMangaEInkThreshold = value;
      _mTransformation = EpaperTransformation(threshold: value).colorFilter;
    } else {
      _mTransformation = null;
    }
    notifyListeners();
  }

  /// 更新 EInk 阈值（对应原项目 updateThreshold Line 263-269）
  ///
  /// 仅当阈值变化时更新变换并通知
  void updateThreshold(int mangaEInkThreshold) {
    if (_currentMangaEInkThreshold != mangaEInkThreshold) {
      _currentMangaEInkThreshold = mangaEInkThreshold;
      _mTransformation = EpaperTransformation(threshold: mangaEInkThreshold)
          .colorFilter;
      notifyListeners();
    }
  }

  // ==================== 灰度变换（对应原项目 enableGray）====================

  /// 启用/禁用灰度模式（对应原项目 enableGray Line 272-279）
  ///
  /// [enable] 是否启用灰度
  void enableGray(bool enable) {
    if (enable) {
      _mTransformation = GrayscaleTransformation.colorFilter;
    } else {
      _mTransformation = null;
    }
    notifyListeners();
  }

  // ==================== 图片加载重试机制 ====================

  /// 图片加载最大重试次数
  static const int maxRetryCount = 3;

  /// 构建带重试机制的图片 Widget（对应原项目 MangaVH.loadImageWithRetry）
  ///
  /// 图片加载失败后自动重试（最多 [maxRetryCount] 次）
  /// 重试间隔递增：1s, 2s, 4s
  ///
  /// [imageUrl] 图片 URL
  /// [httpHeaders] HTTP 请求头
  /// [placeholder] 加载中占位 Widget 构建器
  /// [errorWidget] 最终失败时的错误 Widget 构建器
  Widget loadImageWithRetry({
    required String imageUrl,
    Map<String, String>? httpHeaders,
    WidgetBuilder? placeholder,
    WidgetBuilder? errorWidget,
  }) {
    return _RetryableMangaImage(
      imageUrl: imageUrl,
      httpHeaders: httpHeaders,
      colorFilter: _mTransformation ?? getImageColorFilter(),
      placeholder: placeholder,
      errorWidget: errorWidget,
    );
  }
}

/// 带重试机制的漫画图片 Widget
///
/// 图片加载失败后自动重试（最多 3 次），重试间隔递增
class _RetryableMangaImage extends StatefulWidget {
  final String imageUrl;
  final Map<String, String>? httpHeaders;
  final ColorFilter? colorFilter;
  final WidgetBuilder? placeholder;
  final WidgetBuilder? errorWidget;

  const _RetryableMangaImage({
    required this.imageUrl,
    this.httpHeaders,
    this.colorFilter,
    this.placeholder,
    this.errorWidget,
  });

  @override
  State<_RetryableMangaImage> createState() => _RetryableMangaImageState();
}

class _RetryableMangaImageState extends State<_RetryableMangaImage> {
  int _retryCount = 0;
  Timer? _retryTimer;
  bool _isRetrying = false;

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  /// 计算重试间隔（递增：1s, 2s, 4s）
  Duration _getRetryDelay(int retryCount) {
    return Duration(seconds: 1 << retryCount); // 2^retryCount 秒
  }

  /// 触发重试
  void _retry() {
    if (_retryCount >= MangaAdapter.maxRetryCount) return;
    if (_isRetrying) return;

    _isRetrying = true;
    final delay = _getRetryDelay(_retryCount);
    _retryTimer = Timer(delay, () {
      if (!mounted) return;
      setState(() {
        _retryCount++;
        _isRetrying = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    // 使用 retryCount 作为 key，使 CachedNetworkImage 在重试时重新加载
    final imageWidget = RustNetworkImage(
      key: ValueKey('${widget.imageUrl}_$_retryCount'),
      imageUrl: widget.imageUrl,
      fit: BoxFit.fitWidth,
      width: double.infinity,
      httpHeaders: widget.httpHeaders,
      placeholder: (context, url) {
        if (widget.placeholder != null) {
          return widget.placeholder!(context);
        }
        return const Center(child: CircularProgressIndicator());
      },
      errorWidget: (context, url, error) {
        // 自动重试（最多 maxRetryCount 次）
        if (_retryCount < MangaAdapter.maxRetryCount && !_isRetrying) {
          _retry();
        }
        if (widget.errorWidget != null &&
            _retryCount >= MangaAdapter.maxRetryCount) {
          return widget.errorWidget!(context);
        }
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.grey),
              const SizedBox(height: 8),
              if (_retryCount < MangaAdapter.maxRetryCount)
                Text(
                  I18nFmt.loadFailedRetryingArg(
                    _retryCount + 1,
                    MangaAdapter.maxRetryCount,
                  ),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                )
              else
                Text(
                  AppI18n.t('load_failed'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        );
      },
    );

    // 应用色彩滤镜/变换（对应原项目 mTransformation）
    if (widget.colorFilter != null) {
      return ColorFiltered(
        colorFilter: widget.colorFilter!,
        child: imageWidget,
      );
    }

    return imageWidget;
  }
}
