# 운동 Assist

> **AI:** The app runs in local-data mode and calls OpenRouter directly from Flutter. Configure `ai_keys.json` and build with `--dart-define-from-file=ai_keys.json`. Default model: `deepseek/deepseek-v4.1-flash`.

운동 Assist는 운동 메이트 탐색, 종목별 모집·참가, 모임 병합, QR 운동 인증, 개인 티어, 운동 일정·날씨 분석과 AI 운동 도우미를 제공하는 Flutter 앱입니다.

> **중요:** 이 배포본은 서버 모드를 사용하지 않습니다. 회원·일정·팀·모집글 데이터는 각 기기에 저장하고, 실제 AI 요청만 Flutter에서 OpenRouter로 직접 보냅니다. 앱 실행에 Node.js 서버는 필요하지 않습니다.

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

`feature/tournament-calendar_sangmin`에서 대회·팀·경기 결과 확정과 개인 캘린더를 구현했습니다. 각 PC·브라우저가 독립적으로 저장합니다. 이찬의 러닝 기록 브랜치도 통합했습니다. **2026-12-04 main에 통합했습니다.**

[구현 범위·저장 정책·시연 순서·검증](docs/DEVICE_LEAGUE_CALENDAR.md)

## 랭킹·팀 메뉴와 팀 관리

하단 메뉴의 **랭킹**을 **랭킹·팀**으로 통합했습니다. 랭킹 화면 상단의 `랭킹` / `팀` 전환 버튼으로 종목별 개인·팀 랭킹과 팀 관리 화면을 이동할 수 있습니다. 팀 화면에서는 팀 생성, 종목·지역별 팀 찾기, 가입 신청·취소, 팀장 승인·거절, 내 팀 상세, 팀 정보 수정, 팀원 탈퇴·내보내기, 팀 해산, 기존 대회·경기 관리 기능을 제공합니다. `팀 만들기`·`대회 만들기` 옆의 `팀 관리`에는 `내 팀`, `받은 신청`, `내 신청`을 모았습니다.

대회 생성 시 `랭킹전` / `일반 대회`를 선택합니다. 일반 대회는 대회 내부 순위만 제공하며 공식 랭킹에 반영하지 않습니다. 랭킹전은 대회 주최자 또는 각 팀장이 경기 결과를 제출하고 주최자가 대회를 종료한 뒤, 운영자 1명이 대회 전체 결과를 한 번에 최종 승인하면 공식 종목별 랭킹에 반영됩니다. 경기별 별도 운영자 확정 단계는 없습니다. 거절된 대회는 주최자가 재심사를 요청할 수 있으며, 공인 이력을 저장합니다. 현재 랭킹전은 농구·축구에 한정됩니다.

팀과 대회 데이터는 기존 `LocalLeague` 저장소를 재사용합니다. 현재 이 배포본은 팀·대회·경기 데이터를 기기별로 저장하며 다른 기기·브라우저와 자동 동기화하지 않습니다. 과거 서버 모드 구현은 유지보수 참고용이며 이 배포본의 실행 경로에서는 사용하지 않습니다.

## 12/02 팀 통합 · main 반영

`feature/calendar-team-integration_sangmin`은 로컬 모드·지도, OpenRouter AI·DEMO, 알림·작성자 삭제, 랭킹 레이아웃, 이메일 인증을 통합한 브랜치입니다. **2026-12-02 main에 통합했습니다.** 통합 대상은 `21a6c9d`이며 이메일·닉네임 중복 확인, 개인 캘린더 자동 등록, 이찬의 최신 종목별 순위·공동 순위 규칙까지 포함합니다.

- 모집글 작성·참가 → 내정보의 캘린더에 자동 등록.
- 병합 요청 중에는 기존 일정 유지 → 전원 동의 완료 시 참가자별 병합 일정 1개로 교체.
- 참가 취소·모집글 삭제 시 연결 일정만 제거. 직접 만든 일정·QR 인증 기록 보존.
- 겹치는 일정 안내, 모집 상세로 이동, 앱 재시작·공용 서버 다른 기기 로그인 후 복원.
- 현재 배포본은 로컬 데이터 모드에서 실행하며, AI만 OpenRouter로 직접 호출합니다.

[팀원별 변경·전체 브랜치 점검·캘린더 동작·검증 및 남은 과제](docs/TEAM_CALENDAR_INTEGRATION.md)

## 목차

1. [주요 기능](#주요-기능)
2. [프로젝트 구성](#프로젝트-구성)
3. [필요한 개발 환경](#필요한-개발-환경)
4. [처음 실행하기: 로컬 모드](#처음-실행하기-로컬-모드)
5. [DEMO 계정 사용](#demo-계정-사용)
6. [OpenRouter 및 AI 모델 설정](#openrouter-및-ai-모델-설정)
7. [데이터·환경 설정 보관](#데이터환경-설정-보관)
8. [테스트와 빌드](#테스트와-빌드)
9. [자주 발생하는 문제](#자주-발생하는-문제)
10. [알려진 제한 사항](#알려진-제한-사항)
11. [디자인·리소스 출처](#디자인리소스-출처)

---

## 주요 기능

### 계정과 프로필
- 이메일 기반 회원가입·로그인 및 로그인 세션 유지
- 회원가입 이메일·닉네임 중복 확인과 입력칸별 안내
- 운동 종목별 프로필·설문·운동 목표 관리
- 프로필 수정과 개인 운동 일정 관리
- 로컬 DEMO 프로필과 시연용 샘플 데이터

### 운동 메이트 매칭
- 실제 회원의 공개 운동 프로필을 대상으로 매칭 후보 계산
- 모집글이 아니라 **개인 회원**을 추천 대상으로 사용
- 종목, 실력, 지역, 가능 시간, 운동 목적, 포지션 또는 러닝 페이스 등을 비교
- OpenRouter 키가 포함된 빌드에서는 DeepSeek AI가 상위 후보의 소개, 공통점, 함께할 운동을 설명
- 이메일과 계정 ID는 AI 분석 프롬프트에 포함하지 않음

### 커뮤니티와 모임 병합
- 농구·러닝·축구 등 종목별 모집글 작성 및 참가·취소
- 모집 장소·시간·인원·운동 조건 표시
- 병합 허용 모집글의 조건 비교와 병합 요청·응답
- 병합 제안 및 검토 과정에서 OpenRouter AI 보조 분석 사용 가능
- 로컬 DEMO 작업 공간에서는 시연용 가상 상대 동의를 활용해 병합 흐름 체험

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
- DeepSeek AI가 실제 예보로 만든 계획 후보를 검토하고 설명

### AI 기능
- AI 운동 도우미 채팅
- AI 메이트 매칭 분석
- AI 주간 운동 계획 검토·설명
- AI 모집글 초안 생성
- AI 모임 병합 조건 검토
- 앱 빌드에 포함된 키로 OpenRouter DeepSeek 모델 직접 호출

---

## 프로젝트 구성

`server/` 폴더는 이전 서버 모드의 참고용 소스이며 현재 배포본 실행에는 사용하지 않습니다.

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
│  ├─ members/              # 로컬 회원·프로필·팀·설정
│  ├─ ranking/              # 랭킹
│  ├─ screens/              # 주요 화면
│  ├─ shared/               # 로컬 저장소·앱 모드
│  └─ weather/              # 실시간 날씨·예보
├─ server/                  # 이전 서버 모드의 소스(현재 앱 실행 경로에서는 사용하지 않음)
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
| Git | 소스 코드 버전 관리 시 선택 사항 |
| 브라우저 | Chrome 권장 |

설치 여부 확인:

```powershell
flutter --version
dart --version
git --version
```


---

## 처음 실행하기: 로컬 데이터 + 실제 AI

이 배포본은 항상 로컬 데이터 모드로 실행합니다. Node.js 서버 실행이나 공용 서버 계정이 필요하지 않습니다. AI는 Flutter 앱이 OpenRouter API를 직접 호출합니다.

### 1단계. 개발 도구 설치

- Flutter 3.44 이상 / Dart 3.12 이상
- Android APK를 만들 경우 Android SDK가 포함된 Android Studio

### 2단계. API 키 파일 만들기

프로젝트 루트에서 아래 명령을 실행합니다.

```powershell
Copy-Item ai_keys.example.json ai_keys.json
notepad ai_keys.json
```

`ai_keys.json`을 열어 `OPENROUTER_API_KEY`에 담당자가 발급한 수업용 OpenRouter 키를 입력합니다. `ai_keys.json`은 `.gitignore`에 등록되어 GitHub에 올라가지 않습니다.

```json
{
  "OPENROUTER_API_KEY": "여기에_수업용_OpenRouter_API_키_입력"
}
```

### 3단계. Chrome에서 실행

```powershell
flutter pub get
flutter run -d chrome --dart-define-from-file=ai_keys.json
```

앱 데이터는 현재 브라우저 로컬 저장소에 보관되고, AI 기능은 DeepSeek V4.1 Flash를 직접 호출합니다. Node.js 서버를 별도로 켜지 않습니다.

키 없이 실행하면 앱은 열리지만 AI 기능은 규칙 기반 대체 응답을 사용합니다.

### 4단계. 학생에게 배포할 Android APK 만들기

담당자가 수업용 키를 `ai_keys.json`에 입력한 뒤 프로젝트 루트에서 실행합니다.

```powershell
flutter build apk --release --dart-define-from-file=ai_keys.json
```

또는 `scripts/build_android_ai.ps1`을 실행해도 됩니다. 생성된 APK는 다음 경로에 있습니다.

```text
build/app/outputs/flutter-apk/app-release.apk
```

이 APK를 학생 30명에게 배포하면 설치 후 별도의 서버 실행이나 API 키 입력 없이 AI 기능을 사용할 수 있습니다. 단, 30명이 같은 키를 사용하므로 요청 비용과 일일 한도는 모두 공유합니다.

### 5단계. 키 없이 규칙 기반으로만 실행하기

```powershell
flutter run -d chrome
```

이 경우 회원·모집글·팀·일정 등 로컬 기능은 계속 사용할 수 있고 AI 기능은 규칙 기반 결과로 대체됩니다.

---

## DEMO 계정 사용

- DEMO는 이 기기 안에서 제공되는 시연용 프로필과 더미 회원·모집글·팀 데이터를 사용합니다.
- DEMO 데이터는 실제 회원 데이터와 분리되며 다른 기기와 자동 공유되지 않습니다.
- DEMO 가상 참가 인증은 발표용 시뮬레이션이며 실제 출석·경기 결과 증명이 아닙니다.
- AI 키가 포함된 앱 빌드에서는 일반 로컬 계정과 DEMO 계정 모두 동일한 DeepSeek AI 게이트웨이를 사용합니다.

자세한 화면·데이터 설명: [docs/DEMO_SHARED_WORKSPACE.md](docs/DEMO_SHARED_WORKSPACE.md)

---

## OpenRouter 및 AI 모델 설정

이 앱은 다음 DeepSeek 모델을 기본으로 사용합니다.

```text
Provider: OpenRouter
Base URL: https://openrouter.ai/api/v1
Model: deepseek/deepseek-v4.1-flash
```

- 채팅, 메이트 매칭, 주간 계획 설명, 모집글 생성, 모임 병합 검토와 사진 분석에서 같은 모델 ID를 사용합니다.
- API 키는 빌드 시 `--dart-define-from-file=ai_keys.json`으로 Flutter에 전달됩니다. `ai_keys.json`은 저장소에 커밋하지 않습니다.
- 앱 바이너리 안에 포함된 키는 완전히 숨길 수 없습니다. APK나 웹 빌드를 받은 사용자가 키를 추출할 수 있으므로, 배포용 키는 사용량 한도와 모니터링을 설정하고 담당자가 관리해야 합니다.
- 수업용 키는 하루 $10 한도를 30명이 공유합니다. 한도에 도달하면 그날 AI 요청은 중단되고 앱은 규칙 기반 결과로 대체합니다.
- 가격과 모델 제공 상태는 바뀔 수 있으므로 [OpenRouter DeepSeek 모델 페이지](https://openrouter.ai/deepseek/deepseek-v4.1-flash)와 [사용량 페이지](https://openrouter.ai/activity)를 확인하세요.

지도 타일은 OpenStreetMap, 날씨 예보는 Open-Meteo를 사용하며 기본 지도·날씨 기능은 별도 API 키 없이 동작합니다. 운동 장소 데이터 출처: 공공데이터포털 「전국공공시설개방정보표준데이터」, © OpenStreetMap contributors (ODbL).

---

## 데이터·환경 설정 보관

다음 파일과 폴더는 개인 환경 설정 또는 데이터이므로 GitHub에 올리지 않습니다.

- `ai_keys.json` 및 기타 실제 API 키 파일
- `.env` 파일과 개인 환경 설정
- 이전 서버 모드의 `server/data/` 및 운영자 계정 파일(이 배포본에서는 사용하지 않음)
- `node_modules/`, `.dart_tool/`, `build/`, `coverage/`

`.gitignore`에는 위 항목을 제외하도록 설정되어 있습니다. `ai_keys.json`은 개인 PC에서만 보관하고 GitHub에 올리지 마세요. API 키가 외부에 노출되었다면 제공자 콘솔에서 즉시 폐기하고 새 키를 발급해야 합니다.

---

## 테스트와 빌드

### Flutter 검사

프로젝트 루트에서 실행합니다.

```powershell
flutter analyze
flutter test
```

### AI 연결 확인

유효한 키를 넣은 `ai_keys.json`으로 앱을 실행한 뒤 AI 채팅 또는 메이트 분석을 요청합니다. 실제 요청은 수업용 키의 일일 한도를 사용하므로 반복 테스트를 최소화하세요. 네트워크 오류·한도 초과 시 각 기능은 오류 원인을 표시하고 규칙 기반 결과를 유지합니다.

### Web / Android 빌드

```powershell
flutter build web --release --dart-define-from-file=ai_keys.json
flutter build apk --release --dart-define-from-file=ai_keys.json
```

APK는 `build/app/outputs/flutter-apk/app-release.apk`에 생성됩니다. 앱 데이터는 기기별로 저장되며, AI는 앱에 빌드 시 포함한 OpenRouter 키로 직접 호출합니다.

---

## 자주 발생하는 문제

### AI가 규칙 기반 응답만 반환함

- `ai_keys.json` 파일이 프로젝트 루트에 있는지 확인합니다.
- `OPENROUTER_API_KEY` 값이 올바른지 확인합니다.
- `--dart-define-from-file=ai_keys.json` 옵션으로 실행/빌드했는지 확인합니다.
- 키가 변경되었다면 Flutter 앱을 다시 빌드해야 합니다.

### Flutter에서 AI 대신 로컬 응답이 나옴

앱을 키 파일과 함께 빌드했는지 확인합니다.

```powershell
flutter run -d chrome --dart-define-from-file=ai_keys.json
```

### `502`, `429`, `503` AI 오류

- `429`: 수업용 키의 일일 사용 한도 또는 제공자의 분당 제한일 수 있습니다.
- `402`: OpenRouter 크레딧 또는 모델 접근 제한을 확인합니다.
- `502`/`503`: OpenRouter 또는 DeepSeek 제공자 장애일 수 있습니다. Chrome 개발자 도구 Network의 응답 메시지를 확인합니다.
- 실제 API 키는 오류 로그나 스크린샷에 포함하지 마세요.

---

## 알려진 제한 사항

- 로컬 모드 데이터는 해당 브라우저/기기에 저장되며 여러 기기 간 자동 공유되지 않습니다.
- 로컬 데이터는 같은 기기·브라우저 안에서만 유지되고 다른 학생의 기기와 자동 동기화되지 않습니다.
- AI 키는 앱 바이너리에 포함되며 완전히 숨길 수 없습니다. 수업용 키의 사용량은 해당 키를 포함한 학생들이 공유합니다.
- 웹 GPS·카메라는 localhost 또는 HTTPS 환경이 필요합니다.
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

- [로컬 실행 모드](docs/LOCAL_MODE.md)
- [OpenRouter 설정](docs/OPENROUTER_SETUP.md)
- [DEMO 데이터](docs/DEMO_SHARED_WORKSPACE.md)
- [모임 병합](docs/GROUP_MERGE.md)
- [날씨 및 운동 계획 복원](docs/FEATURES_RESTORED.md)
- [서버 전용 README](server/README.md)
