import Flutter
import UIKit

/// Exposes iOS accessibility settings Flutter does not surface itself
/// (Settings > Accessibility > Display & Text Size > Reduce Transparency).
public class LiquidGlassNavBarPlugin: NSObject, FlutterPlugin {
  private let channel: FlutterMethodChannel

  init(channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(reduceTransparencyChanged),
      name: UIAccessibility.reduceTransparencyStatusDidChangeNotification,
      object: nil
    )
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "liquid_glass_lens_navbar", binaryMessenger: registrar.messenger())
    let instance = LiquidGlassNavBarPlugin(channel: channel)
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isReduceTransparencyEnabled":
      result(UIAccessibility.isReduceTransparencyEnabled)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @objc private func reduceTransparencyChanged() {
    channel.invokeMethod(
      "reduceTransparencyChanged", arguments: UIAccessibility.isReduceTransparencyEnabled)
  }
}
