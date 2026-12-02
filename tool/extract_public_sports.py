#!/usr/bin/env python3
"""전국공공시설개방정보표준데이터(.xls)에서 서울의 운동 시설만 뽑아 tool/data/seoul_public_sports.json 으로 저장.

사용법:  pip install xlrd   →   python tool/extract_public_sports.py 다운받은파일.xls
출처: 공공데이터포털 「전국공공시설개방정보표준데이터」 (출처 표시 후 자유 이용)
원본 xls(수 MB)는 저장소에 넣지 않고, 필요한 열만 담은 작은 JSON만 넣는다.
"""
import json, re, sys
from pathlib import Path

import xlrd

KEEP = ['개방시설명', '개방장소명', '개방시설유형구분', '휴관일', '평일운영시작시각', '평일운영종료시각',
        '주말운영시작시각', '주말운영종료시각', '유료사용여부', '사용기준시간', '사용료', '부대시설정보',
        '신청방법구분', '시설사진정보', '소재지도로명주소', '소재지지번주소', '사용안내전화번호',
        '홈페이지주소', '위도', '경도', '데이터기준일자', '제공기관명']
SPORT = re.compile('축구|풋살|체육관')


def main(path):
    sheet = xlrd.open_workbook(path).sheet_by_index(0)
    header_row = next(r for r in range(5) if '개방시설명' in sheet.row_values(r))
    header = sheet.row_values(header_row)
    out = []
    for r in range(header_row + 1, sheet.nrows):
        row = dict(zip(header, sheet.row_values(r)))
        addr = f"{row.get('소재지도로명주소', '')}{row.get('소재지지번주소', '')}"
        kind = f"{row.get('개방시설유형구분', '')} {row.get('개방시설명', '')}"
        if '서울' not in addr[:5] or not SPORT.search(kind) or not row.get('위도'):
            continue
        out.append({k: str(row.get(k, '')).strip() for k in KEEP})
    dest = Path(__file__).resolve().parent / 'data' / 'seoul_public_sports.json'
    dest.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding='utf-8')
    print(f'{dest.name}: {len(out)}곳')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('사용법: python tool/extract_public_sports.py 파일.xls')
    main(sys.argv[1])
