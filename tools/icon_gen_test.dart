import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

// 极简记工时 · 桌面图标生成器
// 用法（项目根目录）：flutter test tools/icon_gen_test.dart
// 设计：蓝色渐变底 + 白色圆角“工时卡” + 双色蓝指针时钟
//   - 深蓝时针指向 10 点，天蓝分针指向 2 点，整体保持统一的蓝色系。

const double _designSize = 1024;

ui.Color _hex(int v) => ui.Color(v);

void _paintBackground(ui.Canvas canvas) {
  const rect = ui.Rect.fromLTWH(0, 0, _designSize, _designSize);
  // 主渐变：左上亮天蓝 → 右下深海蓝
  canvas.drawRect(
    rect,
    ui.Paint()
      ..shader = ui.Gradient.linear(
        ui.Offset.zero,
        const ui.Offset(_designSize, _designSize),
        [_hex(0xFF45B9FF), _hex(0xFF1265E6)],
        [0.0, 1.0],
      ),
  );
  // 左上柔光，增加通透感
  canvas.drawRect(
    rect,
    ui.Paint()
      ..shader = ui.Gradient.radial(
        const ui.Offset(210, 150),
        790,
        [const ui.Color(0x38FFFFFF), const ui.Color(0x00FFFFFF)],
        [0.0, 1.0],
      ),
  );
  // 右下暗角，让中心更立体
  canvas.drawRect(
    rect,
    ui.Paint()
      ..shader = ui.Gradient.radial(
        const ui.Offset(980, 1040),
        760,
        [const ui.Color(0x2E0A2F8C), const ui.Color(0x000A2F8C)],
        [0.0, 1.0],
      ),
  );
  // 极淡的玻璃光环，呼应 App 的液态玻璃导航
  canvas.drawCircle(
    const ui.Offset(512, 496),
    390,
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const ui.Color(0x1CFFFFFF),
  );
}

void _paintEmblem(ui.Canvas canvas) {
  const center = ui.Offset(512, 496);
  const tile = ui.Rect.fromLTWH(252, 236, 520, 520);
  final tileRRect = ui.RRect.fromRectAndRadius(tile, const ui.Radius.circular(158));

  // 柔和投影（两层，内紧外松）
  canvas.drawRRect(
    tileRRect.shift(const ui.Offset(0, 26)),
    ui.Paint()
      ..color = const ui.Color(0x3D0A2F8C)
      ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 38),
  );
  canvas.drawRRect(
    tileRRect.shift(const ui.Offset(0, 10)),
    ui.Paint()
      ..color = const ui.Color(0x260A2F8C)
      ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 14),
  );

  // 白色工时卡
  canvas.drawRRect(
    tileRRect,
    ui.Paint()
      ..shader = ui.Gradient.linear(
        tile.topCenter,
        tile.bottomCenter,
        [_hex(0xFFFFFFFF), _hex(0xFFF3FAFF)],
        [0.0, 1.0],
      ),
  );
  // 极细高光边
  canvas.drawRRect(
    tileRRect.deflate(1.2),
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = const ui.Color(0xA6FFFFFF),
  );

  // 时钟外环：海蓝渐变
  const ringRadius = 166.0;
  canvas.drawCircle(
    center,
    ringRadius,
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 54
      ..strokeCap = ui.StrokeCap.round
      ..shader = ui.Gradient.linear(
        const ui.Offset(366, 320),
        const ui.Offset(670, 670),
        [_hex(0xFF2E9BFF), _hex(0xFF0F5FD6)],
        [0.0, 1.0],
      ),
  );

  // 时针：指向 10 点（深海蓝）
  const hourAngle = -55 * math.pi / 180;
  final hourEnd = center +
      ui.Offset(
        math.sin(hourAngle) * 78,
        -math.cos(hourAngle) * 78,
      );
  canvas.drawLine(
    center,
    hourEnd,
    ui.Paint()
      ..color = _hex(0xFF0F5FD6)
      ..strokeWidth = 46
      ..strokeCap = ui.StrokeCap.round
      ..style = ui.PaintingStyle.stroke,
  );

  // 分针：指向 2 点（天蓝，与日历工时色块同色）
  const minuteAngle = 60 * math.pi / 180;
  final minuteEnd = center +
      ui.Offset(
        math.sin(minuteAngle) * 110,
        -math.cos(minuteAngle) * 110,
      );
  canvas.drawLine(
    center,
    minuteEnd,
    ui.Paint()
      ..color = _hex(0xFF2FA8FF)
      ..strokeWidth = 36
      ..strokeCap = ui.StrokeCap.round
      ..style = ui.PaintingStyle.stroke,
  );

  // 轴心
  canvas.drawCircle(center, 26, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  canvas.drawCircle(center, 10, ui.Paint()..color = _hex(0xFF0F5FD6));
}

Future<ui.Image> _render(int size, {required _IconLayer layer}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.scale(size / _designSize, size / _designSize);

  switch (layer) {
    case _IconLayer.full:
      _paintBackground(canvas);
      _paintEmblem(canvas);
    case _IconLayer.rounded:
      final rect = const ui.Rect.fromLTWH(0, 0, _designSize, _designSize);
      final clip = ui.Path()
        ..addRRect(
          ui.RRect.fromRectAndRadius(rect, const ui.Radius.circular(230)),
        );
      canvas.clipPath(clip);
      _paintBackground(canvas);
      _paintEmblem(canvas);
    case _IconLayer.background:
      _paintBackground(canvas);
    case _IconLayer.foreground:
      _paintEmblem(canvas);
  }

  final picture = recorder.endRecording();
  return picture.toImage(size, size);
}

enum _IconLayer { full, rounded, background, foreground }

Future<void> _savePng(int size, String path, _IconLayer layer) async {
  final image = await _render(size, layer: layer);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File(path)..createSync(recursive: true);
  file.writeAsBytesSync(bytes!.buffer.asUint8List());
  image.dispose();
}

void main() {
  test('generate app icons', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final root = Directory.current.path;
    final sep = Platform.pathSeparator;

    // 设计稿与预览
    await _savePng(1024, '$root${sep}design${sep}app_icon_rounded_1024.png', _IconLayer.rounded);
    await _savePng(1024, '$root${sep}design${sep}app_icon_1024.png', _IconLayer.full);
    print('generated design preview');

    // iOS：按文件名解析所有尺寸，铺满整个方形画布（系统自动加圆角）
    final appIconDir = Directory('$root${sep}ios${sep}Runner${sep}Assets.xcassets${sep}AppIcon.appiconset');
    final iconRegex = RegExp(r'^Icon-App-([0-9.]+)x([0-9.]+)@(\d)x\.png$');
    for (final entity in appIconDir.listSync().whereType<File>()) {
      final name = entity.uri.pathSegments.last;
      final match = iconRegex.firstMatch(name);
      if (match == null) continue;
      final base = double.parse(match.group(1)!);
      final scale = int.parse(match.group(3)!);
      final size = (base * scale).round();
      await _savePng(size, entity.path, _IconLayer.full);
      print('ios ${size}px $name');
    }

    // Android 传统图标（圆角方形，透明底角）
    const legacySizes = <String, int>{
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    };
    for (final entry in legacySizes.entries) {
      final dir = '$root${sep}android${sep}app${sep}src${sep}main${sep}res${sep}mipmap-${entry.key}';
      await _savePng(entry.value, '$dir${sep}ic_launcher.png', _IconLayer.rounded);
      print('android legacy ${entry.key} ${entry.value}px');
    }

    // Android 自适应图标：108dp 图层（背景 + 透明前景），前景保持在 66dp 安全区
    const adaptiveSizes = <String, int>{
      'mdpi': 108,
      'hdpi': 162,
      'xhdpi': 216,
      'xxhdpi': 324,
      'xxxhdpi': 432,
    };
    for (final entry in adaptiveSizes.entries) {
      final dir = '$root${sep}android${sep}app${sep}src${sep}main${sep}res${sep}mipmap-${entry.key}';
      await _savePng(entry.value, '$dir${sep}ic_launcher_background.png', _IconLayer.background);
      await _savePng(entry.value, '$dir${sep}ic_launcher_foreground.png', _IconLayer.foreground);
      print('android adaptive ${entry.key} ${entry.value}px');
    }
  });
}
