> 참고: 이 문서는 과거 공용 서버 모드의 구현 기록입니다. 현재 배포본은 `USE_SERVER=false` 로컬 저장 모드와 Flutter 직접 OpenRouter 호출을 사용하며, 이 문서의 서버 실행 절차는 현재 기본 실행에 필요하지 않습니다.

# AI 모임 병합 · 공용 서버 통합

## 공용 서버 통합 내용

- 통합 브랜치: `feature/group-integration_sangmin`. main 반영 이력은 GitHub 커밋 이력에서 확인할 수 있다.
- 기준: `feature/integration-fixes_sangmin`의 `64656e8` + `feature/group-merge_jaemin`의 `0ecd97d`.
- 6개 충돌 파일을 수동 통합하여 QR 세션·중복 방지·랭킹·공용 인증·정적 웹 제공을 유지한다.
- 일반 계정의 참가/취소, 병합 요청/동의/거절/수정 제안은 공용 SQLite에 저장한다. DEMO는 기존 기기 내 저장을 유지한다.
- `POST /api/shared/participate`: `{postId, join}`. 로그인한 사용자의 참가만 변경한다.
- `POST /api/shared/merge-request`: `{postIds, fingerprint, terms}`. 서버가 원본 모집글에서 인원·시간·거리·종목별 조건을 다시 계산한다.
- `POST /api/shared/merge-respond`: `{requestId, revision, action, terms?}`. action은 `accept`, `reject`, `counter`. 모든 참가자 동의 후 한 DB 트랜잭션으로 원본 글을 병합 글로 교체한다.
- 모집글별 `mergeFingerprint`는 서버 원본의 SHA-256이며, 후보 fingerprint는 해당 값들을 순서대로 JSON 직렬화한 문자열이다. 회원 ID 마스킹/클라이언트 시간대 변환에 영향받지 않는다. DEMO의 기존 fingerprint 형식은 보존한다.
- 요청은 참여 당사자와 운영자에게만 반환한다. 일반 회원 응답에서는 다른 회원 이메일 ID를 마스킹한다. 사용자 자유 입력에 직접 적은 개인정보를 제거하는 기능은 아니다.
- 참가 인원 변경·모집글 삭제·시간 만료·경합 병합 완료 시 해당 요청이 만료된다. 수정 제안은 revision을 올리고 이전 동의를 초기화한다.
- AI 검토 API는 공용 API 주소 및 로그인 토큰을 사용한다. AI가 실제 승인/DB 변경을 수행하지 않는다. LLM 없이도 직접 조건을 작성하여 협의할 수 있다.
- 요청 관리/추천/상세의 새로고침 버튼으로 다른 기기의 결과를 가져온다. 실시간 푸시·자동 캘린더 등록·시설 예약은 범위 밖이다.
- 기존 DB의 새 필드는 빈 목록으로 읽는다. 기존 운영 데이터/QR 기록을 덮어쓰지 않는다.

## 검증 및 실행

로컬 확인 결과: `flutter analyze` 문제 없음, Flutter 테스트 179개 통과, Node 테스트 54개 통과, 웹 릴리스 빌드 성공. Android 디버그 APK 빌드 성공. 기존 Kotlin Gradle Plugin/Java 8 및 위치 플러그인 deprecation 경고는 남아 있으나 이번 빌드는 통과했다.

`server/`에서 `npm ci`, `npm test`; 루트에서 `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build web --release`.

테스트는 임시 SQLite 및 로컬 HTTP 서버를 사용하며, 실제 팀 DB/SMTP/OpenRouter를 호출하지 않는다. `test/shared_repository_test.dart`는 서로 독립된 Flutter 저장소 클라이언트가 HTTP로 참가·조건 수정·최종 승인 및 조회를 수행한다. 실제 키를 사용하는 LLM 응답과 실제 여러 기기의 UI는 별도 확인 대상이다.

실행 시에는 선택한 작업 폴더의 서버와 앱을 함께 사용한다. 기존 서버의 `.env`나 운영 DB를 시험 폴더에 복사하지 않는다. 필요하면 별도 임시 DB와 포트를 지정한다. 외부 공용 서버 배포는 별도 작업이다. GitHub 병합만으로 실행 중인 서버가 갱신되지는 않는다.

---

## 아래는 재민 브랜치의 기존 로컬 프로토타입 기록

아래의 기기 내 저장 및 검증 한계 설명은 DEMO/이전 구현을 설명하며, 일반 계정에는 위 공용 서버 통합 내용이 우선한다.


기준 ZIP: git archive commit `2ee74d6c9a297c8a5f56bbda66dddc9627b0ba10`.
기존 Flutter/Node.js/OpenRouter AI 모집글 및 지도 기능을 유지한다. main에 직접 적용하지 않는다.

## 적용 및 실행 (Windows PowerShell)

- `git branch --show-current`가 `feature/group-merge`인지 확인하고 `git status --short`로 미커밋 작업이 없는지 확인한다.
- 기준 커밋 이후 변경이 있으면 수정 파일을 덮어쓰기 전에 diff를 확인한다.
- `Expand-Archive -Path "$HOME\Downloads\group_merge_changed_files.zip" -DestinationPath . -Force`
- 기존 `server/.env`는 건드리지 않는다. 기존 서버 AI 키를 `OPENROUTER_API_KEY`로 설정한다. 모임 병합 검토도 공통 `OPENROUTER_MODEL=deepseek/deepseek-v4.1-flash`을 사용한다.
- 서버를 재시작: `cd server`, `npm.cmd ci`, `npm.cmd test`, `npm.cmd start`.
- 별도 터미널에서 프로젝트 루트: `flutter pub get`, `flutter analyze`, `flutter test`, `flutter run -d edge --web-port 7357`.
- 웹 로컬 저장소는 브라우저와 origin(포트 포함)별로 분리된다. 예시 포트 7357을 시연 내내 유지한다. 기존 브라우저 데이터가 다른 포트에 있다면 그 포트를 사용한다.

## 시연 (같은 브라우저 탭/주소, 계정 전환)

1. DEMO A 계정에서 농구 모집글 작성. 미래의 같은 날짜/시간, 같은 지도 장소, 최소 2/최대 6명, 동일 강도/경기 방식, 병합 허용 체크. 작성자는 기본 참가자 1명. 추가사항에 `중간 휴식 없이 운동` 입력.
2. 로그아웃 후 DEMO B 계정으로 전환. 관심 종목에 농구를 추가/설정하고 동일 조건으로 두 번째 글 작성. 추가사항에 `중간에 2분 휴식 희망` 입력.
3. DEMO C 계정으로 전환하고 같은 정형 조건의 세 번째 모집글 생성. 추가사항은 비워도 된다.
4. A 계정으로 로그인 → 커뮤니티 → 농구 → 내 모집글 아래 AI 모임 병합 추천. A+B, A+C, A+B+C 등의 가능한 조합 표시. 둘 다 최소 인원 미달이어야 한다. 3개 병합만 시험하려면 세 모집글의 최소 인원을 3으로 설정한다.
5. 후보 선택 → AI 추가 사항 분석 (둘 이상 원문이 있을 때) → 제안 선택 또는 직접 조건 수정 → 병합 요청. 원문은 모두 표시된다. 추가사항이 0~1개인 경우 모델 호출 없이 요청 가능.
6. B 계정 → 농구 커뮤니티의 모임 병합 관리 → 받은 요청. 수락 또는 거절, 모집자는 새 조건 수정 제안 가능. 새 제안을 보내면 이전 동의가 초기화된다.
7. A+B+C 조합이면 C까지 같은 제안에 수락해야 한다. 작성자 외 참가자가 존재하면 그 계정들도 동의해야 한다. 최종 동의 후 기존 글을 목록에서 제거하고 병합 확정 글을 한 개 생성한다. 경합 요청은 만료된다.
8. 별도 참가 기능: 다른 회원 글 상세에서 참가하기/참가 취소. 인원 변경 시 진행 중 요청이 만료된다. 이 기능은 같은 기기에서만 저장되는 프로토타입이다.

## 정형 조건 알고리즘

- 미래 일정, 회원이 직접 등록한 글, 좌표 있음, 병합 허용, 각 모집글 최소 인원 미달, 같은 종목, 서로 다른 글/모집자만 포함.
- 후보 전체 최대 직선거리 3km, 모든 모임의 공통 시간 30분 이상, 모든 모집글의 최소/최대 인원을 동시에 충족(참가 ID 중복 제거).
- 강도 차이 최대 한 단계. 종목별 선택값이 충돌하면 제외(무관/미지정은 제안 가능). 포지션 목록은 합집합을 제안하지만 실제 참가자 역할 충족은 검증하지 않는다.
- 거리 45 + 시간 40 + 강도 15 가중 점수. 성공 확률이 아님. 모든 2~3개 후보 조합을 비교하므로 데이터가 커지면 서버에서 인덱스와 페이지네이션 필요.
- 공통 시간 중 가장 늦은 시작부터 가장 빠른 종료까지 제안; 장소와 강도는 요청자 기준. 모든 참가자가 변경 조건 확인.
- 티어 계산/실제 팀별 역할 데이터 미구현. 티어 일치나 참가자 실력을 확인했다고 표시하지 않는다.

## LLM

`POST /api/group-merge/review` → `{extras:["모임 1 원문", "모임 2 원문", "선택 모임 3 원문"], proposal:"선택 사항"}`.
- LLM은 정형 후보 탐색이나 승인에 관여하지 않는다. 사용자 원문 details만 전달한다(구조화 추출 결과의 누락에 영향받지 않음). 원문에 직접 쓴 개인정보는 전송될 수 있으므로 넣지 않도록 안내한다.
- 비어 있거나 한 모임만 원문이 있는 경우 직접 처리(LLM 0회). 두 모임 이상 원문이 있으면 선택된 조합 분석 버튼 클릭마다 1회. 자유 입력 수정 제안의 재분석 버튼은 필요할 때만 호출. 실패 시 직접 협의 가능.
- AI는 충돌 설명과 전체 조건 절충안 최대 3개만 생성. AI 출력은 사실/조건 충족이나 합의를 보장하지 않는다. 사용자 승인이 필요하다.
- 기존 서버의 localhost CORS, rate limit, provider timeout, JSON 스키마 검증 재사용. 실제 API 응답 미검증.

## 저장/검증/한계

같은 기기의 MemberRepository/OperationsData JSON에 참가 ID와 요청·동의 revision을 추가한다. 예전 저장 자료는 작성자 1명 및 요청 없음으로 읽는다. 새 제안마다 기존 동의 초기화, 승인 직전 모집 조건/참가자 스냅샷 재검증, 최종 승인 후 같은 글의 다른 요청 만료. 별도 기기 간 공유, 실시간 알림, 동시 탭/다중 기기 트랜잭션, 서버 권한 검증은 미구현이다. 실제 서비스 전 백엔드 인증과 데이터베이스 트랜잭션 필요. 캘린더 자동 등록/시설 예약 없음.

Node 테스트 33개 통과(신규 7개 포함). 환경에 실제 nodemailer 패키지가 없어서 SMTP 경로에 사용되지 않는 임시 스텁으로 실행했으며 스텁은 배포하지 않는다. Flutter SDK 미설치로 Dart 테스트 8개 작성했지만 실행/빌드 미검증. 실제 OpenRouter 응답 역시 미검증.

## 커밋 전

`git check-ignore server/.env`가 파일명을 출력하고 `git ls-files server/.env`가 빈 결과인지 확인. 실제 키가 코드나 .env.example에도 없어야 한다.
`git status --short`로 파일 확인 후 필요한 파일만 stage/commit. `git push -u origin feature/group-merge`. main을 변경하거나 main으로 push하지 않는다.
