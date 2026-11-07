/// 无「当前规则上下文」时的 JS 兜底绑定
///
/// 上游 Rhino 里 `java` 绑定的是当前作用域的实例：
/// - 规则作用域：AnalyzeRule / AnalyzeUrl，拥有
///   `getString / getStringList / getElement / getElements / setContent /
///   reGetBook / refreshTocUrl` 这些依赖「当前 result / 规则」的方法；
/// - 书源脚本作用域（evalJS / JS 单文件源 / 发现页）：绑定的是书源实例，
///   **没有**这些方法，脚本调用会直接抛错。
///
/// 本端为了不让整段脚本因一个方法中断，给这些作用域注册安全兜底。
/// 但「静默返回空值」会让书源作者误以为是自己写错，故统一在这里：
/// 1. 记一条调试日志，说明是哪个 API 在哪个作用域被降级；
/// 2. 能真正实现的方法（刷新类）改为发对应事件，而不是空转。
library;

import '../constants/event_bus.dart';
import '../models/debug.dart';
import 'js_bridge.dart';

/// 注册规则上下文方法的兜底
///
/// [scopeLabel] 用于日志（如 `发现页` / `evalJS` / `JS 单文件源`）。
/// [sourceUrl] 用于调试面板按书源归类。
void registerRuleContextStubs(
  JsBridge bridge, {
  required String scopeLabel,
  String sourceUrl = '',
}) {
  void note(String api) {
    Debug.log(
      sourceUrl: sourceUrl,
      msg: '≡JS兼容提示: $api 在「$scopeLabel」作用域没有规则上下文，返回空值',
      print: false,
    );
  }

  // 返回空串的取值类方法
  for (final name in <String>['javaGetString']) {
    bridge.register(name, (args) {
      note(name);
      return '';
    });
  }
  // 返回空数组的列表类方法
  for (final name in <String>['javaGetStringList', 'javaGetElements']) {
    bridge.register(name, (args) {
      note(name);
      return <dynamic>[];
    });
  }
  bridge.register('javaGetElement', (args) {
    note('javaGetElement');
    return null;
  });
  bridge.register('javaSetContent', (args) {
    note('javaSetContent');
    return true;
  });

  // 刷新类方法：上游会重新拉取书籍/目录，本端发对应事件即可让界面刷新，
  // 比恒返回空串更接近真实语义。
  bridge.register('javaReGetBook', (args) {
    postEvent(EventBus.refreshBookInfo, sourceUrl);
    return true;
  });
  bridge.register('javaRefreshTocUrl', (args) {
    postEvent(EventBus.refreshBookToc, sourceUrl);
    return true;
  });
}
