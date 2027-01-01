import Flutter
import UIKit
import AVFAudio
import UserNotifications
import BackgroundTasks
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// 冷启动时 Flutter 侧还没注册通道，先把文件路径缓存下来
  private var pendingFiles: [String] = []
  private var seenIncomingFiles: Set<String> = []
  private var fileOpenChannel: FlutterMethodChannel?
  private var backgroundTaskChannel: FlutterMethodChannel?
  private var folderLinkChannel: FlutterMethodChannel?
  private var folderPickerDelegate: FolderPickerDelegate?
  private let linkedFolderBookmarkKey = "legava_linked_folder_bookmark"
  private let linkedFolderNameKey = "legava_linked_folder_name"
  private let bgProcessingId = "xy.legava.reader.autotask"
  private let bgRefreshId = "xy.legava.reader.autotask.refresh"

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
    // BGTaskScheduler 必须在 didFinishLaunching 结束前注册
    if #available(iOS 13.0, *) {
      registerBackgroundTasks()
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

  /// 注册 iOS 后台自动任务（对应上游 AutoTaskJobService）
  @available(iOS 13.0, *)
  private func registerBackgroundTasks() {
    BGTaskScheduler.shared.register(forTaskWithIdentifier: bgProcessingId, using: nil) { task in
      self.handleBackgroundAutoTask(task)
    }
    BGTaskScheduler.shared.register(forTaskWithIdentifier: bgRefreshId, using: nil) { task in
      self.handleBackgroundAutoTask(task)
    }
  }

  @available(iOS 13.0, *)
  private func handleBackgroundAutoTask(_ task: BGTask) {
    task.expirationHandler = {
      task.setTaskCompleted(success: false)
    }
    // 系统不保证精确触发，执行后继续排下一次
    scheduleBackgroundAutoTask(delaySeconds: 900)
    backgroundTaskChannel?.invokeMethod("runDueAutoTasks", arguments: nil) { response in
      task.setTaskCompleted(success: response != nil)
    }
  }

  @available(iOS 13.0, *)
  private func scheduleBackgroundAutoTask(delaySeconds: TimeInterval = 900) {
    let request = BGProcessingTaskRequest(identifier: bgProcessingId)
    request.earliestBeginDate = Date(timeIntervalSinceNow: max(60, delaySeconds))
    request.requiresNetworkConnectivity = true
    request.requiresExternalPower = false
    do {
      try BGTaskScheduler.shared.submit(request)
    } catch {
      // 模拟器或未在后台时常提交失败，忽略即可（前台 Timer 仍有效）
    }
  }

  @available(iOS 13.0, *)
  private func cancelBackgroundAutoTask() {
    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: bgProcessingId)
    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: bgRefreshId)
  }

  override func applicationDidEnterBackground(_ application: UIApplication) {
    super.applicationDidEnterBackground(application)
    if #available(iOS 13.0, *) {
      scheduleBackgroundAutoTask()
    }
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

    // 自动任务后台调度桥接
    if let bgRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "LegavaBackgroundAutoTask") {
      let bgChannel = FlutterMethodChannel(
        name: "legava/background_auto_task",
        binaryMessenger: bgRegistrar.messenger()
      )
      backgroundTaskChannel = bgChannel
      bgChannel.setMethodCallHandler { [weak self] call, result in
        guard #available(iOS 13.0, *) else {
          result(nil)
          return
        }
        switch call.method {
        case "schedule":
          let delay = (call.arguments as? NSNumber)?.doubleValue ?? 900
          self?.scheduleBackgroundAutoTask(delaySeconds: delay)
          result(true)
        case "cancel":
          self?.cancelBackgroundAutoTask()
          result(true)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    // 内部文件管理与系统「文件」App 文件夹关联（安全作用域书签）
    if let linkRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "LegavaFolderLink") {
      let linkChannel = FlutterMethodChannel(
        name: "legava/ios_folder_link",
        binaryMessenger: linkRegistrar.messenger()
      )
      folderLinkChannel = linkChannel
      linkChannel.setMethodCallHandler { [weak self] call, result in
        switch call.method {
        case "pickFolder":
          self?.pickLinkedFolder(result: result)
        case "resolveFolder":
          result(self?.resolveLinkedFolder())
        case "clearFolder":
          self?.clearLinkedFolder()
          result(true)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }

  // MARK: - 系统文件夹关联（安全作用域书签，TrollStore 侧载同样可用）

  private func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
    let window = scenes.flatMap { $0.windows }
      .first { $0.isKeyWindow }
    var vc = window?.rootViewController
    while let presented = vc?.presentedViewController {
      vc = presented
    }
    return vc
  }

  private func pickLinkedFolder(result: @escaping FlutterResult) {
    guard let presenter = topViewController() else {
      result(nil)
      return
    }
    let picker = UIDocumentPickerViewController(
      forOpeningContentTypes: [UTType.folder],
      asCopy: false
    )
    picker.allowsMultipleSelection = false
    let delegate = FolderPickerDelegate { [weak self] url in
      self?.folderPickerDelegate = nil
      guard let url = url else {
        result(nil)
        return
      }
      let scoped = url.startAccessingSecurityScopedResource()
      do {
        // iOS 不支持安全作用域书签选项（仅 macOS 有该选项）；
        // UIDocumentPicker 选中的文件夹由系统自动维持安全作用域访问。
        let data = try url.bookmarkData(
          options: [],
          includingResourceValuesForKeys: nil,
          relativeTo: nil
        )
        UserDefaults.standard.set(data, forKey: self?.linkedFolderBookmarkKey ?? "")
        UserDefaults.standard.set(url.lastPathComponent, forKey: self?.linkedFolderNameKey ?? "")
        result([
          "path": url.path,
          "name": url.lastPathComponent,
          "scoped": scoped
        ])
      } catch {
        result(FlutterError(code: "BOOKMARK_FAILED", message: error.localizedDescription, details: nil))
      }
    }
    folderPickerDelegate = delegate
    picker.delegate = delegate
    presenter.present(picker, animated: true)
  }

  private func resolveLinkedFolder() -> [String: Any]? {
    guard let data = UserDefaults.standard.data(forKey: linkedFolderBookmarkKey) else {
      return nil
    }
    var stale = false
    guard let url = try? URL(
      resolvingBookmarkData: data,
      options: [],
      relativeTo: nil,
      bookmarkDataIsStale: &stale
    ) else {
      clearLinkedFolder()
      return nil
    }
    if stale {
      _ = url.startAccessingSecurityScopedResource()
      if let fresh = try? url.bookmarkData(
        options: [],
        includingResourceValuesForKeys: nil,
        relativeTo: nil
      ) {
        UserDefaults.standard.set(fresh, forKey: linkedFolderBookmarkKey)
      }
    }
    _ = url.startAccessingSecurityScopedResource()
    return [
      "path": url.path,
      "name": UserDefaults.standard.string(forKey: linkedFolderNameKey) ?? url.lastPathComponent
    ]
  }

  private func clearLinkedFolder() {
    UserDefaults.standard.removeObject(forKey: linkedFolderBookmarkKey)
    UserDefaults.standard.removeObject(forKey: linkedFolderNameKey)
  }
}

/// 系统「文件」App 文件夹选择代理（安全作用域书签）
private final class FolderPickerDelegate: NSObject, UIDocumentPickerDelegate {
  private let onPick: (URL?) -> Void
  init(onPick: @escaping (URL?) -> Void) {
    self.onPick = onPick
  }
  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    onPick(urls.first)
  }
  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    onPick(nil)
  }
}
