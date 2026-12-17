import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// System glass preferences that Flutter's [MediaQuery] does not expose.
///
/// On iOS this mirrors Settings > Accessibility > Display & Text Size >
/// Reduce Transparency, and updates live when the user toggles it.
/// Elsewhere it stays `false`.
class LiquidGlassSystemSettings {
  LiquidGlassSystemSettings._();

  static const MethodChannel _channel = MethodChannel(
    'liquid_glass_lens_navbar',
  );
  static ValueNotifier<bool>? _reduceTransparency;

  /// Whether the user asked the system to reduce transparency.
  static ValueListenable<bool> get reduceTransparency {
    final existing = _reduceTransparency;
    if (existing != null) return existing;
    final notifier = _reduceTransparency = ValueNotifier<bool>(false);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'reduceTransparencyChanged') {
          notifier.value = call.arguments == true;
        }
      });
      _channel
          .invokeMethod<bool>('isReduceTransparencyEnabled')
          .then((v) => notifier.value = v ?? false)
          .catchError((Object _) => false);
    }
    return notifier;
  }

  /// Overrides the value, e.g. in tests or to preview the solid appearance.
  @visibleForTesting
  static set debugReduceTransparency(bool? value) {
    if (value == null) {
      _reduceTransparency = null;
    } else {
      (_reduceTransparency ??= ValueNotifier<bool>(false)).value = value;
    }
  }
}
