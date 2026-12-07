# AI 기능

이 배포본은 Flutter에서 OpenRouter Chat Completions API를 직접 호출합니다. Node.js 서버는 실행하지 않습니다.

## 기본 모델

- Provider: OpenRouter
- Model: `deepseek/deepseek-v4.1-flash`
- Base URL: `https://openrouter.ai/api/v1`
- Key injection: `--dart-define-from-file=ai_keys.json`

## 기능별 처리

- AI 채팅: OpenRouter 호출 실패 시 오프라인 운동 코치 팁을 표시합니다.
- AI 메이트 매칭: 실제 회원의 공개 운동 프로필을 분석합니다. AI 오류 시 원인을 표시하고 앱의 기본 적합도 점수는 유지합니다.
- AI 주간 계획: 앱이 실제 예보와 일정 충돌을 검사해 후보를 만들고, AI는 후보를 설명합니다. 실패하면 규칙 기반 후보 일정을 유지합니다.
- AI 모집글 생성: AI 실패 또는 키 미포함 시 입력 내용을 바탕으로 템플릿 초안을 제공합니다.
- 모임 병합: AI 실패 시 규칙 기반 조건 충돌 검토 결과를 표시합니다.
- 사진 분석: 키가 없거나 요청이 실패하면 수동 입력을 이어갈 수 있도록 오류를 표시합니다.

## 키 설정

프로젝트 루트에 `ai_keys.json`을 만들고 `OPENROUTER_API_KEY`를 입력합니다. 이 파일은 `.gitignore`에 포함되어 있으므로 Git에 커밋하지 않습니다. APK 또는 Web 빌드에 키가 포함되면 추출할 수 있습니다. 수업용 키를 사용하는 모든 설치본은 같은 일일 사용 한도를 공유합니다.

## 오류 처리

- 400: 요청 또는 파라미터 형식 확인
- 401/403: API 키·권한 확인
- 402: 크레딧·일일 한도 확인
- 404: 모델 ID 확인
- 408/504: 요청 시간 초과
- 413: 입력 크기 축소
- 429: 속도 또는 사용 한도 초과
- 5xx: OpenRouter 또는 모델 제공자 장애

AI가 실패해도 각 화면의 규칙 기반 기능은 계속 사용할 수 있습니다.
