/// iOS 边缘右滑返回策略
///
/// `PopScope(canPop: false)` 会整体关闭 iOS 的交互式边缘返回手势。
/// iOS 原生习惯是「右滑始终可退出当前页面」，搜索/多选/菜单态由各自的
/// 取消按钮收起；Android 则保留逐级收起状态的返回栈行为。
/// 仅用于非破坏性状态（搜索、多选、菜单、WebView 历史），
/// 有未保存编辑或数据丢失风险的页面不应使用。
library;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

bool allowIosSystemBack(bool androidCanPop) =>
    defaultTargetPlatform == TargetPlatform.iOS || androidCanPop;
