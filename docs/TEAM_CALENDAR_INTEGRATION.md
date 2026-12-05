# 12/02 팀 브랜치 통합 · 개인 캘린더 자동 반영

기준일: 2026-12-02 (KST). 신규 브랜치: `feature/calendar-team-integration_sangmin`.
출발점은 `main`과 동일한 `feature/group-integration_sangmin` (`40504a3`)입니다.
원격 22개 브랜치를 fetch 후 비교했고 최신 팀 기능을 새 브랜치로 통합했습니다. 초기 통합 때에는 main을 유지했고, **2026-12-02 사용자 요청으로 `21a6c9d`까지 main에 병합했습니다.** 기존 팀원 브랜치는 보존했습니다.

요구사항 출처: [남은 수정·개발 체크리스트의 5번](https://app.notion.com/p/4283640ee80d81ecacb5d4d9c5d05d0a), [기존 프로젝트 현황](https://app.notion.com/p/4233640ee80d812cb839da16afc0de36).

## 새로 통합한 변경

| 담당 | 원격 브랜치 / 확인 커밋 | 반영 내용 |
| --- | --- | --- |
| 재경 | `feature/local-mode_jaekyung` / `b8a68cd` | 서버 없는 기본 로컬 모드, 지도 마커·레이블·타일 스타일 수정 |
| 지한 | `feature/final-ai-match_jihan` / `2d5143f` | OpenRouter AI, 회원 추천·주간 계획, 실제 날씨 통일, 공용 DEMO 방문자별 작업 공간, QR 발급/인증 분리 |
| 재민 | `feature/notification_jaemin` / `c7edc1e`, `feature/recruitment-delete_jaemin` / `6f749e9` | 앱 내 알림·읽음 처리, 작성자만 미병합 모집글 삭제. 삭제 브랜치에 알림 커밋 포함 |
| 이찬 | `feature/ranking-layout_leechan` / `cca560b` | 랭킹 화면 폭 대응, 내 랭킹 요약, 러닝 평균 페이스, 상단바 정리 |
| 상민 | `feature/signup-email-verification_sangmin` / `39285a6` | 공용 서버 회원가입 이메일 소유 확인, 기존 회원 추가 인증, SMTP 재사용 |
| 이번 작업 | `feature/calendar-team-integration_sangmin` | 참가·병합 확정과 개인 캘린더 연결, 데이터 보존·중복 방지, 통합 오류 수정 |

지한 브랜치는 재경 코드 변경을 포함하지만 커밋 이력상 재경 브랜치의 후손은 아니었습니다. 두 브랜치를 실제 병합하고 충돌을 해결해 각 이력을 보존했습니다. 알림·DEMO 서버 새로고침·랭킹 상단바·이메일 인증도 함께 유지했습니다.

## 캘린더 사용법과 확정 정책

1. 커뮤니티에서 모집글을 작성하거나 다른 모집글에 참가합니다.
2. 모집 상세의 **내 캘린더 보기** 또는 하단 **내정보 → 내 운동 캘린더**에서 해당 날짜를 확인합니다.
3. 작성자와 참가자에게 같은 모집 ID의 일정이 각각 한 번만 생깁니다.
4. 병합 제안·조건 재협의·일부 동의 중에는 원래 모집 일정이 유지됩니다. 아직 확정되지 않은 병합 일정은 생성하지 않습니다.
5. 필요한 참가자 전원이 동의하면 원래 모집 일정들을 제거하고, 공통 시간·최종 장소의 병합 일정 하나를 각 참가자에게 등록합니다.
6. 일반 모집 참가 취소·작성자 삭제·운영자 삭제 시 해당 모집에 연결된 일정만 제거합니다. 개인 일정과 QR 완료 기록은 남깁니다.

| 상황 | 처리 |
| --- | --- |
| 같은 요청 재전송·새로고침 | `recruitment-모집ID`로 중복 방지 |
| 개인 일정과 시간 중복 | 참가를 막지 않고 캘린더 카드에서 경고 |
| 모집 시간·장소 변경 | 정식 모집 데이터의 변경이 저장될 때 연결 일정 갱신; 병합은 공통 시간으로 교체 |
| 캘린더에서 모집 일정 수정·삭제 | 직접 편집을 막고 모집 상세로 안내; 완료 체크는 가능 |
| 미확정 병합 거절·만료 | 원래 모임은 남으므로 원래 일정 유지 |
| 확정된 병합 모집 취소 | 기존 팀 정책상 일반 회원의 탈퇴·삭제 불가. 운영자 삭제 시 연동 일정 제거 |
| 자정을 넘는 일정 | 실제 기간 저장, 양쪽 날짜에 표시 |
| 기존 데이터 | 앱 복원/서버 시작 시 기존 참가 관계에서 누락된 일정 보충 |

모집글 전체 편집·확정 이후 재협의 UI를 새로 만든 것은 아닙니다. 해당 흐름은 별도 작업입니다. Google/Apple 캘린더로 내보내기도 이번 범위에 포함하지 않습니다.

## 저장 방식과 안정성

- **로컬:** 참가 상태와 모든 관련 프로필 일정을 한 저장 단위로 기록합니다. 쓰기 실패 시 메모리 상태도 갱신하지 않습니다. 같은 기기·브라우저·주소에서 복원되며 다른 기기와 공유되지 않습니다.
- **공용 서버:** 모집·참가·병합과 참가자 일정을 SQLite 트랜잭션 하나로 저장합니다. 일정 저장이 실패하면 참가/병합도 함께 되돌립니다. 다른 기기는 새로고침 또는 재로그인으로 반영합니다.
- **공용 DEMO:** 방문자별 별도 계정·작업 공간을 유지합니다. 기본 내 모집글도 첫 응답부터 캘린더에 표시하며 실제 회원 및 다른 DEMO 방문자와 섞이지 않습니다.
- 서버가 원본 참가자 ID로 계산합니다. 클라이언트의 프로필 수정으로 다른 모임의 일정을 위조하거나 연결 일정을 떼어낼 수 없습니다. 버전 충돌은 기존 오류 처리로 새로고침을 요구합니다.
- QR XP/인증 기록과 모집 예정 일정은 별도입니다. 캘린더 완료 체크만으로 XP나 공용 승패를 지급하지 않습니다.

## 통합 중 함께 수정한 문제

- 날씨 요청 완료 처리에서 제거된 Future를 반환해 자기 자신을 기다리던 문제 수정. 지도/분석의 무한 로딩 방지 및 캐시·재시도 회귀 테스트 추가.
- 320px·200% 글자 크기에서 커뮤니티 병합 안내의 가로 넘침 수정.
- 공용 DEMO 변경에 맞춰 서버 세션 복원·격리 테스트 갱신; 실제 회원/샘플 매칭 프로필의 이메일 비공개 유지.
- QR 발급 시 주최자를 출석자로 미리 넣지 않는 지한의 정책에 맞춰 검증 수정.
- `tool/build_shared_web.sh`에 `USE_SERVER=true`를 명시해 공용 서버용 빌드가 로컬 모드로 나오는 문제 방지. `tool/run_web.sh`는 전달 인수를 지원합니다.
- 이메일 인증·공용 서버 문서의 실행 모드 옵션 보완.

## 실행

프로젝트 루트에서 실행합니다. 현재 작업 중인 변경은 보관한 뒤 브랜치를 전환하세요.

```sh
git fetch origin
git switch feature/calendar-team-integration_sangmin
flutter pub get
```

로컬 체험:

```sh
bash tool/run_web.sh
```

원래 Chrome 프로필의 `http://localhost:7363`을 사용하면 같은 로컬 저장소를 사용합니다. 새 포트·시크릿 프로필·다른 기기는 별도 저장소입니다. 실제 LLM/SMTP 인증은 로컬 모드에 없습니다.

공용 서버 개발은 Node 24 이상에서 기존 `server/.env` 및 `DATABASE_PATH`를 유지합니다.

```sh
cd server
npm ci
npm start
```

다른 터미널, 프로젝트 루트:

```sh
bash tool/run_web.sh --dart-define=USE_SERVER=true
```

웹을 서버와 함께 제공할 때:

```sh
bash tool/build_shared_web.sh
```

서버 `WEB_ROOT`를 이 프로젝트의 `build/web` 절대 경로로 설정합니다. 팀 운영은 외부 배포 없이 PC에서 Node 서버를 로컬 실행합니다. 여러 기기에서 같은 DB를 사용하려면 하나의 서버 PC에 접속하도록 LAN 바인딩·주소를 설정해야 합니다. 웹 GPS·카메라는 localhost 또는 HTTPS에서 사용합니다. 코드 푸시만으로 실행 중인 서버가 업데이트되지는 않습니다. OpenRouter 키는 실제 LLM, SMTP는 이메일 인증/재설정에 각각 필요합니다. 캘린더 자체에는 두 키가 필요하지 않습니다.

## 12/02 main 병합 검증

- 통합 대상: `feature/calendar-team-integration_sangmin`의 `21a6c9d`. 병합 전 원격 main: `40504a3`. 코드 충돌 없음.
- 기존 로컬·원격 기능 브랜치의 커밋은 모두 통합 대상의 이력에 포함되어 있습니다. 별도 이력에 남은 `c862935`는 과거 병합 안내 문서 수정이며, 해당 안내는 최신 문서에 반영되어 있습니다. 커밋하지 않은 다른 작업 폴더의 수정은 포함하지 않았습니다.
- `flutter analyze`: 문제 없음. `flutter test`: 228개 통과. 서버 `npm test`: 85개 통과.
- 기본 로컬 모드와 `USE_SERVER=true` 모드 웹 release 빌드 모두 성공.
- 실제 SMTP 수신·OpenRouter 응답·Android/iOS 실기기는 이번 병합 검증에서 실행하지 않았습니다.

## 초기 통합 검증 기록

- Flutter 3.47.4 / Dart 3.13.3 / Node 24.1.0.
- `flutter analyze`: 문제 없음.
- `flutter test`: 214개 통과. 마지막 운영자 표시 보완 후 관련 14개 테스트 재검증 통과.
- `cd server && npm test`: 80개 통과.
- 로컬 모드와 `USE_SERVER=true` 공용 모드 웹 release 빌드 각각 성공.
- 빌드된 웹 파일 제공, 실제 Node HTTP 서버 health, DEMO 진입→기본 일정→참가→상태 재조회→참가 취소까지 임시 DB로 실행 확인.
- 자동 검증: 로컬/서버 병합 전원 동의, 동시 중복 승인, 취소·삭제, 개인/QR 기록 보존, SQLite 재시작, 다른 기기 로그인, DEMO 격리, 저장 실패 롤백, 기존 DB/로컬 데이터 보충, 위조 일정·낡은 버전 거부, 날짜 넘김·중복 경고 UI.
- 실제 OpenRouter 호출·SMTP 수신·외부 배포 및 Android/iOS 실기기 테스트는 수행하지 않았습니다. 운영 DB·실제 비밀값은 변경하지 않았습니다. 브라우저 자동화 연결이 불안정해 실제 브라우저 클릭 흐름은 완료하지 못했으며 UI는 Flutter 위젯 테스트로 검증했습니다.

## 남은 일

- 로컬 Node 서버의 DB 보존·백업 및 같은 서버에 대한 팀원 기기 접속 검증. 외부 배포는 현재 범위에서 제외합니다.
- 실제 SMTP 메일 수신과 OpenRouter 키/모델 응답 확인. 기본 서버 AI 동시 실행 2개·분당 20요청 제한이 있으므로 동시 사용 시 429가 발생할 수 있습니다. 20명 실부하 검증은 별도입니다.
- 알림은 앱에서 조회한 변경을 감지하고 읽음 상태를 기기에 저장합니다. 서버 영구 알림함·다른 기기 읽음 동기화·OS 푸시는 아직 없습니다.
- 최종 확정 모임의 일반 회원 재협의/시간 변경/취소 정책과 UI, 장기 팀 가입 내역 정리.
- 지도 타일·실제 예보에는 인터넷이 필요합니다. 코트 실시간 점유/예약은 제공하지 않습니다.
- main 병합 완료 후 팀원은 최신 main을 받아 앱과 로컬 Node 서버를 함께 갱신합니다.

## 원격 전체 브랜치 점검표

아래 커밋은 작업 시 fetch한 원격 기준입니다. 새 캘린더 브랜치는 이 점검 이후 추가했습니다.

| 브랜치 | HEAD | 처리 |
| --- | --- | --- |
| main | 40504a3 | 기준 유지 |
| feature/group-integration_sangmin | 40504a3 | 기준 유지 |
| feature/local-mode_jaekyung | b8a68cd | 새 통합 브랜치에 병합 |
| feature/final-ai-match_jihan | 2d5143f | 새 통합 브랜치에 병합 |
| feature/notification_jaemin | c7edc1e | 삭제 브랜치를 통해 포함 |
| feature/recruitment-delete_jaemin | 6f749e9 | 새 통합 브랜치에 병합 |
| feature/ranking-layout_leechan | cca560b | 새 통합 브랜치에 병합 |
| feature/signup-email-verification_sangmin | 39285a6 | 새 통합 브랜치에 병합 |
| feature/integration-fixes_sangmin | c862935 | 기능은 기존 main에 포함; 이후 README 문구 수정 1건은 현재 통합 안내로 대체 |
| assignment/http-communication_sangmin | 2f09128 | 기존 main에 포함 |
| assignment/routing-screens_sangmin | 534df81 | 기존 main에 포함 |
| assignment/stateful-widgets_sangmin | 668ea36 | 기존 main에 포함 |
| feature/ai-recruitment_jaemin | c20006f | 기존 main에 포함 |
| feature/email-password-reset_sangmin | c6a3658 | 기존 main에 포함 |
| feature/exercise-assist-jihan | 668ea36 | 기존 main에 포함 |
| feature/group-merge_jaemin | 0ecd97d | 기존 main에 포함 |
| feature/integration_jaekyung | ff662e3 | 기존 main에 포함 |
| feature/map-screen_jaekyung | 351b713 | 기존 main에 포함 |
| feature/ranking_leechan | 4e420c5 | 기존 main에 포함 |
| feature/sangmin-member-calendar-ai_sangmin | 977c6b8 | 기존 main에 포함 |
| myinfo_jihan | cc4b1e8 | 기존 main에 포함 |
| qr_matching_jihan | 10413fd | 기존 main에 포함 |
