import 'package:legava/view_models/read/page/entities/text_page.dart';

/// 布局进度监听器 - 对应原 Android 项目的 LayoutProgressListener.kt
abstract class LayoutProgressListener {
  void onLayoutStart(int totalChapters);
  void onLayoutProgress(int completedChapters);
  void onLayoutComplete();

  /// 页面布局完成（对应原项目 Line 157）
  void onLayoutPageCompleted(int pageIndex, TextPage page) {}

  /// 布局异常（对应原项目 Line 127, 183）
  void onLayoutException(Exception e) {}
}
