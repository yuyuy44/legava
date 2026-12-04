import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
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
