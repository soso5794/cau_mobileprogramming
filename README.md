# 운동 Assist · 팀 통합 앱

> **이 브랜치의 추가 변경:** `feature/signup-email-verification_sangmin`은 main `40504a3` 기반으로 회원가입 이메일 인증을 추가합니다. 신규 가입·로컬 계정 이전에 메일 인증번호를 요구하며 기존 서버 회원은 내정보에서 인증할 수 있습니다. 이 추가 기능은 아직 main에 병합하지 않았습니다. 아래 main 병합 이력은 기존 통합 기능의 이력입니다. [설정·사용·검증 안내](docs/EMAIL_VERIFICATION.md)

**2026-11-30 기준: main 병합 완료. 팀원이 사용할 최신 기준은 [main](https://github.com/soso5794/cau_mobileprogramming/tree/main)입니다.**

- `feature/integration-fixes_sangmin`의 공용 계정·마이페이지·지도·QR 수정은 [PR #2](https://github.com/soso5794/cau_mobileprogramming/pull/2)로 먼저 main에 반영했습니다(병합 커밋 `5dfefba`).
- 이후 `feature/group-merge_jaemin`의 모임 병합 기능을 `feature/group-integration_sangmin`에서 충돌 해결 및 공용 서버 연동 후 main에 반영했습니다([병합 커밋 0581af1](https://github.com/soso5794/cau_mobileprogramming/commit/0581af1433f8f44185eed66ae3b2d1654948bad2)).
- 이 README는 위 통합 완료 상태를 설명합니다. GitHub 병합은 외부 서버 배포나 실행 중인 앱·서버의 자동 갱신을 의미하지 않습니다.

- [11/30 모임 병합·공용 서버 통합 및 검증](docs/GROUP_MERGE.md)
- [11/29 기반 수정 기록](docs/INTEGRATION_FIXES.md)
- [공용 서버 실행·기존 계정 이전·팀원 접속](docs/SHARED_SERVER.md)
- [비밀번호 재설정](docs/PASSWORD_RESET.md) / [운영자 계정](docs/OPERATOR_ACCOUNT.md)

## 실행

Flutter 3.47.4 / Dart 3.13.3 / Node 24에서 검증합니다. 저장소 루트의 `lib/main.dart`를 실행하세요.

```sh
flutter pub get
cd server
npm ci
# .env가 없을 때만 생성하고 필요한 SMTP 설정을 입력
cp -n .env.example .env
# 운영자 파일이 없다면 최초 한 번만 생성
npm run create-operator
npm start
```

다른 터미널에서 저장소 루트:

```sh
bash tool/run_web.sh
# 평소 사용하는 브라우저에서 http://localhost:7363 열기
```

일반 회원은 같은 서버를 사용하는 다른 기기에서도 로그인할 수 있습니다. 이전 로컬 계정은 **기존 브라우저·주소에서 로그인 화면의 ‘기존 기기 계정 공용 서버로 이전’**을 한 번 실행하세요. DEMO는 기기 내 시연용입니다.

팀원에게 `localhost`를 전달하면 각자의 PC를 가리킵니다. 공용 웹/API 배포는 [공용 서버 안내](docs/SHARED_SERVER.md)를 따르세요. release 웹은 같은 주소의 API를 사용하고, Android 실기기는 `--dart-define=ACCOUNT_BASE_URL=https://팀서버주소`가 필요합니다.

## 현재 기능

- **계정**: 서버 회원가입/로그인, 로그인 유지, 로그아웃, 로컬 계정 이전. 비밀번호는 서버에서 scrypt 해시로 보관.
- **내정보**: 공통·종목별 설문, 프로필 수정, 캘린더, 일정 CRUD·완료, 알림 선호 설정. 작은 화면·글자 200%에서 넘침 수정.
- **커뮤니티**: 관심 종목별 모집, 회원 모집글 서버 공유, 지도 위치 지정, 참가/취소·정원 검사. OpenAI 키가 있으면 모집글 초안 생성.
- **모임 병합**: 2~3개 모임 후보 추천, 조건 제안·수정·동의·거절, 모든 참가자 동의 후 공용 DB에서 병합 확정. 인원/조건 변경 및 경합 요청 만료, 중복 승인 방지. AI는 조건 분석·절충안 제안만 담당하며 실제 확정은 사용자 동의와 서버 검증으로 처리.
- **지도**: OSM 지도, 운동 장소/모집 핀, GPS, 좌표별 날씨 지수, 장소 저장, Geoapify 주소 검색, 오류/재시도. 저장 장소명은 회원 프로필에 보관.
- **랭킹·QR**: 종목별 운영자 관리 랭킹, QR 발급·참가 확인·개인 XP/캘린더 반영. 일반 회원은 서버 발급 기록과 QR을 대조하며 중복 적립을 차단.
- **매칭**: 공개 운동 프로필·지역·시간대·실력 등을 이용한 규칙 기반 추천. LLM 에이전트 간 대화 방식은 아님.
- **운영자**: 서버의 회원·일정·랭킹·모집글 관리. 다른 기기는 새로고침 후 반영.

## 외부 설정과 남은 범위

- 기존 SMTP 설정을 재사용할 수 있습니다. 비밀번호 재설정은 이메일 코드 검증 후 서버 계정 비밀번호를 변경합니다. 이 브랜치에서는 같은 SMTP 설정으로 회원가입/내정보 이메일 인증도 지원하며, 재설정용 인증번호와는 별도로 검증합니다.
- OSM 지도 타일과 Open-Meteo 날씨는 키 없이 이용합니다. 주소 검색은 서버 `GEOAPIFY_API_KEY`, AI 답변/모집 초안/병합 조건 분석은 `OPENAI_API_KEY`가 필요합니다. 키를 앱이나 Git에 넣지 않습니다.
- 웹 GPS·카메라는 localhost 또는 HTTPS 환경이 필요합니다. 장소 이름 저장과 지도 이미지 오프라인 다운로드는 서로 다른 기능입니다.
- 참가/취소·정원 검사·모임 병합 협의는 구현했습니다. 병합 확정 일정의 캘린더 자동 등록, 실제 메이트 초대, 시설 예약/빈 코트 확인, 실시간 푸시는 남은 작업입니다. QR은 참가자의 입력 결과를 공유하는 프로토타입이며 실제 경기 결과 증명이 아닙니다.
- 주간 계획/기존 분석의 예시 날씨와 규칙 기반 계획은 실시간 날씨 화면과 구분됩니다.

## 검증

11/30 통합본 검증: **Flutter 정적 분석 문제 없음, Flutter 테스트 179개·서버 테스트 54개 통과, 웹 release·Android debug APK 빌드 성공**. 실제 OpenAI 응답·메일 수신·여러 실기기 UI는 별도 확인 대상이며, Android의 기존 Kotlin/Java 관련 경고는 남아 있습니다.

```sh
flutter analyze
flutter test
npm test --prefix server
flutter build web --release
flutter build apk --debug
```

## 과제 제출 이력

이전 HTTP 과제의 설명은 [HTTP_ASSIGNMENT](docs/HTTP_ASSIGNMENT.md), [HTTP_VALIDATION](docs/HTTP_VALIDATION.md)에 보관했습니다. 제출 대상은 그룹 GitHub 저장소이며 `lib/`, `pubspec.yaml`이 포함됩니다. 현재 별도 이미지/폰트 asset은 사용하지 않습니다. 저장소는 과제 요구에 따라 2026년 12월 25일까지 공개 상태로 유지합니다. 현재 팀 공유·제출 코드 기준은 main입니다. 과제별 설명은 해당 제출 이력 문서를 참고하세요.
