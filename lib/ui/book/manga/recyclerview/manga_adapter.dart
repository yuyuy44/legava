import 'package:flutter/widgets.dart';
import '../entities/base_manga_page.dart';
import '../entities/reader_loading.dart';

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
class MangaAdapter extends ChangeNotifier {
  final List<dynamic> _items = [];
  final List<Widget Function(BuildContext)> _footerViews = [];

  List<dynamic> get items => _items;
  int get itemCount => getActualItemCount() + getFooterCount();
  bool get isEmpty => _items.isEmpty;
  bool get isNotEmpty => !isEmpty;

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
}
