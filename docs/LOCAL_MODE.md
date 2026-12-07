# 로컬 실행 모드

이 배포본은 서버 모드를 사용하지 않습니다. 회원, 모집글, 팀, 일정, 티어와 운동 기록은 기기 로컬 저장소에 기록됩니다.

## 실제 AI 포함 실행

1. `ai_keys.example.json`을 복사해 `ai_keys.json`을 만듭니다.
2. `OPENROUTER_API_KEY`에 수업용 키를 입력합니다.
3. 프로젝트 루트에서 실행합니다.

```powershell
flutter pub get
flutter run -d chrome --dart-define-from-file=ai_keys.json
```

Android APK 배포:

```powershell
flutter build apk --release --dart-define-from-file=ai_keys.json
```

키가 없거나 AI 요청에 실패하면 앱은 오류 이유를 보여주고 기존 규칙 기반 결과를 제공합니다.

## 데이터 범위

로컬 데이터는 각 기기/브라우저에 저장되며 다른 사람의 기기와 자동으로 공유되지 않습니다.
