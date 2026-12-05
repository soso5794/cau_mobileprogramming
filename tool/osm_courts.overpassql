/*
  서울 농구장·축구장(풋살장 포함) 위치 — OpenStreetMap (© OpenStreetMap contributors, ODbL)
  사용법: https://overpass-turbo.eu 에 붙여넣고 실행 → 내보내기 → "원본 데이터(raw OSM data)" 다운로드
  결과 JSON으로 python tool/place_data.py --osm 파일.json 을 실행하면 lib/map/imported_places.dart 가 다시 만들어진다.
*/
[out:json][timeout:180];
area["name"="서울특별시"]["admin_level"="4"]->.seoul;
rel(area.seoul)["boundary"="administrative"]["admin_level"="6"]->.gurels;
.gurels map_to_area->.gus;
// 자치구마다: 구 이름 표시 → 그 구의 경기장
foreach.gus->.gu(
  .gu out tags;
  nwr["leisure"="pitch"]["sport"~"basketball|soccer|futsal"](area.gu);
  out center tags;
);
// 이름 없는 코트에 "OO공원 농구장"처럼 이름을 붙이기 위한 주변 시설
(
  nwr["name"]["leisure"~"^(park|sports_centre|stadium|recreation_ground)$"](area.seoul);
  nwr["name"]["amenity"~"^(school|university|college)$"](area.seoul);
);
out center tags;
