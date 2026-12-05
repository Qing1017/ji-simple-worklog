import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 底部 5 个 Tab 的当前下标。
final StateProvider<int> navIndexProvider = StateProvider<int>((Ref ref) => 0);
