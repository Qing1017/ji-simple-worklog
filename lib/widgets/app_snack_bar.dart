import 'dart:async';

import 'package:flutter/material.dart';

/// 当前正在显示的提示（同一时刻只保留一条）。
OverlayEntry? _activeEntry;

/// 全局统一 Toast：自绘 Overlay，不再依赖原生 SnackBar。
///
/// 为什么不用 SnackBar：
/// * 带 action 的 SnackBar 在部分系统（TalkBack 开启、无障碍超时被设为「永不」）
///   下不会自动消失；
/// * SnackBar 的显示/隐藏受 ScaffoldMessenger 队列控制，页面 pop 或
///   Provider 刷新时容易被下一次 show 打断计时。
///
/// 这里直接用 OverlayEntry + 自己的 Timer：
/// * 到点强制淡出并移除，不受系统无障碍超时设置影响；
/// * 新提示出现时先移除旧提示，不存在排队；
/// * 纯文字提示整块 `IgnorePointer`，完全点击穿透；
/// * 带撤销时只有胶囊本身可点，底部导航依然可正常操作。
void showAppSnackBar(
  BuildContext context,
  String message, {
  Duration duration = const Duration(seconds: 2),
  String? undoLabel,
  VoidCallback? onUndo,
}) {
  final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  // 先清掉上一条，避免叠加。
  _removeActive();

  final double bottomOffset =
      MediaQuery.paddingOf(context).bottom + 64 + 14 + 10;

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (BuildContext overlayContext) => _AppToast(
      message: message,
      bottomOffset: bottomOffset,
      duration: duration,
      undoLabel: onUndo == null ? null : (undoLabel ?? '撤销'),
      onUndo: onUndo == null
          ? null
          : () {
              _removeActive();
              onUndo();
            },
      onFinished: () {
        if (identical(_activeEntry, entry)) {
          _removeActive();
        }
      },
    ),
  );

  _activeEntry = entry;
  overlay.insert(entry);
}

void _removeActive() {
  final OverlayEntry? entry = _activeEntry;
  _activeEntry = null;
  if (entry != null && entry.mounted) {
    entry.remove();
  }
}

class _AppToast extends StatefulWidget {
  const _AppToast({
    required this.message,
    required this.bottomOffset,
    required this.duration,
    required this.onFinished,
    this.undoLabel,
    this.onUndo,
  });

  final String message;
  final double bottomOffset;
  final Duration duration;
  final VoidCallback onFinished;
  final String? undoLabel;
  final VoidCallback? onUndo;

  @override
  State<_AppToast> createState() => _AppToastState();
}

class _AppToastState extends State<_AppToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    reverseDuration: const Duration(milliseconds: 140),
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.25),
    end: Offset.zero,
  ).animate(_fade);

  Timer? _timer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    // 核心：自己的 Timer，到点一定关，无视系统无障碍的 SnackBar 超时设置。
    _timer = Timer(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _timer?.cancel();
    await _controller.reverse();
    if (!mounted) return;
    widget.onFinished();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Positioned(
      left: 40,
      right: 40,
      bottom: widget.bottomOffset,
      child: IgnorePointer(
        // 没有撤销按钮时整块不吃点击，完全穿透到下层。
        ignoring: widget.onUndo == null,
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: SlideTransition(
              position: _slide,
              child: Semantics(
                liveRegion: true,
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            widget.message,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.25,
                              fontWeight: FontWeight.w500,
                              color: scheme.onPrimary,
                            ),
                          ),
                        ),
                        if (widget.undoLabel != null) ...<Widget>[
                          const SizedBox(width: 12),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              _timer?.cancel();
                              widget.onUndo?.call();
                            },
                            child: Text(
                              widget.undoLabel!,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                                color: scheme.onPrimary,
                                decoration: TextDecoration.underline,
                                decorationColor:
                                    scheme.onPrimary.withValues(alpha: 0.7),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}