/// 全局 Riverpod 容器
///
/// 应用内**只允许存在一个** ProviderContainer。UI、后台 isolate
/// （MediaButtonReceiver）以及 Web 服务等非 Widget 入口，都必须通过
/// [appContainer] 访问 provider。
///
/// ## 为什么必须共用同一个容器
///
/// `readBookProvider` / `readAloudProvider` / `audioPlayProvider` /
/// `cacheBookProvider` 在被读取时会**新建一个 notifier 实例**。若某个入口另起
/// 容器，它会拿到一套全新的、与界面无关的 notifier，造成两类故障：
///
/// 1. **状态分裂** —— 媒体按钮（耳机线控、锁屏控件）操作 A 实例，界面 watch
///    B 实例，双方互不可见；
/// 2. **逻辑静默失效** —— 临时容器里的 notifier 始终是初始状态（如
///    `state.book == null`），基于它的判断永远为 false，功能等于没写。
///
/// 因此所有非 Widget 入口统一使用 [appContainer]，不要自建 `ProviderContainer()`。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 应用全局唯一的容器
///
/// 生命周期与进程一致，**不要 dispose** —— 后台 isolate 需要在整个进程
/// 生命周期内持续访问它。
late final ProviderContainer appContainer;

/// 初始化全局容器
///
/// 只能在启动流程中调用一次；重复调用会抛出 LateInitializationError。
void initAppContainer({List<ProviderObserver>? observers}) {
  appContainer = ProviderContainer(observers: observers);
}
