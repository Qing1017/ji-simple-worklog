import 'package:flutter/widgets.dart';

/// A single destination in a [LiquidGlassNavBar].
class LiquidGlassNavItem {
  const LiquidGlassNavItem({
    required this.icon,
    required this.label,
    this.selectedIcon,
  });

  /// Icon shown when the tab is not selected.
  final IconData icon;

  /// Icon shown when the tab is selected. Falls back to [icon].
  final IconData? selectedIcon;

  /// Short label rendered below the icon.
  final String label;

  IconData iconFor(double selectedness) =>
      selectedness > 0.5 ? (selectedIcon ?? icon) : icon;
}
