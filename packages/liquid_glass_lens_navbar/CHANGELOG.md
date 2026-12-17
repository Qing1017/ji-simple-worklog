## 0.1.0

Initial release.

* `LiquidGlassNavBar`: floating iOS 26-style Liquid Glass bottom navigation bar.
* Liquid lens: the selection capsule lifts into a refracting, magnifying glass
  lens while it moves or is dragged (fragment shader on Impeller).
* Light refraction along the bar's rim, tuned for light and dark mode.
* Drag along the bar to scrub between tabs, with selection haptics.
* Hide on scroll (`LiquidGlassScrollMinimizer`), or collapse into a circle with
  `LiquidGlassMinimizeStyle.circle`.
* `LiquidGlassAppearance.clear` / `tinted` / `solid` and `backgroundOpacity`.
* Follows iOS Reduce Transparency, Increase Contrast and Reduce Motion.
* `LiquidGlassQuality.adaptive`: measures frame times and steps the effect down
  on slow GPUs (e.g. Android emulators, older OpenGL ES devices).
