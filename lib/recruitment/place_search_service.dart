import '../shared/app_mode.dart';
import '../shared/local_services.dart';
import 'dart:convert';
import '../shared/shared_api.dart';
import 'package:http/http.dart' as http;
import 'recruitment_location.dart';

class PlaceSearchService {
  PlaceSearchService({http.Client? client, Uri? baseUrl})
    : _client = client ?? http.Client(),
      _base = baseUrl ?? accountBaseUrl(),
      // 로컬 모드: 서버(Geoapify) 대신 앱 안의 장소 목록에서 찾는다. (테스트처럼 client를 넣으면 서버 경로)
      _local = !useServer && client == null && baseUrl == null;
  final http.Client _client;
  final Uri _base;
  final bool _local;
  Future<List<RecruitmentLocation>> search(String query) async {
    final q = query.trim();
    if (q.length < 2 || q.length > 120) {
      throw const PlaceSearchFailure('검색어를 2~120자로 입력해주세요.');
    }
    if (_local) return localPlaceSearch(q);
    try {
      final response = await _client
          .post(
            _base.resolve('/api/places/search'),
            headers: {
              'Content-Type': 'application/json',
              if (ApiSession.token != null)
                'Authorization': 'Bearer ${ApiSession.token}',
            },
            body: jsonEncode({'query': q}),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw PlaceSearchFailure(switch (response.statusCode) {
          401 => '공용 계정으로 로그인한 후 다시 시도해주세요.',
          503 => '장소 검색 키(GEOAPIFY_API_KEY)를 서버에 설정해주세요. 지도에서 직접 선택할 수도 있어요.',
          429 => '검색 요청이 너무 많아요. 잠시 후 다시 시도해주세요.',
          _ => '장소 검색에 실패했어요. 다시 시도해주세요.',
        });
      }
      final json = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
      return (json['results'] as List)
          .map(
            (v) => RecruitmentLocation.fromJson(
              Map<String, dynamic>.from(v as Map),
            ),
          )
          .where((v) => v.isValid)
          .toList();
    } on PlaceSearchFailure {
      rethrow;
    } catch (_) {
      throw const PlaceSearchFailure(
        '장소 검색 서버에 연결할 수 없어요. 서버를 실행하거나 지도에서 직접 선택해주세요.',
      );
    }
  }

  void close() => _client.close();
}

class PlaceSearchFailure implements Exception {
  const PlaceSearchFailure(this.message);
  final String message;
}
