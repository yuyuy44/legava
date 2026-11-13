import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:legava/utils/app_i18n.dart';

import '../entities/base_manga_page.dart';

/// 页面类型枚举
enum MangaPageType {
  loading, // 加载中
  content, // 内容页
  error, // 错误页
}

/// 漫画 ViewHolder - 对应原 Android 项目的 MangaVH.kt
///
/// 原项目使用 ViewBinding 管理页面和加载状态视图
/// Flutter 可以使用 StatelessWidget/StatefulWidget 替代
class MangaVH {
  final MangaPageType type;
  final BaseMangaPage? page;
  final String? errorMessage;

  const MangaVH({required this.type, this.page, this.errorMessage});

  /// 创建加载中视图
  factory MangaVH.loading() {
    return const MangaVH(type: MangaPageType.loading);
  }

  /// 创建内容页视图
  factory MangaVH.content(BaseMangaPage page) {
    return MangaVH(type: MangaPageType.content, page: page);
  }

  /// 创建错误页视图
  factory MangaVH.error(String message) {
    return MangaVH(type: MangaPageType.error, errorMessage: message);
  }

  /// 构建 Widget
  Widget buildWidget() {
    switch (type) {
      case MangaPageType.loading:
        return const Center(child: CircularProgressIndicator());
      case MangaPageType.content:
        if (page == null) {
          return const SizedBox.shrink();
        }
        // BaseMangaPage 已添加 imageUrl getter
        return EmptyView(text: AppI18n.t('image_loading'));
      case MangaPageType.error:
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error, size: 48, color: Colors.red),
              const SizedBox(height: 8),
              Text(errorMessage ?? AppI18n.t('unknown_error')),
            ],
          ),
        );
    }
  }
}
