import 'dart:convert';

import 'package:flutter/services.dart';

import 'weather_forecast.dart';

/// KMA administrative coordinates bundled with the app; no search API/key needed.
class WeatherRegionSearch {
  WeatherRegionSearch({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  Future<List<WeatherPlace>>? _regions;

  Future<List<WeatherPlace>> _load() async {
    try {
      final rows =
          jsonDecode(await _bundle.loadString('assets/weather/regions.json'))
              as List;
      return rows
          .map(
            (row) => WeatherPlace(
              row['name'] as String,
              (row['latitude'] as num).toDouble(),
              (row['longitude'] as num).toDouble(),
            ),
          )
          .toList();
    } catch (_) {
      _regions = null; // Allow a subsequent search to retry loading the asset.
      rethrow;
    }
  }

  static String _normalize(String value) => value
      .replaceAll(RegExp(r'\s+'), '')
      .replaceAll(RegExp('특별자치도|특별자치시|특별시|광역시'), '')
      .replaceAllMapped(RegExp('(서울|부산|대구|인천|광주|대전|울산|세종)시'), (m) => m[1]!)
      .replaceAll('경기도', '경기')
      .replaceAll('충청북도', '충북')
      .replaceAll('충청남도', '충남')
      .replaceAll('전라남도', '전남')
      .replaceAll('전라북도', '전북')
      .replaceAll('경상북도', '경북')
      .replaceAll('경상남도', '경남')
      .replaceAll('강원도', '강원');

  Future<List<WeatherPlace>> search(String query) async {
    final q = _normalize(query.trim());
    if (q.length < 2) {
      throw const FormatException('지역명을 2자 이상 입력해주세요');
    }
    if (query.trim().length > 80) {
      throw const FormatException('지역명을 2~80자로 입력해주세요.');
    }
    final regions = await (_regions ??= _load());
    final matches = regions
        .where((p) => _normalize(p.name).contains(q))
        .toList();
    // Exact regions first, followed by broader regions before their subdivisions.
    matches.sort((a, b) {
      int rank(WeatherPlace p) =>
          _normalize(p.name) == q || _normalize(p.name.split(' ').last) == q
          ? 0
          : 1;
      final exact = rank(a).compareTo(rank(b));
      if (exact != 0) return exact;
      final depth = a.name
          .split(' ')
          .length
          .compareTo(b.name.split(' ').length);
      return depth != 0 ? depth : a.name.compareTo(b.name);
    });
    return matches.take(20).toList();
  }
}
