import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/duration.dart';
import '../../theme/app_theme.dart';

/// 首页顶部“计时中”提示条，点击回到计时页。
class TimerBanner extends StatefulWidget {
  const TimerBanner({super.key, required this.timer, required this.salaryName});

  final dynamic timer;
  final String salaryName;

  @override
  State<TimerBanner> createState() => _TimerBannerState();
}

class _TimerBannerState extends State<TimerBanner> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    final DateTime startedAt =
        (widget.timer.startedAt as DateTime?) ?? DateTime.now();
    final int seconds = DateTime.now().difference(startedAt).inSeconds;

    return Material(
      color: primary.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        onTap: () {},
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: <Widget>[
              Icon(Icons.timer_outlined, size: 18, color: primary),
              const SizedBox(width: 8),
              Text(
                '计时中 · ${widget.salaryName}',
                style: TextStyle(fontSize: 13, color: primary),
              ),
              const Spacer(),
              Text(
                formatClock(seconds),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
