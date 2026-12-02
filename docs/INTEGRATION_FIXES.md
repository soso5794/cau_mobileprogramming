# 통합 브랜치 수정 · 2026-11-29

작업 브랜치: `feature/integration-fixes_sangmin`. 기반: `feature/integration_jaekyung` (공유 이력 정리 후 `ff662e3`). QR/매칭 변경: `qr_matching_jihan` (`10413fd`) 병합. **2026-11-30 main 반영 완료**: [PR #2](https://github.com/soso5794/cau_mobileprogramming/pull/2), 병합 커밋 `5dfefba`.

이 문서는 11/29 기반 수정의 기록입니다. 후속 모임 병합·공용 참가 기능까지 포함한 최신 main은 [0581af1 통합 이력](https://github.com/soso5794/cau_mobileprogramming/commit/0581af1433f8f44185eed66ae3b2d1654948bad2)과 [최신 통합 문서](https://github.com/soso5794/cau_mobileprogramming/blob/main/docs/GROUP_MERGE.md)를 참고하세요. 아래 169/38 테스트 개수는 당시 결과이며, 11/30 통합본은 Flutter 179개·서버 54개입니다.

## 11/29 수정 결과

| 영역 | 적용한 변경 | 확인 방법 |
|---|---|---|
| 마이페이지·타입 | 티어/경험치·참가 통계의 긴 텍스트를 가변 폭으로 배치. 테스트 헬퍼의 반환 타입과 미사용 변수 수정 | 320px 화면·글자 200%·다크 모드 위젯 테스트, 정적 분석 |
| 일반 회원 | SQLite 공용 계정, scrypt 해시, DB 세션, 프로필·설문·일정·알림 선호·저장 장소명 공유 | 서로 다른 HTTP 클라이언트 로그인·조회, DB 재생성 후 복원, 충돌 409 |
| 이전 데이터 | 원래 브라우저의 기존 이메일/비밀번호 검증 후 서버로 이전, 로컬 원본 보존 | 원본 저장소 동일성·중복 가입 거부 테스트 |
| 비밀번호 재설정 | 기존 SMTP 모듈 재사용. 이메일 코드 확인 후 서버 비밀번호 변경·전체 로그인 세션 만료 | 실제 HTTP 재설정 흐름, 만료·재사용·오답·SMTP 실패 테스트 |
| 운영자·모집·랭킹 | 서버 권한 검사, 종목별 랭킹과 지도 좌표가 있는 회원 모집글 공유, 새로고침 | 일반 회원의 관리자 쓰기 거부, 다른 기기 조회·개인정보 필터 테스트 |
| QR | 서버에 발급 기록 저장, 결과/발급시간 대조, 중복 적립 차단, XP/일정 원자적 저장 | 위조·미등록·동시 중복 인증 거부, 실제 Dart→HTTP→SQLite 클라이언트 테스트 |
| OSM | Android 위치 권한 유지, HTTPS 위치 안내, 잘못된 좌표 거부, 늦은 검색 응답 무시, 타일 실패/재시도, 표시 중인 지도 출처 링크 | 지도·검색·모집 핀 테스트, 좁은 화면 출처 표시 테스트 |
| 배포 | 웹과 API 동일 origin, 기존 DB/운영자 보존, Node 24 + 영구 SQLite, Docker 실행 준비 | release 웹/Android debug 빌드, 실제 서버 `/health`·웹 응답 확인 |

## 11/29 검증 기록

- `flutter analyze`: **No issues found**.
- `flutter test`: **169개 통과**.
- `npm test --prefix server`: **38개 통과**.
- `flutter build web --release`: 통과.
- `flutter build apk --debug`: 통과. 기존 Kotlin/Java 플러그인 호환성 경고는 남아 있어 향후 Flutter 업그레이드 시 점검 필요.
- 이 PC의 기존 SMTP 설정: 서버 연결·계정 인증 성공. 실제 재설정 메일을 발송해 받은편지함에서 확인하는 테스트는 수행하지 않음.
- 기존 공용 SQLite를 SQLite backup API로 백업한 뒤 재사용. 기존 운영자 계정 유지 및 공용 DB/메일 설정 활성 상태 확인. 백업·DB·설정 파일은 Git에서 제외.
- 브라우저 제어 연결이 제공되지 않아 수동 브라우저 화면 확인은 수행하지 못함. 화면 동작은 Flutter 위젯 테스트로 확인. 실물 GPS/카메라, iOS 실행은 미검증.

## 실행과 후속 설정

1. 팀원 모두 **같은 서버 주소**에 접속해야 공용 계정이 됩니다. 각자의 localhost에 별도 서버를 띄우면 DB도 별개입니다. [실행 안내](SHARED_SERVER.md)
2. 이전 기기 계정은 원래 브라우저·주소에서 로그인 화면의 **기존 기기 계정 공용 서버로 이전**을 실행합니다. 프로필·설문·일정은 유지하고, 서버 발급 기록이 없는 로컬 QR/XP는 공용 XP로 가져오지 않습니다.
3. 기존 SMTP 서버로 이메일 재설정이 가능합니다. 팀원별 SMTP 설정은 필요 없으며 공용 서버 한 곳에만 설정합니다. [메일 안내](PASSWORD_RESET.md)
4. 11/29 검증 당시 이 PC의 서버에는 OpenRouter/Geoapify 키가 없었음. 실제 운영 시 서버 설정을 다시 확인합니다. 서버 담당자가 키를 설정하면 일반 회원 로그인 후 AI 응답/모집 초안 및 주소 검색을 사용할 수 있습니다. OSM 지도·직접 위치 지정·Open-Meteo 날씨는 해당 키 없이 사용합니다.
5. 웹 GPS/카메라는 localhost 또는 HTTPS 환경이 필요합니다. HTTP LAN 시연에서는 검색/지도 직접 선택을 사용하세요. Android release는 HTTPS 서버 주소를 지정하세요.
6. 저장한 장소는 현재 이름을 계정에 보관합니다. 사용자 지정 장소의 좌표를 보관해 지도에서 다시 여는 즐겨찾기 기능은 별도 확장입니다. 모집글에 지정한 좌표는 서버에 저장됩니다.
7. 참가/취소·정원 검사·모임 병합 협의는 후속 11/30 통합본에서 공용 서버에 연결했습니다. 가입 단계 이메일 소유 확인은 후속 `feature/signup-email-verification_sangmin`에서 구현했습니다([안내](EMAIL_VERIFICATION.md), main 미반영). 병합 일정 자동 등록, 예약·코트 점유, 초대 알림·실시간 푸시, 외부 HTTPS 배포는 남은 작업입니다. QR은 사용자 입력 결과에 대한 참가 확인이며 경기 사실/승패의 객관적 검증은 아닙니다.

OSM 표시는 [공식 타일 이용 정책](https://operations.osmfoundation.org/policies/tiles/)에 맞춰 출처를 항상 노출하고, 앱 식별자를 설정하고, 웹 Referer를 차단하지 않도록 수정했습니다. flutter_map 기본 타일 캐시/브라우저 캐시를 유지하며 대량 다운로드 기능은 추가하지 않았습니다.
