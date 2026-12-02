# 운동 Assist 공용 서버 · OpenRouter 연결

Flutter → Node.js 공용 서버 → OpenRouter Chat Completions API → Baidu ERNIE 5.5 Flash Preview 순서로 AI를 호출합니다. 회원 인증, SQLite, 모집글·랭킹·장소 검색·메일 기능은 기존 서버 로직을 유지하며 AI 제공업체 요청 부분만 OpenRouter 호환 형식으로 처리합니다.

기본 모델은 `baidu/ernie-5.5-flash-preview:free`입니다. `nvidia/nemotron-3.5-super-vl:free`를 사용할 경우 서버가 자동으로 `reasoning_effort=none`을 지정해, 추론 토큰이 짧은 응답 한도를 모두 소모해 빈 최종 답변을 만드는 상황을 줄입니다. 채팅, 모집글 생성, 모임 병합 검토는 각 환경변수로 별도 모델을 지정할 수 있으며 미설정 시 `OPENROUTER_MODEL`을 사용합니다. API 키는 Node 서버 환경변수에서만 읽습니다.

## 설정과 실행

Node.js 24 이상이 필요합니다. 최초 실행 전 Nodemailer 의존성을 설치합니다.

```powershell
cd server
Copy-Item .env.example .env  # .env가 없을 때만 실행
# server/.env에서 OPENROUTER_API_KEY에 OpenRouter 키 입력
npm.cmd ci
npm.cmd start
```

`server/.env`의 기본 AI 설정:

```dotenv
OPENROUTER_API_KEY=sk-or-v1-...
OPENROUTER_BASE_URL=https://openrouter.ai/api/v1
OPENROUTER_MODEL=baidu/ernie-5.5-flash-preview:free
OPENROUTER_RECRUITMENT_MODEL=baidu/ernie-5.5-flash-preview:free
OPENROUTER_MERGE_MODEL=baidu/ernie-5.5-flash-preview:free
PORT=8787
```

`OPENROUTER_API_KEY`는 실제 발급받은 키로 교체합니다. 이 키를 Flutter 소스, `--dart-define`, GitHub, ZIP, 채팅/스크린샷에 넣지 마세요. `.env`는 Git 및 공유 ZIP에서 제외됩니다. 기존 `.env`에 `OPENAI_API_KEY`만 있었다면 해당 값은 자동 사용되지 않으므로 `OPENROUTER_API_KEY`로 옮겨 적어야 합니다.

서버 상태 확인:

```text
http://127.0.0.1:8787/health
```

응답의 `configured: true`, `provider: OpenRouter`, `model: baidu/ernie-5.5-flash-preview:free`를 확인합니다. `configured`는 키 문자열이 설정됐다는 의미이며, 실제 인증·모델 접근·무료 한도까지 검증한 것은 아닙니다.

## Flutter 실행

두 번째 터미널에서 프로젝트 루트로 돌아가 실행합니다.

```powershell
cd ..
flutter pub get
flutter run -d chrome --dart-define=USE_SERVER=true
```

로컬 모드(`USE_SERVER` 미설정)는 기존처럼 로컬 규칙 기반 AI를 사용합니다. 실제 AI를 사용하려면 서버를 실행하고 `USE_SERVER=true`로 실행하며, 공용 서버 모드에서는 일반 회원 계정으로 로그인해야 합니다.

## AI 요청 경로

- `/api/chat`: 운동 도우미, 메이트 매칭 설명, AI 주간 계획 설명에서 사용. 시스템 프롬프트는 서버가 추가하고 최근 대화만 전송합니다.
- `/api/recruitment/generate`: 모집글 제목·본문·조건을 JSON Schema 응답으로 생성합니다.
- `/api/group-merge/review`: 모임 병합 조건을 JSON Schema 응답으로 검토합니다. 단순 규칙으로 처리 가능한 입력은 모델 호출을 생략합니다.

모든 AI 호출은 `POST https://openrouter.ai/api/v1/chat/completions`로 전달합니다. 구조화 응답이 필요한 모집글/병합 검토에는 `response_format.type=json_schema`를 사용합니다. OpenRouter가 제공하는 OpenAI 호환 Chat Completions 요청/응답 형식을 기준으로 구현했습니다.

## 운영 안전장치

- 최대 45초 타임아웃, 분당 20회/동시 2회 제한, 입력 길이 제한을 유지합니다.
- API 키 또는 공급자 원문 오류는 Flutter 클라이언트에 반환하지 않습니다. 429는 요청 제한, 401/402/403은 키·권한·크레딧 설정 오류로 처리합니다.
- 서버는 채팅 대화를 DB에 저장하지 않습니다. 앱 대화는 메모리에만 있으며 로그아웃 시 제거됩니다.
- 최근 대화와 사용자가 직접 입력한 요청만 모델에 보냅니다. 회원 프로필·이메일·캘린더를 자동 첨부하지 않습니다.
- OpenRouter의 무료 모델은 제공업체 및 계정별 요청 제한이 적용될 수 있습니다. 사용 가능 여부와 한도는 [모델 페이지](https://openrouter.ai/baidu/ernie-5.5-flash-preview%3Afree) 및 [OpenRouter 사용량 대시보드](https://openrouter.ai/activity)를 확인하세요.
- 기본 바인딩은 `127.0.0.1`입니다. 팀 공용 운영 시 `BIND_HOST`, `PUBLIC_URL`, `WEB_ROOT`, 영구 `DATABASE_PATH`를 설정하고 HTTPS를 제공해야 합니다. SQLite는 단일 서버 인스턴스로 시작합니다.

## 기타 서버 기능

이 전환은 AI 제공업체 요청부에만 적용했습니다. 공용 계정·세션·SQLite 저장, 비밀번호 재설정 SMTP, 운영자 인증, Geoapify 장소 검색, QR/랭킹 검증 경로는 OpenRouter와 독립적으로 기존 동작을 유지합니다.

이메일 비밀번호 재설정은 `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_FROM`을 별도로 설정합니다. 주소 검색은 `GEOAPIFY_API_KEY`를 사용하며 AI 키와 무관합니다.

## 검증

```powershell
npm test
```

테스트는 OpenRouter 응답을 대역(mock)으로 검증하며 실제 API 키나 토큰을 사용하지 않습니다. 실제 모델 연결은 유효한 키를 설정한 뒤 앱에서 AI 요청을 보내 별도로 확인해야 합니다.
