import Flutter
import ObjectiveC
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override init() {
    super.init()
    _ = UIScrollView.hideFlutterEdgeEffects
  }
}

// Hides the iOS 26 status bar blur on Flutter's own scroll views (flutter/flutter#192372); delete once stable Flutter fixes it.
fileprivate extension UIScrollView {
  static let hideFlutterEdgeEffects: Void = {
    guard #available(iOS 26.0, *) else { return }
    let original = #selector(UIView.didMoveToWindow)
    let replacement = #selector(UIScrollView.mushir_didMoveToWindow)
    guard let originalMethod = class_getInstanceMethod(UIScrollView.self, original),
      let replacementMethod = class_getInstanceMethod(UIScrollView.self, replacement)
    else { return }
    let added = class_addMethod(
      UIScrollView.self, original,
      method_getImplementation(replacementMethod),
      method_getTypeEncoding(replacementMethod))
    if added {
      class_replaceMethod(
        UIScrollView.self, replacement,
        method_getImplementation(originalMethod),
        method_getTypeEncoding(originalMethod))
    } else {
      method_exchangeImplementations(originalMethod, replacementMethod)
    }
  }()

  @objc func mushir_didMoveToWindow() {
    mushir_didMoveToWindow()
    guard #available(iOS 26.0, *), superview?.next is FlutterViewController else { return }
    topEdgeEffect.isHidden = true
    bottomEdgeEffect.isHidden = true
    leftEdgeEffect.isHidden = true
    rightEdgeEffect.isHidden = true
  }
}
