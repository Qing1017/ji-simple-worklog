import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_x.dart';
import '../../providers/app_theme_provider.dart';
import '../../providers/calendar_block_colors_provider.dart';
import '../../providers/holiday_providers.dart';
import '../../providers/project_providers.dart';
import '../../providers/worklog_providers.dart';
import '../../theme/app_theme.dart';

/// 与 iOS `LaunchScreen.storyboard`、Android `launch_background.xml` 共用的启动视觉参数。
///
/// 原生启动画面与 Flutter 首帧都使用 [canvas] 作为背景；iOS 会额外在正中央
/// 放置 [markSize] 大小的应用图标，因此从系统图标放大过渡到原生启动画面，
/// 再到 Flutter 首帧时不会出现白屏或颜色跳变。
abstract final class AppLaunchVisual {
  static const Color canvas = AppTheme.canvas;
  static const double markSize = 96;

  /// 96pt × 3 的图标，保证 @3x 屏幕下依然清晰。
  static const String markAsset = 'assets/images/launch_mark.png';
}

Future<void> _settle(Future<Object?> future) async {
  try {
    await future;
  } catch (_) {
    // 启动预热只负责让首帧尽量完整；个别数据源失败时交给页面自身的错误态/空态。
  }
}

/// 首帧前预热首页要用的数据：
/// 1. 主题色、日历双色块颜色先加载，避免先闪默认绿色再变蓝；
/// 2. 项目列表先于本月工时加载，避免先查出“全部数据”再被项目筛选刷新一次；
/// 3. 等待本月工时/补扣、当日详情、薪水与计时器各自的首个结果。
///
/// 任意一项出错都会被吞掉，不会阻塞启动；[StartupTransition] 另有超时兜底。
final FutureProvider<void> startupWarmupProvider = FutureProvider<void>((
  Ref ref,
) async {
  await Future.wait<void>(<Future<void>>[
    _settle(ref.read(appThemeProvider.future)),
    _settle(ref.read(calendarBlockColorsProvider.future)),
    _settle(ref.read(holidayDataProvider.future)),
    _settle(ref.read(projectListProvider.future)),
  ]);

  final DateTime today = utcDay(DateTime.now());
  await Future.wait<void>(<Future<void>>[
    _settle(ref.read(salaryListProvider.future)),
    _settle(ref.read(monthEntriesProvider.future)),
    _settle(ref.read(monthAdjustmentsProvider.future)),
    _settle(ref.read(runningTimerProvider.future)),
    _settle(ref.read(dayEntriesProvider(today).future)),
    _settle(ref.read(dayAdjustmentsProvider(today).future)),
  ]);
});

/// 冷启动过渡：原生启动画面 → Flutter 启动画面（与原生逐像素对齐）
/// → 静置时图标轻微呼吸 → 图标向前淡出、首页从微放大状态柔和落位。
///
/// 启动动画只在首帧执行一次；完成后只保留 [child]，不会影响后续 Tab 切换。
class StartupTransition extends ConsumerStatefulWidget {
  const StartupTransition({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<StartupTransition> createState() => _StartupTransitionState();
}

class _StartupTransitionState extends ConsumerState<StartupTransition>
    with TickerProviderStateMixin {
  late final AnimationController _reveal;
  late final AnimationController _breath;
  Timer? _maxWait;
  bool _revealStarted = false;
  bool _finished = false;
  double _iconBaseScale = 1.0;

  @override
  void initState() {
    super.initState();
    _reveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    )..addStatusListener(_onRevealStatus);
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _maxWait = Timer(const Duration(milliseconds: 1600), () {
      if (mounted && !_revealStarted) _startReveal();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _revealStarted) return;
      final AsyncValue<void> warmup = ref.read(startupWarmupProvider);
      if (warmup is AsyncLoading<void>) {
        // 预热还没结束时，用一个非常轻的呼吸保持画面“活着”。
        _breath.repeat(reverse: true);
      } else {
        _startReveal();
      }
    });
  }

  @override
  void dispose() {
    _maxWait?.cancel();
    _reveal
      ..removeStatusListener(_onRevealStatus)
      ..dispose();
    _breath.dispose();
    super.dispose();
  }

  void _onRevealStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted && !_finished) {
      setState(() => _finished = true);
    }
  }

  void _startReveal() {
    if (!mounted || _revealStarted) return;
    _revealStarted = true;
    _maxWait?.cancel();
    _breath.stop();
    // 如果已经呼吸了一段时间，从当前缩放值继续放大，避免跳帧。
    _iconBaseScale =
        1.0 + 0.024 * Curves.easeInOut.transform(_breath.value);
    _reveal.forward();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<void>>(startupWarmupProvider, (
      AsyncValue<void>? previous,
      AsyncValue<void> next,
    ) {
      if (next is! AsyncLoading<void>) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _startReveal());
      }
    });

    final bool showLaunchMark =
        Theme.of(context).platform == TargetPlatform.iOS;

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[_reveal, _breath]),
      // child 只创建一次，动画过程中不会重建首页。
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final double t = _reveal.value;
        final double markScale =
            _iconBaseScale *
            (1.0 +
                0.26 *
                    const Interval(
                      0.0,
                      0.62,
                      curve: Curves.easeOutCubic,
                    ).transform(t));
        final double markOpacity =
            1.0 - const Interval(0.0, 0.46, curve: Curves.easeOutCubic).transform(t);
        final double contentOpacity = const Interval(
          0.10,
          0.82,
          curve: Curves.easeOutCubic,
        ).transform(t);
        final double contentScale =
            1.035 -
            0.035 *
                const Interval(0.0, 0.94, curve: Curves.easeOutCubic).transform(t);

        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            const ColoredBox(color: AppLaunchVisual.canvas),
            if (showLaunchMark && !_finished)
              IgnorePointer(
                child: Center(
                  child: Opacity(
                    opacity: markOpacity.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: markScale,
                      child: Image.asset(
                        AppLaunchVisual.markAsset,
                        width: AppLaunchVisual.markSize,
                        height: AppLaunchVisual.markSize,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        gaplessPlayback: true,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
              ),
            IgnorePointer(
              ignoring: !_finished,
              child: Opacity(
                opacity: contentOpacity.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: contentScale,
                  alignment: Alignment.center,
                  child: child,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
