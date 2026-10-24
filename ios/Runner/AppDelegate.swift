import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // 剪贴板变化计数（供 Dart 侧判断"内容是否变了"）
    //
    // iOS 没有跨应用的剪贴板变化通知：UIPasteboard.changedNotification 只在本
    // App 自己写入时触发。但 UIPasteboard.changeCount 是**免提示**的计数器，
    // 任何 App 写入都会 +1，轮询它不会触发系统「允许粘贴」弹窗。
    // 因此 Dart 侧先用 changeCount 判断变化，只有变了才去读内容。
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LegavaClipboard") {
      let channel = FlutterMethodChannel(
        name: "legava/clipboard",
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "changeCount":
          result(UIPasteboard.general.changeCount)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }
}
