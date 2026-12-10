import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  /// 冷启动时文件 URL 走 willConnect 的 urlContexts，
  /// 不处理会导致从其它 App 分享进来无反应。
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    if let appDelegate = UIApplication.shared.delegate as? AppDelegate {
      for context in connectionOptions.urlContexts where context.url.isFileURL {
        _ = appDelegate.handleIncomingFile(context.url)
      }
    }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  /// iOS 13+ 文件 URL 经 Scene 回调送达；不转发会丢失「用…打开」事件
  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else {
      super.scene(scene, openURLContexts: URLContexts)
      return
    }
    var handledFile = false
    for context in URLContexts where context.url.isFileURL {
      if appDelegate.handleIncomingFile(context.url) { handledFile = true }
    }
    if !handledFile {
      super.scene(scene, openURLContexts: URLContexts)
    }
  }
}
