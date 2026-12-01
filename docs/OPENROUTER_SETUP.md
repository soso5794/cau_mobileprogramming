# OpenRouter AI 설정

## 사용할 모델

기본 모델: `baidu/ernie-5.5-flash-preview:free`

OpenRouter의 OpenAI 호환 Chat Completions API를 사용합니다. 현재 구현된 실제 AI 호출은 다음 경로에서 처리합니다.

- 운동 도우미, 메이트 매칭 설명, AI 주간 계획 설명: `POST /api/chat`
- 모집글 생성: `POST /api/recruitment/generate` (JSON Schema 응답)
- 모임 병합 조건 분석: `POST /api/group-merge/review` (JSON Schema 응답)

Flutter는 기존 Node 서버 API를 계속 호출하며, OpenRouter 키나 외부 모델 URL을 직접 알지 못합니다.

## 서버 설정

1. [OpenRouter 키 페이지](https://openrouter.ai/settings/keys)에서 API 키를 발급합니다.
2. `server/.env.example`을 복사해 `server/.env`를 만듭니다. 기존 `.env`가 있으면 덮어쓰지 않습니다.
3. `OPENROUTER_API_KEY`에 새 키를 입력합니다.
4. 기본 모델 값이 다음과 같은지 확인합니다.

```dotenv
OPENROUTER_API_KEY=sk-or-v1-...
OPENROUTER_BASE_URL=https://openrouter.ai/api/v1
OPENROUTER_MODEL=baidu/ernie-5.5-flash-preview:free
OPENROUTER_RECRUITMENT_MODEL=baidu/ernie-5.5-flash-preview:free
OPENROUTER_MERGE_MODEL=baidu/ernie-5.5-flash-preview:free
```

모델별 환경변수를 비우면 `OPENROUTER_MODEL`을 공통으로 사용합니다. `OPENAI_API_KEY`는 읽지 않습니다.

## 실행

서버 터미널:

```powershell
cd server
npm.cmd ci
npm.cmd start
```

두 번째 터미널, 프로젝트 루트:

```powershell
flutter pub get
flutter run -d chrome --dart-define=USE_SERVER=true
```

공용 서버 모드는 실제 서버 회원 인증이 필요합니다. `DEMO` 로컬 계정은 로컬 시연 동작을 유지합니다.

서버 상태 확인: `http://127.0.0.1:8787/health`

`configured: true`, `provider: OpenRouter`, `model: baidu/ernie-5.5-flash-preview:free`인지 확인합니다. 이는 키의 존재 여부만 알려주므로 실제 요청 성공은 앱에서 각 AI 기능을 실행해 확인해야 합니다.

## 보안 및 한도

- 실제 키는 `server/.env`에만 저장합니다. Flutter, `--dart-define`, GitHub, ZIP, 스크린샷에 넣지 않습니다.
- 이전에 대화나 스크린샷으로 노출된 키는 폐기하고 새 키를 발급합니다.
- OpenRouter 무료 모델은 요청 제한이 있습니다. 429 응답이면 잠시 기다리거나 OpenRouter 대시보드에서 사용량을 확인합니다.
- API 키, 모델 내부 원문 오류는 앱에 노출하지 않습니다.
- 이 전환은 AI 제공업체 호출부만 변경했습니다. SQLite, 회원 인증/세션, QR XP 검증, SMTP, Geoapify, 관리자 및 모집글/랭킹 저장 로직은 별도 변경하지 않았습니다.
