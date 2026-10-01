import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// Whether the app-switcher privacy is active (set from Dart via the
  /// `window_security` method channel).
  private var windowSecurityEnabled = false

  /// The blur overlay covering the app's thumbnail in the app switcher.
  private var blurView: UIVisualEffectView?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // iOS has no FLAG_SECURE equivalent: instead, a blur overlay is added
    // when the app is backgrounded (the app-switcher thumbnail is
    // captured at that moment) and removed when the app becomes active
    // again. Screenshots themselves cannot be blocked on iOS — that
    // tradeoff is documented in DECISIONS.md.
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(appWillResignActive),
      name: UIApplication.willResignActiveNotification,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(appDidBecomeActive),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )

    let channel = FlutterMethodChannel(
      name: "com.daydreamer20.budgetwise/window_security",
      binaryMessenger: engineBridge.binaryMessenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      if call.method == "setSecure" {
        let secure = (call.arguments as? [String: Any])?["secure"] as? Bool ?? false
        self?.setWindowSecurity(secure)
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func setWindowSecurity(_ secure: Bool) {
    windowSecurityEnabled = secure
    if !secure {
      removeBlur()
    }
  }

  @objc private func appWillResignActive() {
    guard windowSecurityEnabled, blurView == nil else { return }
    DispatchQueue.main.async { [weak self] in
      guard let self, let window = self.window else { return }
      let blur = UIVisualEffectView(effect: UIBlurEffect(style: .regular))
      blur.frame = window.bounds
      blur.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      window.addSubview(blur)
      self.blurView = blur
    }
  }

  @objc private func appDidBecomeActive() {
    removeBlur()
  }

  private func removeBlur() {
    DispatchQueue.main.async { [weak self] in
      self?.blurView?.removeFromSuperview()
      self?.blurView = nil
    }
  }
}
