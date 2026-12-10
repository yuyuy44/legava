import Flutter
import UIKit
import AVFAudio
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// 冷启动时 Flutter 侧还没注册通道，先把文件路径缓存下来
  private var pendingFiles: [String] = []
  private var seenIncomingFiles: Set<String> = []
  private var fileOpenChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // flutter_local_notifications 要求：把通知中心代理指向 AppDelegate，
    // 否则 App 在前台时收到的本地通知不会显示（后台/锁屏正常）。
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    }
    // 「用其它 App 打开」冷启动时，系统会在 launchOptions 里带文件 URL。
    // 此时通道尚未建立，handleIncomingFile 会把它存进 pendingFiles。
    if let url = launchOptions?[.url] as? URL, url.isFileURL {
      _ = handleIncomingFile(url)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// 接收从「文件」App / 其它 App 分享进来的文件
  ///
  /// Info.plist 里 CFBundleDocumentTypes 只是让本应用出现在候选列表，
  /// 真正的文件 URL 由这个回调送达。文件先复制进 Application Support/inbox，
  /// 避免系统清理 Documents/Inbox 后路径失效。
  override func application(
    _ application: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if url.isFileURL && handleIncomingFile(url) {
      return true
    }
    // legado:// 等自定义 scheme 仍交给 app_links / Flutter 插件处理
    return super.application(application, open: url, options: options)
  }

  /// 供 SceneDelegate 转发 iOS 13+ 的 file URL（同一份 inbox/通道逻辑）
  func handleIncomingFile(_ url: URL) -> Bool {
    let scoped = url.startAccessingSecurityScopedResource()
    defer {
      if scoped { url.stopAccessingSecurityScopedResource() }
    }
    do {
      let fm = FileManager.default
      let support = try fm.url(
        for: .applicationSupportDirectory,
        in: .userDomainMask,
        appropriateFor: nil,
        create: true
      )
      let inbox = support.appendingPathComponent("legava/inbox", isDirectory: true)
      try fm.createDirectory(at: inbox, withIntermediateDirectories: true)
      // 保留原始文件名；同名时用序号区分，不加 UUID 前缀，
      // 否则接收窗口展示和落盘都会带上系统生成的一串字符。
      let name = url.lastPathComponent
      let base = (name as NSString).deletingPathExtension
      let ext = (name as NSString).pathExtension
      var dest = inbox.appendingPathComponent(name)
      var index = 1
      while fm.fileExists(atPath: dest.path) {
        let candidate = ext.isEmpty
          ? "\(base) (\(index))"
          : "\(base) (\(index)).\(ext)"
        dest = inbox.appendingPathComponent(candidate)
        index += 1
      }
      try fm.copyItem(at: url, to: dest)
      // 系统 Inbox 里的原件不会被系统及时清理，复制成功后主动删掉；
      // 只删 Inbox 下的，绝不碰用户在「文件」App 里选中的原文件。
      if url.path.contains("/Inbox/") {
        try? fm.removeItem(at: url)
      }

      queueFile(dest.path)
      return true
    } catch {
      // 复制失败时仍尝试把原始路径交给 Dart（Inbox 文件短时间内可读）
      queueFile(url.path)
      return true
    }
  }

  /// 统一入队 + 通知：只发「有新文件」信号，路径由 Dart 主动拉取。
  /// 这样冷启动（Dart 未注册处理器）与热启动都不会丢事件或重复导入。
  private func queueFile(_ path: String) {
    guard seenIncomingFiles.insert(path).inserted else { return }
    pendingFiles.append(path)
    fileOpenChannel?.invokeMethod("onFilesAvailable", arguments: nil)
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

    // 外部文件打开（Info.plist 的 CFBundleDocumentTypes）。
    // Dart 侧 IosFileReceiver.register() 会先取走冷启动缓存，
    // 之后收到 onFilesAvailable 信号再拉取一次。
    if let fileRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "LegavaFileOpen") {
      let channel = FlutterMethodChannel(
        name: "legava/ios_file_open",
        binaryMessenger: fileRegistrar.messenger()
      )
      fileOpenChannel = channel
      channel.setMethodCallHandler { [weak self] call, result in
        switch call.method {
        case "getPendingFiles":
          let files = self?.pendingFiles ?? []
          self?.pendingFiles.removeAll()
          result(files)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }
}
