import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// How much of the glass effect to render.
enum LiquidGlassQuality {
  /// Start at [high] and step down automatically if the device cannot keep
  /// up while the bar animates (see [LiquidGlassPerformance]).
  adaptive,

  /// Blur, rim refraction and the refracting liquid lens.
  high,

  /// Blur only. The lens becomes a plain bright capsule.
  medium,

  /// No backdrop effects at all: a near-opaque frosted fill. Cheapest; for
  /// slow GPUs (e.g. Android emulators, older OpenGL ES devices).
  low,
}

/// Watches real raster times while glass bars animate and lowers the
/// [LiquidGlassQuality.adaptive] level when frames are missed.
///
/// The level only ever goes down within a session, so the bar never flips
/// back and forth between looks.
class LiquidGlassPerformance {
  LiquidGlassPerformance._();

  static final LiquidGlassPerformance instance = LiquidGlassPerformance._();

  /// Raster time above which a frame counts as slow.
  static const Duration slowFrame = Duration(microseconds: 18000);

  /// Frames needed before deciding, and how many of them may be slow.
  /// On a very slow device a decision is also made after about a second of
  /// rendering time, so the bar does not stay unusable for long.
  static const int _window = 24;
  static const int _minFrames = 4;
  static const int _windowMicros = 1000000;
  static const double _slowRatio = 0.5;

  /// Frames this many times over budget skip [LiquidGlassQuality.medium].
  static const int _severeFactor = 4;

  /// Frames ignored after a change (shader compilation, first layout).
  static const int _warmup = 3;

  final ValueNotifier<LiquidGlassQuality> _level =
      ValueNotifier<LiquidGlassQuality>(LiquidGlassQuality.high);

  /// Current level used by bars whose quality is [LiquidGlassQuality.adaptive].
  ValueListenable<LiquidGlassQuality> get level => _level;

  bool _listening = false;
  int _lastActivityMicros = 0;
  int _skip = 0;
  final List<int> _samples = <int>[];

  /// Called by bars on every animation frame; frames are only judged while
  /// a bar is moving, so heavy work elsewhere in an idle app is ignored.
  void noteActivity() {
    _lastActivityMicros = DateTime.now().microsecondsSinceEpoch;
    if (_listening || _level.value == LiquidGlassQuality.low) return;
    _listening = true;
    _skip = _warmup;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void _onTimings(List<FrameTiming> timings) {
    final now = DateTime.now().microsecondsSinceEpoch;
    if (now - _lastActivityMicros > 600000) return;
    addSamples(timings.map((t) => t.rasterDuration));
  }

  /// Feeds raster durations into the decision; exposed for tests.
  @visibleForTesting
  void addSamples(Iterable<Duration> rasterDurations) {
    for (final d in rasterDurations) {
      if (_skip > 0) {
        _skip--;
        continue;
      }
      _samples.add(d.inMicroseconds);
    }
    final total = _samples.fold<int>(0, (a, b) => a + b);
    final enough =
        _samples.length >= _window ||
        (_samples.length >= _minFrames && total >= _windowMicros);
    if (!enough) return;
    final budget = slowFrame.inMicroseconds;
    final sorted = [..._samples]..sort();
    final median = sorted[sorted.length ~/ 2];
    final slow = _samples.where((us) => us > budget).length;
    final count = _samples.length;
    _samples.clear();
    if (median > budget * _severeFactor) {
      _setLevel(LiquidGlassQuality.low);
    } else if (slow >= count * _slowRatio) {
      _setLevel(
        _level.value == LiquidGlassQuality.high
            ? LiquidGlassQuality.medium
            : LiquidGlassQuality.low,
      );
    }
  }

  void _setLevel(LiquidGlassQuality level) {
    _level.value = level;
    _skip = _warmup;
    if (_level.value == LiquidGlassQuality.low && _listening) {
      SchedulerBinding.instance.removeTimingsCallback(_onTimings);
      _listening = false;
    }
  }

  /// Resets to [LiquidGlassQuality.high]; for tests.
  @visibleForTesting
  void reset() {
    _level.value = LiquidGlassQuality.high;
    _samples.clear();
    _skip = 0;
    if (_listening) {
      SchedulerBinding.instance.removeTimingsCallback(_onTimings);
      _listening = false;
    }
  }
}
