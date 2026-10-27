import Flutter
import UIKit
import AVFAudio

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

    // 其它 App 是否正在放音频（进入画中画会激活 .playback 会话、打断它们）
    // AVAudioSession.isOtherAudioPlaying 是系统公开 API，可安全读取。
    if let audioRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "LegavaAudio") {
      let audioChannel = FlutterMethodChannel(
        name: "legava/audio",
        binaryMessenger: audioRegistrar.messenger()
      )
      audioChannel.setMethodCallHandler { call, result in
        switch call.method {
        case "isOtherAudioPlaying":
          result(AVAudioSession.sharedInstance().isOtherAudioPlaying)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }
}
