# 운동 Assist

> **AI (OpenRouter, free multimodal models):** see [docs/AI_FEATURES.md](docs/AI_FEATURES.md). Build with `--dart-define-from-file=ai_keys.json` to enable the AI Coach, photo scan and AI settings with real models.

운동 Assist는 운동 메이트 탐색, 종목별 모집·참가, 모임 병합, QR 운동 인증, 개인 티어, 운동 일정·날씨 분석과 AI 운동 도우미를 제공하는 Flutter 앱입니다.

> **중요:** 이 프로젝트는 두 가지 실행 모드를 지원합니다. 기본 실행은 로컬 모드이고, 실제 OpenRouter AI와 공용 계정·DEMO 서버 작업 공간을 사용하려면 Node.js 서버를 실행한 뒤 `USE_SERVER=true`로 Flutter를 실행해야 합니다.

## 12/05 앱 디자인 (사진 중심 · 가독성)

`feature/app-design_jaekyung`은 지한의 `feature/team-crew-v2_jihan`(랭킹·팀·대회) 위에서 앱 전체 디자인을 다듬은 브랜치입니다.

- **글꼴**: 한글 가독성을 위해 Pretendard를 잘라낸 **AssistSans**를 기본 글꼴로 사용합니다(출처는 아래 [디자인·리소스 출처](#디자인리소스-출처)).
- **색**: 기본 강조색은 파랑 `#2F6BFF`, 종목 색은 앱 전체에서 하나(`sportColor`)로 통일했습니다 — 농구 주황 · 축구 초록 · 러닝 파랑. 지도 마커, 커뮤니티, 랭킹, 내정보가 같은 색을 씁니다.
- **사진**: 홈 배너·종목 타일, 커뮤니티 모집 카드와 모집 상세 헤더, 팀·대회 화면, 랭킹 기준 띠, 내정보 프로필 상단에 종목 사진을 깔고 흰 글씨는 어두운 그라데이션 위에만 올립니다.
- **랭킹**: 1~3위 메달 색 배지, 종목 색 그라데이션 요약 카드.

## 12/04 휴대폰 러닝 측정

`feature/running-record-followup_leechan`은 아래 기기 대회·캘린더 통합 코드에서 출발합니다. 홈의 **러닝 시작** 또는 내정보 → 러닝 기록 → **직접 러닝 측정**에서 워치 없이 시간·GPS 거리·평균 페이스를 측정하고 저장할 수 있습니다. 앱이 보이는 동안만 측정하며 화면 잠금·다른 앱 전환 시 자동 일시정지합니다. 재개, 종료 후 제목 입력·저장/버리기, 임시 기록 복구와 GPS 오차 제외를 제공합니다. **main 미병합**입니다.

[직접 측정·가져오기 조건·오차 처리·실기기 점검](docs/RUNNING_RECORDS.md)

## 12/04 기기 대회·개인 캘린더

`feature/tournament-calendar_sangmin`에서 대회·팀·경기 결과 확정과 개인 캘린더를 구현했습니다. 각 PC·브라우저가 독립적으로 저장하며, 서버 모드에서도 신규 대회 자료는 기기에 남습니다. 이찬의 러닝 기록 브랜치도 통합했습니다. **2026-12-04 main에 통합했습니다.**

[구현 범위·저장 정책·시연 순서·검증](docs/DEVICE_LEAGUE_CALENDAR.md)

## 랭킹·팀 메뉴와 팀 관리

하단 메뉴의 **랭킹**을 **랭킹·팀**으로 통합했습니다. 랭킹 화면 상단의 `랭킹` / `팀` 전환 버튼으로 종목별 개인·팀 랭킹과 팀 관리 화면을 이동할 수 있습니다. 팀 화면에서는 팀 생성, 종목·지역별 팀 찾기, 가입 신청·취소, 팀장 승인·거절, 내 팀 상세, 팀 정보 수정, 팀원 탈퇴·내보내기, 팀 해산, 기존 대회·경기 관리 기능을 제공합니다. `팀 만들기`·`대회 만들기` 옆의 `팀 관리`에는 `내 팀`, `받은 신청`, `내 신청`을 모았습니다.

대회 생성 시 `랭킹전` / `일반 대회`를 선택합니다. 일반 대회는 대회 내부 순위만 제공하며 공식 랭킹에 반영하지 않습니다. 랭킹전은 대회 주최자 또는 각 팀장이 경기 결과를 제출하고 주최자가 대회를 종료한 뒤, 운영자 1명이 대회 전체 결과를 한 번에 최종 승인하면 공식 종목별 랭킹에 반영됩니다. 경기별 별도 운영자 확정 단계는 없습니다. 거절된 대회는 주최자가 재심사를 요청할 수 있으며, 공인 이력을 저장합니다. 현재 랭킹전은 농구·축구에 한정됩니다.

팀과 대회 데이터는 기존 `LocalLeague` 저장소를 재사용합니다. 현재는 **기기별 저장**이며 다른 기기·브라우저로 자동 동기화되지 않습니다. `USE_SERVER=true`여도 팀·대회·경기·공인 심사 데이터는 서버 DB와 동기화되지 않으므로 운영자 심사는 해당 저장 공간을 공유하는 동일 기기에서만 가능합니다. 실제 여러 기기에서 운영하려면 별도 서버 API·DB와 서버 측 운영자 권한 검증이 필요합니다. 같은 기기에서 사용하는 계정은 일반 계정 작업 공간을 공유하고, DEMO 작업 공간은 계정별로 분리됩니다.

## 12/02 팀 통합 · main 반영

`feature/calendar-team-integration_sangmin`은 `feature/group-integration_sangmin`에서 출발해 재경의 로컬 모드·지도, 지한의 OpenRouter AI·공용 DEMO, 재민의 알림·작성자 삭제, 이찬의 랭킹 레이아웃, 상민의 이메일 인증을 합친 통합 브랜치입니다. **2026-12-02 main에 통합했습니다.** 통합 대상은 `21a6c9d`이며 이메일·닉네임 중복 확인, 개인 캘린더 자동 등록, 이찬의 최신 종목별 순위·공동 순위 규칙까지 포함합니다.

- 모집글 작성·참가 → 내정보의 캘린더에 자동 등록.
- 병합 요청 중에는 기존 일정 유지 → 전원 동의 완료 시 참가자별 병합 일정 1개로 교체.
- 참가 취소·모집글 삭제 시 연결 일정만 제거. 직접 만든 일정·QR 인증 기록 보존.
- 겹치는 일정 안내, 모집 상세로 이동, 앱 재시작·공용 서버 다른 기기 로그인 후 복원.
- 공용 서버 웹 빌드는 `bash tool/build_shared_web.sh`, 로컬 모드는 기존 기본 실행을 사용합니다.

[팀원별 변경·전체 브랜치 점검·캘린더 동작·검증 및 남은 과제](docs/TEAM_CALENDAR_INTEGRATION.md)

## 목차

1. [주요 기능](#주요-기능)
2. [프로젝트 구성](#프로젝트-구성)
3. [필요한 개발 환경](#필요한-개발-환경)
4. [처음 실행하기: 로컬 모드](#처음-실행하기-로컬-모드)
5. [실제 AI·공용 서버 모드 실행](#실제-ai공용-서버-모드-실행)
6. [DEMO 계정 사용](#demo-계정-사용)
7. [OpenRouter 및 AI 모델 설정](#openrouter-및-ai-모델-설정)
8. [데이터·환경 설정 보관](#데이터환경-설정-보관)
9. [테스트와 빌드](#테스트와-빌드)
10. [자주 발생하는 문제](#자주-발생하는-문제)
11. [알려진 제한 사항](#알려진-제한-사항)
12. [디자인·리소스 출처](#디자인리소스-출처)

---

## 주요 기능

### 계정과 프로필
- 이메일 기반 회원가입·로그인 및 로그인 세션 유지
- 회원가입 이메일·닉네임 중복 확인과 입력칸별 안내; 공용 서버는 가입용 인증메일 발송 전 이메일 중복 검사
- 운동 종목별 프로필·설문·운동 목표 관리
- 프로필 수정과 개인 운동 일정 관리
- 공용 서버 모드의 DEMO 방문자별 계정 및 작업 공간

### 운동 메이트 매칭
- 실제 회원의 공개 운동 프로필을 대상으로 매칭 후보 계산
- 모집글이 아니라 **개인 회원**을 추천 대상으로 사용
- 종목, 실력, 지역, 가능 시간, 운동 목적, 포지션 또는 러닝 페이스 등을 비교
- 서버 모드에서는 OpenRouter AI가 상위 후보의 소개, 공통점, 함께할 운동을 설명
- 이메일과 계정 ID는 AI 분석 프롬프트에 포함하지 않음

### 커뮤니티와 모임 병합
- 농구·러닝·축구 등 종목별 모집글 작성 및 참가·취소
- 모집 장소·시간·인원·운동 조건 표시
- 병합 허용 모집글의 조건 비교와 병합 요청·응답
- 병합 제안 및 검토 과정에서 서버 모드의 AI 보조 분석 사용 가능
- DEMO 작업 공간에서는 시연용 가상 상대 동의를 활용해 병합 흐름 체험

### QR 인증과 개인 티어
- QR 발급과 출석 인증을 별도 처리
- **QR 발급만으로 XP가 지급되지 않음**
- 실제 회원은 다른 참가자의 QR 스캔·인증 성공 후 XP 반영
- DEMO는 별도 가상 참가 인증 시뮬레이션으로 흐름을 체험
- 개인 티어: 브론즈 → 실버 → 골드 → 마스터 → 챌린저
- 각 티어 V~I 5단계, 총 25단계

### 운동 기록·날씨·주간 계획
- 홈 → 러닝 시작에서 휴대폰 GPS로 직접 측정·일시정지·재개·종료·저장. 내정보의 기록 상세·개인 캘린더에 연결하며, 기존 정확한 거리 조건에 맞는 기록만 러닝 랭킹에 반영
- 내정보 → 러닝 기록에서 Android Health Connect의 GPS 러닝 기록을 가져와 기기에 보관하고 경로·거리·총 시간·평균 페이스 조회 ([사용 조건과 검증 안내](docs/RUNNING_RECORDS.md))
- 개인 운동 기록 및 완료한 일정 조회
- Open-Meteo 기반 현재·시간별·7일 예보
- 지도·운동 분석·주간 계획에서 같은 장소 좌표와 예보 데이터를 사용
- 예보 조회 실패 또는 예보 범위 밖의 값은 임의 점수로 대체하지 않고 조회 불가로 표시
- 종목별 장소와 운동 가능 시간을 고려한 주간 계획 후보 생성
- 지도에서 저장한 장소는 이름과 좌표가 함께 저장되어, 검색으로 찾은 장소도 앱을 다시 켜면 ★ 마커로 표시
- 지도 기본 화면은 **모집글만** 표시하고, 농구장·축구장·러닝 스팟은 장소 필터로 켜서 확인 (모집글은 종목·기간 필터)
- 장소를 누르면 사진·주소·운영시간·이용료·예약 방법(모르는 값은 '정보 없음')과 **그 장소의 모집글**을 보고 모집 상세로 이동
- OpenStreetMap 서울 농구장·축구장 680곳, 공공데이터(전국공공시설개방정보) 축구장·실내 체육관 14곳, 러닝 스팟 12곳을 지도·모집글 장소 선택에 함께 사용 ([지도 장소 데이터](docs/MAP_PLACES.md))
- 장소 시트의 **이 장소로 모집하기**로 장소·좌표가 채워진 모집글 작성 화면을 열고, 그 시간의 예보·운동 지수를 확인
- 비 예보(강수확률 50% 이상)나 낮은 지수(40점 미만)면 같은 날 06~22시 중 더 나은 시간을 추천
- 서버 모드에서는 AI가 계획 후보를 검토하고 설명

### AI 기능
- AI 운동 도우미 채팅
- AI 메이트 매칭 분석
- AI 주간 운동 계획 검토·설명
- AI 모집글 초안 생성
- AI 모임 병합 조건 검토
- 서버의 OpenRouter 설정에 지정된 모델 사용

---

## 프로젝트 구성

```text
exercise-assist/
├─ android/                 # Android 앱 설정
├─ docs/                    # 기능 및 운영 문서
├─ lib/
│  ├─ ai/                   # AI 게이트웨이
│  ├─ calendar/             # 운동 일정·캘린더
│  ├─ community/            # 커뮤니티 데이터·모집 카드
│  ├─ features/             # 메이트 매칭·주간 계획·QR·티어
│  ├─ group_merge/          # 모임 병합
│  ├─ map/                  # 지도·위치·장소
│  ├─ members/              # 회원·프로필·팀·설정
│  ├─ ranking/              # 랭킹
│  ├─ screens/              # 주요 화면
│  ├─ shared/               # 로컬/공용 서버 저장소·API
│  └─ weather/              # 실시간 날씨·예보
├─ server/                  # Node.js 공용 API 서버와 SQLite 저장소
├─ test/                    # Flutter 테스트
├─ tool/                    # 웹 실행·빌드 스크립트
├─ web/                     # Flutter Web 파일
├─ pubspec.yaml
└─ README.md
```

## 필요한 개발 환경

| 도구 | 버전 / 조건 |
|---|---|
| Flutter | 3.44.0 이상 권장 3.47.4 |
| Dart | 3.12.0 이상 (Flutter와 함께 설치) |
| Node.js | 24 이상 |
| npm | Node.js 설치 시 함께 설치 |
| Git | 소스 코드 버전 관리 시 선택 사항 |
| 브라우저 | Chrome 권장 |

설치 여부 확인:

```powershell
flutter --version
 dart --version
node -v
npm.cmd -v
 git --version
```

Windows PowerShell에서 `npm`이 실행 정책 오류로 막히면 `npm` 대신 `npm.cmd`를 사용합니다.

---

## 처음 실행하기: 로컬 모드

로컬 모드는 Node.js 서버나 OpenRouter API 키 없이 Flutter 앱을 실행하는 모드입니다. 회원·일정 등 개인 데이터는 현재 기기의 브라우저 저장소에 저장되고, AI 기능은 로컬 규칙 기반 응답을 사용합니다. **실제 LLM 호출을 하려면 다음 절의 공용 서버 모드로 실행해야 합니다.**

1. ZIP을 압축 해제하거나 Git 저장소를 준비합니다.
2. VS Code에서 `pubspec.yaml`이 들어 있는 프로젝트 루트 폴더를 엽니다.
3. 메뉴에서 **터미널 → 새 터미널**을 선택합니다.
4. 아래 명령을 실행합니다.

```powershell
flutter pub get
flutter run -d chrome
```

Chrome이 자동으로 열립니다. 자동으로 열리지 않으면 터미널 안내에 나온 주소를 브라우저에서 엽니다.

---

## 실제 AI·공용 서버 모드 실행

실제 OpenRouter AI, 공용 회원 계정, 서버에 저장되는 DEMO 작업 공간을 사용하려면 **터미널 두 개를 동시에** 실행합니다.

### 1단계. 서버 환경 파일 만들기

VS Code 프로젝트 루트에서 첫 번째 터미널을 열고 실행합니다.

```powershell
cd server
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
```

`server/.env` 파일을 열고 `OPENROUTER_API_KEY`에 새로 발급한 키를 입력합니다. 모델은 기본적으로 deepseek를 사용하도록 설정되어 있습니다(eclass에 있는 api키 사용). `.env`는 개인 PC에만 보관하며 GitHub에 올리지 않습니다.

### 2단계. Node.js 서버 실행 — 첫 번째 터미널

같은 `server` 폴더에서 실행합니다.

```powershell
npm.cmd ci
npm.cmd start
```

서버가 `127.0.0.1:8787`에서 실행됩니다. 이 터미널은 종료하지 말고 켜 둡니다.

브라우저에서 아래 주소를 열어 서버 상태를 확인할 수 있습니다.

```text
http://127.0.0.1:8787/health
```

정상 설정 예시:

```json
{
  "configured": true,
  "provider": "OpenRouter",
  "model": "deepseek/deepseek-v4.1-flash"
}
```

`configured: true`는 API 키 문자열이 서버에 설정되었다는 뜻입니다. 실제 모델 호출·무료 사용량·제공자 상태까지 보장하는 표시는 아니므로 앱에서 AI 요청도 테스트해야 합니다.

### 3단계. Flutter 앱 실행 — 두 번째 터미널

VS Code 오른쪽 아래 터미널 패널에서 `+` 버튼을 눌러 두 번째 터미널을 엽니다. 작업 위치가 프로젝트 루트인지 확인하고 실행합니다.

```powershell
flutter pub get
flutter run -d chrome --dart-define=USE_SERVER=true
```

`USE_SERVER=true`가 빠지면 로컬 모드로 실행되어 실제 AI 서버를 사용하지 않습니다.

### 4단계. 로그인 및 AI 테스트

- 일반 회원은 공용 서버에 가입한 계정으로 로그인합니다.
- DEMO는 로그인 화면의 DEMO 체험 진입을 선택합니다. 서버 모드에서는 서버가 방문자별 DEMO 계정·세션·작업 공간을 발급합니다.
- AI 채팅, 메이트 매칭 분석, 주간 계획 AI 검토, 모집글 생성 등을 테스트합니다.

### 서버 종료

서버를 종료할 때는 첫 번째 터미널을 선택하고 `Ctrl + C`를 누릅니다. Flutter 앱은 두 번째 터미널에서 `q` 또는 `Ctrl + C`로 종료할 수 있습니다.

---

## DEMO 계정 사용

- 로컬 모드의 DEMO는 기기 내부에서 동작하며, 다른 컴퓨터와 데이터가 공유되지 않습니다.
- `USE_SERVER=true`의 서버 모드에서는 DEMO 진입 시 Node 서버가 임시 DEMO 계정과 인증 세션을 발급합니다.
- 서버 모드 DEMO는 공용 시연용 모집글·팀·랭킹 데이터를 조회하고, 개인별 작업 공간에 프로필·참가·병합·QR 시뮬레이션 등 변경 사항을 저장합니다.
- 여러 DEMO 방문자가 동시에 사용해도 DEMO 작업 공간이 계정별로 분리됩니다.
- DEMO 가상 참가 인증은 발표용 시뮬레이션이며 실제 출석·경기 결과 증명이 아닙니다.
- 실제 회원 데이터와 DEMO 작업 공간은 분리됩니다.

자세한 내용: [docs/DEMO_SHARED_WORKSPACE.md](docs/DEMO_SHARED_WORKSPACE.md)

---

## OpenRouter 및 AI 모델 설정

`server/.env.example`을 복사해 `server/.env`를 만들면 기본값이 준비됩니다.

```dotenv
OPENROUTER_API_KEY=여기에_새_API_키_입력
OPENROUTER_BASE_URL=https://openrouter.ai/api/v1
OPENROUTER_MODEL=deepseek/deepseek-v4.1-flash
PORT=8787
BIND_HOST=127.0.0.1
```

- `OPENROUTER_MODEL`: 운동 도우미·메이트 매칭·주간 계획·모집글 생성·모임 병합 검토에 공통으로 사용하는 DeepSeek V4.1 Flash 모델
- 모델을 바꾸려면 OpenRouter가 제공하는 정확한 모델 ID를 입력하고 서버를 재시작합니다.
- 무료 모델의 이용 가능 여부, 제공자 상태와 계정별 요청 제한은 바뀔 수 있습니다. [OpenRouter 모델 목록](https://openrouter.ai/models)과 [사용량](https://openrouter.ai/activity)을 확인하세요.
- API 키는 Node.js 서버에서만 읽습니다. Flutter 코드, `--dart-define`, Git 커밋, README, 스크린샷, 공유 ZIP에 넣지 마세요.

### 기타 선택 설정

| 변수 | 용도 | 필수 여부 |
|---|---|---|
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_FROM` | 비밀번호 재설정 메일 | 이메일 재설정을 쓸 때 필요 |
| `GEOAPIFY_API_KEY` | 주소·장소 검색 | 선택 |
| `DATABASE_PATH` | SQLite DB 절대 경로 변경 | 기본 경로 사용 시 불필요 |
| `BIND_HOST` | 서버 바인딩 주소 | 기본 `127.0.0.1` |
| `PUBLIC_URL` | 배포된 공용 주소 및 Origin 검증 | 외부 배포 시 필요 |
| `WEB_ROOT` | Node 서버가 제공할 Flutter Web 빌드 폴더 | 서버에서 웹도 함께 제공할 때 필요 |
| `OPERATOR_PASSWORD` | 최초 운영자 계정 생성용 비밀번호 | 선택 |

지도 타일은 OpenStreetMap, 날씨 예보는 Open-Meteo를 사용하며 기본 지도·날씨 기능은 별도 API 키 없이 동작합니다. 운동 장소 데이터 출처: 공공데이터포털 「전국공공시설개방정보표준데이터」, © OpenStreetMap contributors (ODbL).

---

## 데이터·환경 설정 보관

다음 파일과 폴더는 개인 환경 설정 또는 데이터이므로 GitHub에 올리지 않습니다.

- `server/.env` 및 기타 `.env` 파일
- `server/data/`와 SQLite 데이터베이스 파일
- `server/.operator-account.json`, `server/.operator-login.txt`
- `node_modules/`, `.dart_tool/`, `build/`, `coverage/`

`.gitignore`에는 위 항목을 제외하도록 설정되어 있습니다. 개인 환경 설정과 데이터베이스 파일은 공유하지 말고 각 개발 PC 또는 안전한 영구 저장소에 별도로 보관하세요. API 키가 외부에 노출되었다면 제공자 콘솔에서 즉시 폐기하고 새 키를 발급해야 합니다.

SQLite를 보존하려면 `server/data/`를 개인 백업으로 안전하게 보관합니다. 데이터베이스 파일은 공개 저장소나 팀 채팅에 공유하지 마세요.

---

## 테스트와 빌드

### Flutter 검사

프로젝트 루트에서 실행합니다.

```powershell
flutter analyze
flutter test
```

### Node.js 서버 테스트

다른 서버 실행 터미널을 종료한 다음 프로젝트 루트에서 실행하거나, 별도 터미널에서 실행합니다.

```powershell
cd server
npm.cmd ci
npm.cmd test
```

테스트는 외부 AI 응답을 모의(mock)하여 검증하는 항목을 포함할 수 있습니다. 실제 OpenRouter 응답은 유효한 API 키를 넣은 상태에서 앱으로 별도 확인해야 합니다.

### Web / Android 빌드

```powershell
flutter build web --release --dart-define=USE_SERVER=true
flutter build apk --debug
```

Android 에뮬레이터의 기본 API 주소는 `10.0.2.2:8787`입니다. 실제 휴대폰 또는 외부 공용 서버는 네트워크에서 접근 가능한 서버 주소와 HTTPS 설정이 필요합니다. `ACCOUNT_BASE_URL` 컴파일 옵션으로 API 주소를 바꿀 수 있습니다.

---

## 자주 발생하는 문제

### `npm`을 실행할 수 없거나 PowerShell 실행 정책 오류가 발생함

Windows PowerShell에서는 `npm` 대신 `npm.cmd`를 사용합니다.

```powershell
npm.cmd -v
npm.cmd ci
npm.cmd start
```

### `OPENROUTER_KEY_REQUIRED` 또는 `/health`의 `configured: false`

- `server/.env` 파일이 실제 `server` 폴더 안에 있는지 확인합니다.
- 변수 이름이 `OPENROUTER_API_KEY`인지 확인합니다. `OPENAI_API_KEY`는 자동으로 사용되지 않습니다.
- API 키 앞뒤 공백·줄바꿈·따옴표 오류를 확인하고 서버를 재시작합니다.

### Flutter에서 AI 대신 로컬 응답이 나옴

다음 명령으로 서버 모드를 켰는지 확인합니다.

```powershell
flutter run -d chrome --dart-define=USE_SERVER=true
```

### `502`, `429`, `503` AI 오류

- `429`: 무료 요청 제한 또는 분당 제한일 수 있습니다.
- `402`: OpenRouter 크레딧 또는 모델 접근 제한을 확인합니다.
- `502`/`503`: 제공자 장애, 모델 응답 형식, API 설정을 서버 터미널과 Network 응답에서 확인합니다.
- 실제 API 키는 오류 로그나 스크린샷에 포함하지 마세요.

### `C:\C:\...` 형태의 Windows 경로 오류

`server/shared-store.mjs`는 `fileURLToPath(new URL(..., import.meta.url))`를 사용해 Windows 경로를 처리해야 합니다. 이 프로젝트의 경로 처리 코드를 이전 버전으로 덮어쓰지 않았는지 확인하세요.

### 포트 8787을 이미 사용 중임

다른 터미널에서 Node 서버가 이미 실행 중인지 확인합니다. 기존 프로세스를 종료하거나 `.env`의 `PORT`를 변경하고 Flutter가 접근하는 주소도 일치시켜야 합니다.

---

## 알려진 제한 사항

- 로컬 모드 데이터는 해당 브라우저/기기에 저장되며 여러 기기 간 자동 공유되지 않습니다.
- 공용 서버 모드에서도 화면이 자동 푸시 갱신되는 것은 아닙니다. 다시 조회하거나 새로고침해야 최신 데이터가 반영됩니다.
- 팀 운영은 외부 배포 없이 PC에서 Node 서버를 로컬 실행하는 방식입니다. 기본 바인딩 `127.0.0.1`은 같은 PC에서만 접속할 수 있습니다. 다른 팀원이 같은 DB를 쓰려면 해당 서버의 LAN 접속 설정과 주소를 공유해야 하며, 각자 별도 서버를 실행하면 DB도 별개입니다. 웹 GPS·카메라는 localhost 또는 HTTPS 환경이 필요합니다.
- SQLite는 단일 서버 인스턴스 운영을 전제로 합니다. 여러 서버 인스턴스가 필요한 서비스로 확장할 경우 PostgreSQL 등 외부 DB를 검토해야 합니다.
- 무료 OpenRouter 모델의 제공자·한도·가용성은 변경될 수 있습니다.
- QR 기록은 앱 내 인증 흐름을 시연하는 기능으로, 실제 경기 결과나 현장 출석을 독립적으로 증명하는 시스템은 아닙니다.
- 운동 환경 점수는 앱 내부 규칙에 따른 참고 정보이며 공식 안전 지수나 의료 조언이 아닙니다.

## 디자인·리소스 출처

| 리소스 | 출처 · 라이선스 | 비고 |
|---|---|---|
| 글꼴 `assets/fonts/AssistSans-*.otf` | [Pretendard 1.3.9](https://github.com/orioncactus/pretendard) © 2021 Kil Hyung-jin · SIL Open Font License 1.1 | 한글 2,350자 + 영문·기호만 남긴 축소본이라 OFL 예약 이름 규정에 따라 이름을 바꿨습니다. 전문: `assets/fonts/Pretendard-OFL.txt`, 설명: `assets/fonts/NOTICE.md` |
| 종목 사진 `assets/sports/*.jpg` | 팀원이 추가한 사진 (재민, `d37e864`) | 홈 배너·종목 선택 카드·캘린더 및 운동 기록 썸네일에 사용하며 다른 서비스의 로고·화면 이미지는 쓰지 않습니다 |
| 지도 타일 · 장소 | © OpenStreetMap contributors (ODbL) | 화면 오른쪽 아래 출처 표시 |
| 공공 체육시설 | 공공데이터포털 「전국공공시설개방정보표준데이터」 | `tool/data/seoul_public_sports.json` |
| 날씨 | [Open-Meteo](https://open-meteo.com/) (CC BY 4.0) | API 키 불필요 |
| 아이콘 | Flutter Material Icons (Apache 2.0) | |

디자인은 스포츠 앱·여행 웹사이트의 **분위기(큰 사진 + 굵은 흰 글씨, 사진 카드)**만 참고했으며, 다른 서비스의 이미지·로고·화면 구성을 그대로 복사하지 않았습니다.

## 참고 문서

- [공용 서버 실행·계정 데이터](docs/SHARED_SERVER.md)
- [공용 DEMO 작업 공간](docs/DEMO_SHARED_WORKSPACE.md)
- [OpenRouter 설정](docs/OPENROUTER_SETUP.md)
- [모임 병합](docs/GROUP_MERGE.md)
- [날씨 및 운동 계획 복원](docs/FEATURES_RESTORED.md)
- [서버 전용 README](server/README.md)
