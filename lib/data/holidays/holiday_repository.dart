import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/china_holidays.dart';
import '../../core/setting_keys.dart';
import '../database/app_daos.dart';
import '../database/app_database.dart';

/// 节假日数据快照：内置表 + 远端缓存合并后的结果。
class HolidaySnapshot {
  const HolidaySnapshot({required this.map, this.updatedAt});

  final Map<String, ChinaHoliday> map;
  final DateTime? updatedAt;
}

/// 节假日数据仓库。
///
/// 策略：
/// * 内置 2025/2026 两年，保证离线可用；
/// * 每 7 天尝试从公开数据源拉取「当年 ~ 后两年」，成功就缓存到 Settings；
/// * 任何网络异常都静默忽略，永远以本地缓存/内置表兜底；
/// * 只拉取公开节假日 JSON，不上传任何本地数据。
class HolidayRepository {
  HolidayRepository(this._db);

  final AppDatabase _db;

  static const Duration _ttl = Duration(days: 7);
  static const Duration _timeout = Duration(seconds: 8);

  /// 数据源：NateScarlet/holiday-cn（国办通知整理）。
  /// jsDelivr 在国内通常比 raw.githubusercontent 稳定，故放前面。
  static const List<String> _mirrors = <String>[
    'https://fastly.jsdelivr.net/gh/NateScarlet/holiday-cn@master/{year}.json',
    'https://gcore.jsdelivr.net/gh/NateScarlet/holiday-cn@master/{year}.json',
    'https://testingcf.jsdelivr.net/gh/NateScarlet/holiday-cn@master/{year}.json',
    'https://cdn.jsdelivr.net/gh/NateScarlet/holiday-cn@master/{year}.json',
    'https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/{year}.json',
  ];

  Future<HolidaySnapshot> load() async {
    final String? raw = await _db.readSetting(SettingKeys.holidayData);
    final String? rawAt = await _db.readSetting(SettingKeys.holidayUpdatedAt);
    return HolidaySnapshot(
      map: <String, ChinaHoliday>{...builtinChinaHolidays, ..._decode(raw)},
      updatedAt: rawAt == null ? null : DateTime.tryParse(rawAt),
    );
  }

  /// 距离上次更新超过 7 天才真正联网。
  Future<bool> ensureFresh() async {
    final HolidaySnapshot snapshot = await load();
    final DateTime? last = snapshot.updatedAt;
    if (last != null && DateTime.now().difference(last) < _ttl) {
      return false;
    }
    return refresh();
  }

  /// 强制联网更新，返回是否至少抓到一年的数据。
  Future<bool> refresh() async {
    final int year = DateTime.now().year;
    final Map<String, ChinaHoliday> fetched = <String, ChinaHoliday>{};
    for (int y = year; y <= year + 2; y++) {
      final Map<String, ChinaHoliday>? oneYear = await _fetchYear(y);
      if (oneYear != null) fetched.addAll(oneYear);
    }
    if (fetched.isEmpty) return false;

    final Map<String, ChinaHoliday> stored = _decode(
      await _db.readSetting(SettingKeys.holidayData),
    )..addAll(fetched);
    await _db.putSetting(SettingKeys.holidayData, _encode(stored));
    await _db.putSetting(
      SettingKeys.holidayUpdatedAt,
      DateTime.now().toIso8601String(),
    );
    return true;
  }

  Future<Map<String, ChinaHoliday>?> _fetchYear(int year) async {
    for (final String template in _mirrors) {
      final Uri uri = Uri.parse(template.replaceFirst('{year}', '$year'));
      HttpClient? client;
      try {
        client = HttpClient()..connectionTimeout = _timeout;
        final HttpClientRequest request = await client
            .getUrl(uri)
            .timeout(_timeout);
        final HttpClientResponse response = await request
            .close()
            .timeout(_timeout);
        if (response.statusCode != HttpStatus.ok) {
          client.close(force: true);
          continue;
        }
        final String body = await response
            .transform(utf8.decoder)
            .join()
            .timeout(_timeout);
        client.close(force: true);
        return parseYearJson(body);
      } catch (_) {
        client?.close(force: true);
      }
    }
    return null;
  }

  /// 解析 `{"year":2026,"days":[{"name":"元旦","date":"2026-01-01","isOffDay":true}]}`。
  static Map<String, ChinaHoliday>? parseYearJson(String body) {
    try {
      final Object? decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;
      final Object? days = decoded['days'];
      if (days is! List) return null;
      final Map<String, ChinaHoliday> result = <String, ChinaHoliday>{};
      for (final Object? raw in days) {
        if (raw is! Map) continue;
        final Object? date = raw['date'];
        final Object? name = raw['name'];
        final Object? offDay = raw['isOffDay'];
        if (date is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
          continue;
        }
        final bool isOff = offDay is bool ? offDay : true;
        result[date] = ChinaHoliday(
          isOff ? (name is String && name.isNotEmpty ? name : '假期') : '班',
          isOff ? ChinaDayKind.holiday : ChinaDayKind.makeUpWorkday,
        );
      }
      return result.isEmpty ? null : result;
    } catch (_) {
      return null;
    }
  }

  static Map<String, ChinaHoliday> _decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return <String, ChinaHoliday>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return <String, ChinaHoliday>{};
      final Map<String, ChinaHoliday> result = <String, ChinaHoliday>{};
      for (final MapEntry<String, dynamic> entry in decoded.entries) {
        final Object? value = entry.value;
        if (value is! Map) continue;
        final bool workday = value['workday'] == true;
        result[entry.key] = ChinaHoliday(
          value['name'] is String ? value['name'] as String : '假期',
          workday ? ChinaDayKind.makeUpWorkday : ChinaDayKind.holiday,
        );
      }
      return result;
    } catch (_) {
      return <String, ChinaHoliday>{};
    }
  }

  static String _encode(Map<String, ChinaHoliday> map) {
    return jsonEncode(<String, Map<String, Object>>{
      for (final MapEntry<String, ChinaHoliday> e in map.entries)
        e.key: <String, Object>{
          'name': e.value.name,
          'workday': e.value.isWorkday,
        },
    });
  }
}