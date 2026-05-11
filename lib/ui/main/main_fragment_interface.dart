/// 主界面 Fragment 接口 - 对应原 Android 项目的 MainFragmentInterface.kt
library;

/// 主界面 Fragment 接口
///
/// 用于标识各个子页面（书架、发现、RSS、我的）的位置
abstract class MainFragmentInterface {
  /// 获取页面位置索引
  int? get position;
}
