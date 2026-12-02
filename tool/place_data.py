#!/usr/bin/env python3
"""운동 장소 데이터 → lib/map/imported_places.dart 생성기.

사용법:
  python tool/place_data.py                          # 공공데이터만
  python tool/place_data.py --osm seoul_pitches.json # + OpenStreetMap 코트

입력
1) tool/data/seoul_public_sports.json  (tool/extract_public_sports.py 로 만든 공공데이터 요약)
   출처: 공공데이터포털 「전국공공시설개방정보표준데이터」 — 운영시간·이용료·예약 방법이 들어 있음
2) (선택) tool/osm_courts.overpassql 을 Overpass에서 실행한 JSON
   출처: © OpenStreetMap contributors (ODbL) — 야외 농구장·축구장 위치가 많음

규칙
- 농구(basketball) → '농구', 축구·풋살 → '축구'. 공공데이터 '체육관'은 실내 농구 가능 장소로 넣되 대관 문의 안내
- 출입 금지(access=private/no) OSM 코트는 뺀다
- 같은 종목 OSM 코트가 60m 안에 여러 면이면 한 장소로 합친다 ("코트 3면")
- 직접 고른 장소(sport_place.dart)와 150m, 공공데이터 시설과 100m 안에서 겹치는 OSM 코트는 뺀다
- 모르는 값은 비워 두고, 화면에서 '정보 없음'으로 표시한다
"""
import argparse, json, math, re, zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'lib' / 'map' / 'imported_places.dart'
CURATED = ROOT / 'lib' / 'map' / 'sport_place.dart'
PUBLIC = ROOT / 'tool' / 'data' / 'seoul_public_sports.json'

SURFACE = {'asphalt': '아스팔트', 'concrete': '콘크리트', 'tartan': '우레탄', 'acrylic': '우레탄',
           'rubber': '고무', 'artificial_turf': '인조잔디', 'grass': '천연잔디', 'wood': '마루',
           'dirt': '흙', 'ground': '흙', 'sand': '모래', 'clay': '흙', 'paved': '포장'}


def km(a, b):
    r = math.radians
    d1, d2 = r(b[0] - a[0]), r(b[1] - a[1])
    h = math.sin(d1 / 2) ** 2 + math.cos(r(a[0])) * math.cos(r(b[0])) * math.sin(d2 / 2) ** 2
    return 2 * 6371 * math.asin(math.sqrt(h))


def dart_str(s):
    return "'" + str(s).replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$').replace('\n', ' ') + "'"


def gu_of(address):
    m = re.search(r'([가-힣]+구)\b', address)
    return m.group(1) if m else '서울'


def curated_places():
    src = CURATED.read_text(encoding='utf-8')
    names = set(re.findall(r"name: '([^']+)'", src))
    pts = [(float(a), float(b)) for a, b in re.findall(r'latitude: ([\d.]+),\s*longitude: ([\d.]+)', src)]
    return names, pts


# ───────────── 공공데이터 ─────────────

def money(text):
    """'50000원' → '50,000원', '평일:77000+주말:100100' → '평일 77,000원 · 주말 100,100원'"""
    text = text.replace('+', ' · ').replace(':', ' ')
    text = re.sub(r'(\d{4,})(?!\d)(원)?', lambda m: f'{int(m.group(1)):,}원', text)
    return re.sub(r'\s+', ' ', text).strip()


def hours(r):
    def span(a, b):
        return '' if not a or (a == b == '00:00') else f'{a}~{b}'
    week, end = span(r['평일운영시작시각'], r['평일운영종료시각']), span(r['주말운영시작시각'], r['주말운영종료시각'])
    if not week and not end:
        return ''
    if week == end:
        return f'매일 {week}'
    return ' · '.join(x for x in [week and f'평일 {week}', end and f'주말 {end}'] if x)


def public_places():
    if not PUBLIC.exists():
        return []
    out, seen = [], set()
    for r in json.loads(PUBLIC.read_text(encoding='utf-8')):
        name, site = r['개방시설명'].strip(), r['개방장소명'].strip()
        if site and site not in name and len(name) <= 6:
            name = f'{site} {name}'
        key = (name, r['위도'])
        if key in seen:
            continue
        seen.add(key)
        kind_text = r['개방시설유형구분'] + ' ' + r['개방시설명']
        soccer = bool(re.search('축구|풋살', kind_text))
        fee = ''
        if r['유료사용여부'] == 'N':
            fee = '무료'
        elif r['사용료']:
            unit = r['사용기준시간'].split('.')[0]
            fee = money(r['사용료']) + (f' ({unit}시간 기준)' if unit and unit != '0' else '')
        booking = ' · '.join(x for x in r['신청방법구분'].replace('+', ' ').split() if x)
        photo = r['시설사진정보'] if re.search(r'FileDown|\.(jpe?g|png|webp)$', r['시설사진정보'], re.I) else ''
        homepage = r['홈페이지주소']
        if homepage and not homepage.startswith('http'):
            homepage = 'https://' + homepage
        notes = []
        if r['휴관일']:
            notes.append('휴관 ' + r['휴관일'].replace('+', ', '))
        if not soccer:
            notes.append('다목적 체육관이라 농구 대관 가능 여부는 문의하세요')
        out.append(dict(
            id='pub-%08x' % zlib.crc32(f"{name}{r['위도']}".encode()),
            name=name, area=gu_of(r['소재지도로명주소'] or r['소재지지번주소']),
            lat=float(r['위도']), lng=float(r['경도']), sport='축구' if soccer else '농구',
            kind='축구장' if soccer else '실내 체육관', note=' · '.join(notes),
            address=r['소재지도로명주소'] or r['소재지지번주소'], hours=hours(r), fee=fee,
            booking=booking, phone=r['사용안내전화번호'], homepage=homepage, photo=photo,
            source='공공데이터(전국공공시설개방정보)', updated=r['데이터기준일자']))
    return out


# ───────────── OpenStreetMap ─────────────

def point(e):
    if 'lat' in e:
        return e['lat'], e['lon']
    c = e.get('center')
    return (c['lat'], c['lon']) if c else None


def sports_of(tags):
    vals = set(re.split(r'[;,]\s*', tags.get('sport', '')))
    return [s for s, keys in (('농구', {'basketball'}), ('축구', {'soccer', 'futsal'})) if vals & keys]


def osm_places(path, avoid_pts, avoid_public, taken):
    data = json.loads(Path(path).read_text(encoding='utf-8'))
    pitches, facilities, gu = {}, [], None
    for e in data.get('elements', []):
        tags = e.get('tags', {})
        if e.get('type') == 'area':
            gu = tags.get('name:ko') or tags.get('name')
            continue
        p = point(e)
        if p is None:
            continue
        if tags.get('leisure') == 'pitch':
            key = f"{e['type'][0]}{e['id']}"
            if key in pitches or tags.get('access') in ('private', 'no'):
                continue
            sp = sports_of(tags)
            if sp:
                pitches[key] = dict(id=key, p=p, tags=tags, sports=sp, gu=gu or '서울')
        else:
            name = tags.get('name:ko') or tags.get('name')
            if name:
                # 체육관·스튜디오(sports_centre)는 코트 바로 옆(80m)일 때만 이름을 빌려준다
                reach = 0.08 if tags.get('leisure') == 'sports_centre' else 0.3
                facilities.append((name, p, 'amenity' in tags, reach))

    groups = []
    for sport in ('농구', '축구'):
        items = sorted((x for x in pitches.values() if sport in x['sports']), key=lambda x: x['id'])
        used = set()
        for x in items:
            if x['id'] in used:
                continue
            members = [y for y in items if y['id'] not in used and km(x['p'], y['p']) <= 0.06]
            used.update(y['id'] for y in members)
            c = (sum(y['p'][0] for y in members) / len(members), sum(y['p'][1] for y in members) / len(members))
            if any(km(c, a) <= 0.15 for a in avoid_pts):
                continue
            if any(km(c, (q['lat'], q['lng'])) <= 0.1 and q['sport'] == sport for q in avoid_public):
                continue
            groups.append(dict(sport=sport, members=members, p=c, gu=x['gu']))

    counters, out = {}, []
    for g in sorted(groups, key=lambda g: (g['gu'], g['sport'], -g['p'][0], g['p'][1])):
        tags = next((m['tags'] for m in g['members'] if m['tags'].get('name')), g['members'][0]['tags'])
        sports_txt = [m['tags'].get('sport', '') for m in g['members']]
        futsal = g['sport'] == '축구' and all('futsal' in s and 'soccer' not in s for s in sports_txt)
        word = '풋살장' if futsal else {'농구': '농구장', '축구': '축구장'}[g['sport']]
        own = tags.get('name:ko') or tags.get('name')
        # '농구장'·'Basketball Court'처럼 종류만 적힌 이름은 이름이 없는 것으로 본다
        if own and not re.sub(r'(?i)농구|축구|풋살|족구|코트|구장|경기장|운동장|장|잔디|인조|천연|다목적|종합|basketball|soccer|futsal|football|court|pitch|field|\d|\s', '', own):
            own = None
        near = min(((km(g['p'], f[1]), f) for f in facilities if km(g['p'], f[1]) <= f[3]),
                   default=(9, None), key=lambda t: t[0])
        close = near[1] is not None
        if own:
            name = own if re.search('농구|축구|풋살|코트|구장|경기장', own) else f'{own} {word}'
        elif close:
            name = f'{near[1][0]} {word}'
        else:
            counters[(g['gu'], word)] = counters.get((g['gu'], word), 0) + 1
            name = f"{g['gu']} {word} {counters[(g['gu'], word)]}"
        base, n = name, 2
        while name in taken:
            name, n = f'{base} {n}', n + 1
        taken.add(name)
        indoor = tags.get('indoor') == 'yes' or tags.get('covered') == 'yes'
        notes = []
        if len(g['members']) > 1:
            notes.append(f"코트 {len(g['members'])}면")
        if tags.get('surface') in SURFACE:
            notes.append(f"바닥 {SURFACE[tags['surface']]}")
        if tags.get('lit') == 'yes':
            notes.append('야간 조명')
        if close and near[1][2]:
            notes.append('학교 시설이라 개방 여부를 먼저 확인하세요')
        hours_tag = tags.get('opening_hours', '')
        out.append(dict(
            id='osm-' + g['members'][0]['id'] + ('-b' if g['sport'] == '농구' else '-s'),
            name=name, area=g['gu'], lat=g['p'][0], lng=g['p'][1], sport=g['sport'],
            kind=('실내 ' if indoor else '') + ('학교 ' if close and near[1][2] else '') + word,
            note=' · '.join(notes), address='',
            hours='24시간' if hours_tag == '24/7' else '', fee='무료' if tags.get('fee') == 'no' else '',
            booking='', phone='', homepage='', photo='', source='OpenStreetMap', updated=''))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--osm', help='Overpass 결과 JSON (선택)')
    args = ap.parse_args()
    curated_names, curated_pts = curated_places()
    public = public_places()
    taken = set(curated_names) | {p['name'] for p in public}
    osm = osm_places(args.osm, curated_pts, public, taken) if args.osm else []
    places = public + osm
    count = lambda src, sp: sum(1 for p in places if p['source'].startswith(src) and p['sport'] == sp)
    summary = (f"공공데이터 농구 {count('공공', '농구')} · 축구 {count('공공', '축구')} / "
               f"OSM 농구 {count('Open', '농구')} · 축구 {count('Open', '축구')}")
    lines = [
        '// GENERATED by tool/place_data.py — 직접 고치지 말고 스크립트로 다시 만드세요.',
        '// 출처: 공공데이터포털 「전국공공시설개방정보표준데이터」, © OpenStreetMap contributors (ODbL)',
        f'// {summary}',
        '',
        "part of 'sport_place.dart';",
        '',
        'const _importedPlaces = <SportPlace>[',
    ]
    for p in places:
        fields = [f"id: {dart_str(p['id'])}", f"name: {dart_str(p['name'])}", f"area: {dart_str(p['area'])}",
                  f"latitude: {p['lat']:.6f}", f"longitude: {p['lng']:.6f}", f"sports: [{dart_str(p['sport'])}]",
                  f"kind: {dart_str(p['kind'])}"]
        for key, field in (('note', 'note'), ('address', 'address'), ('hours', 'hours'), ('fee', 'fee'),
                           ('booking', 'booking'), ('phone', 'phone'), ('homepage', 'homepage'),
                           ('photo', 'photoUrl'), ('source', 'source'), ('updated', 'updated')):
            if p[key]:
                fields.append(f'{field}: {dart_str(p[key])}')
        lines.append('  SportPlace(' + ', '.join(fields) + '),')
    lines += ['];', '']
    OUT.write_text('\n'.join(lines), encoding='utf-8')
    print(f'{OUT.relative_to(ROOT)}: {summary}')


if __name__ == '__main__':
    main()
