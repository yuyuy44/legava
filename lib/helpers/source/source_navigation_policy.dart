/// 书源网页跳转的抑制策略（对应原项目 `SourceNavigationPolicy`）
///
/// 原项目的判定是**两个条件同时成立**才抑制：
///
/// ```kotlin
/// internal fun shouldSuppressSourceNavigation(enabled: Boolean, context: CoroutineContext) =
///     enabled && context[SuppressSourceNavigation] != null
/// ```
///
/// - `enabled` = `AppConfig.blockSourceNavigation`（用户开关「禁止网页跳转」）
/// - `SuppressSourceNavigation` = 只在**校验流程**里挂上的协程上下文元素
///
/// 也就是说：开关打开后，**只有校验时**不弹网页；正常阅读/搜索书源时仍可跳转。
///
/// legava 此前是「开关打开就全局抑制」，会让正常使用书源时也跳不了页面，
/// 与原项目不一致。这里补上「校验上下文」这一维。
class SourceNavigationPolicy {
  /// 当前是否处于校验流程（进入深度，支持嵌套）
  static int _checkingDepth = 0;

  /// 是否处于校验上下文
  static bool get inCheckContext => _checkingDepth > 0;

  /// 读取当前书源网页跳转是否应被抑制
  ///
  /// [blockNavigation] 传 `AppConfig.instance.blockSourceNavigation`。
  static bool shouldSuppress(bool blockNavigation) =>
      blockNavigation && inCheckContext;

  /// 进入校验上下文（配合 [exit] 成对使用，异常路径也要保证退出）
  static void enter() => _checkingDepth++;

  /// 退出校验上下文
  static void exit() {
    if (_checkingDepth > 0) _checkingDepth--;
  }

  /// 在在校验上下文中执行 [body]
  ///
  /// 对应原项目的 `withContext(SuppressSourceNavigation) { ... }`。
  static Future<T> run<T>(Future<T> Function() body) async {
    enter();
    try {
      return await body();
    } finally {
      exit();
    }
  }
}
