import 'package:flutter/widgets.dart';

/// 全局 NavigatorState key
///
/// 放在 utils 而非 ui/app_router.dart：模型层（如 AnalyzeUrl 的 WebView 模式）
/// 需要拿 BuildContext，若直接 import lib/ui/ 下的文件就形成
/// models → ui 的反向依赖。由 UI 层持有同一个 key 实例即可，
/// 依赖方向保持为 UI → 模型。
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
