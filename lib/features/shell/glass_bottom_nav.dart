import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../../theme/app_theme.dart';

/// 导航栏单项配置。
class GlassNavItem {
  const GlassNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// 透明玻璃球导航栏。
///
/// 设计原则（对齐截图）：
///  · 外框几乎透明：只保留高斯模糊 + 10% 白 + 1px 白色高光边；
///  · 选中指示器是「完全透明」的正圆玻璃球：
///      没有白色底、没有彩色渐变、没有 SweepGradient；
///      立体感全部来自内阴影——左上强白光、右下淡灰、顶部 30% 月牙高光；
///  · 弹簧仿真驱动横向滑动，移动中横向拉成椭圆，落位恢复正圆；
///  · 滑动过程只改「位置 + 尺寸」，不叠加任何颜色动画，因此不会闪烁。
class GlassBottomNav extends StatefulWidget {
  const GlassBottomNav({
    super.key,
    required this.index,
    required this.onTap,
    this.height = 64,
    this.items = const <GlassNavItem>[
      GlassNavItem(
        label: '工时',
        icon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view_rounded,
      ),
      GlassNavItem(
        label: '统计',
        icon: Icons.bar_chart_outlined,
        activeIcon: Icons.bar_chart_rounded,
      ),
      GlassNavItem(
        label: '薪水',
        icon: Icons.currency_yen_outlined,
        activeIcon: Icons.currency_yen_rounded,
      ),
      GlassNavItem(
        label: '补扣',
        icon: Icons.workspace_premium_outlined,
        activeIcon: Icons.workspace_premium_rounded,
      ),
      GlassNavItem(
        label: '我的',
        icon: Icons.settings_outlined,
        activeIcon: Icons.settings_rounded,
      ),
    ],
  });

  final int index;
  final ValueChanged<int> onTap;

  /// 胶囊高度：64，正好包住 56 的玻璃球（上下各留 4）。
  final double height;

  final List<GlassNavItem> items;

  @override
  State<GlassBottomNav> createState() => _GlassBottomNavState();
}

class _GlassBottomNavState extends State<GlassBottomNav>
    with TickerProviderStateMixin {
  /// 玻璃球直径。
  static const double _capsuleHeight = 56.0;

  /// 移动过程中额外拉宽的量，形成横向椭圆。
  static const double _stretchWidth = 14.0;

  /// 位置控制器：值 = 浮动 Tab 索引（2.37 表示处于第 2、3 个 Tab 之间）。
  /// 用 unbounded 才能在越过目标点后回弹。
  late final AnimationController _slide;

  /// 形变控制器：0 → 1 → 0，峰值 0.5 时椭圆最宽。
  late final AnimationController _stretch;

  @override
  void initState() {
    super.initState();
    _slide = AnimationController.unbounded(vsync: this)
      ..value = widget.index.toDouble();
    _stretch = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void didUpdateWidget(covariant GlassBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) _animateTo(widget.index);
  }

  @override
  void dispose() {
    _slide.dispose();
    _stretch.dispose();
    super.dispose();
  }

  /// 弹簧滑动 + 椭圆拉伸。
  ///
  /// 连续点击时以「当前值 + 当前速度」为新起点，
  /// 动画会从半路自然接上，不会跳一下。
  void _animateTo(int target) {
    const SpringDescription spring = SpringDescription(
      mass: 1.0,
      stiffness: 380.0,
      damping: 24.0,
    );
    _slide.animateWith(
      SpringSimulation(
        spring,
        _slide.value,
        target.toDouble(),
        _slide.velocity,
      ),
    );
    _stretch.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    final BorderRadius shape = BorderRadius.circular(widget.height / 2);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // 1px 边框会让 BoxDecoration 把子节点整体内缩 1px，
        // 所以格子中心必须基于「内层宽度」计算，否则玻璃球会一路偏右。
        const double border = 1.0;
        final double innerWidth = constraints.maxWidth - border * 2;
        final double tabWidth = innerWidth / widget.items.length;

        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            boxShadow: <BoxShadow>[
              // 只留一层极淡的外阴影，把导航栏从背景里「托」起来
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: shape,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: Container(
                height: widget.height,
                decoration: BoxDecoration(
                  // ★ 透明液态玻璃：几乎不填色，只保留模糊 + 极淡高光边
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.white.withValues(alpha: 0.62),
                      Colors.white.withValues(alpha: 0.44),
                    ],
                  ),
                  borderRadius: shape,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.72),
                    width: 1,
                  ),
                ),
                child: Stack(
                  children: <Widget>[
                    // ── 第 1 层：透明玻璃球（仅这一层随动画重建） ──
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: Listenable.merge(<Listenable>[
                          _slide,
                          _stretch,
                        ]),
                        builder: (BuildContext context, Widget? child) {
                          // 0 → 1 → 0：0.5 时横向拉伸最大
                          final double deform = math
                              .sin(math.pi * _stretch.value)
                              .abs();
                          final double width =
                              tabWidth - 12 + _stretchWidth * deform;

                          // 球心永远钉在 Tab 内容中心：
                          //   centerX = border + tabWidth * (浮动索引 + 0.5)
                          //   拉伸只改 left，不移动中心点
                          final double centerX =
                              border + tabWidth * (_slide.value + 0.5);
                          final double left = centerX - width / 2;
                          final double top =
                              (widget.height - _capsuleHeight) / 2;

                          return Stack(
                            children: <Widget>[
                              Positioned(
                                left: left,
                                top: top,
                                width: width,
                                height: _capsuleHeight,
                                // 玻璃球只是装饰层，绝不能吃掉 Tab 的点击
                                child: const IgnorePointer(
                                  child: const _SelectedCapsule(),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),

                    // ── 第 2 层：Tab 行（静态，不参与动画重建） ──
                    Positioned.fill(
                      child: Row(
                        children: <Widget>[
                          for (int i = 0; i < widget.items.length; i++)
                            Expanded(
                              child: _NavTab(
                                item: widget.items[i],
                                selected: i == widget.index,
                                primary: primary,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  widget.onTap(i);
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 完全透明的正圆玻璃球。
///
/// 只有一个 Container：1px 白边 + 单层内光影 + 一层被裁掉的月牙。
/// 不再叠外阴影、内沿描边、色散副本——此前的「重影」就来自这些高光/描边叠加。
/// 酷安式选中胶囊：整块浅白磨砂底，覆盖图标 + 文字。
class _SelectedCapsule extends StatelessWidget {
  const _SelectedCapsule();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            color: Colors.white.withValues(alpha: 0.60),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.50),
              width: 0.8,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: FractionallySizedBox(
              widthFactor: 1,
              heightFactor: 0.45,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.white.withValues(alpha: 0.45),
                      Colors.white.withValues(alpha: 0.00),
                    ],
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

/// 单个 Tab：图标 + 文字，强制几何居中。
class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.item,
    required this.selected,
    required this.primary,
    required this.onTap,
  });

  final GlassNavItem item;
  final bool selected;
  final Color primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 选中：跟随主题色；未选中：灰色
    final Color color = selected
        ? primary
        : AppTheme.titleColor.withValues(alpha: 0.78);

    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        splashColor: primary.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: Center(
          child: SizedBox(
            width: 56,
            height: 56,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                // Icon 自带光学留白 + Text 行高，几何居中会整体偏下 2~3px
                Transform.translate(
                  offset: const Offset(0, -2.5),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        selected ? item.activeIcon : item.icon,
                        size: 22,
                        color: color,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 10,
                          height: 1.15,
                          color: color,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
