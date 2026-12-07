# OpenRouter 직접 연결 설정

현재 배포본은 로컬 데이터 모드이며 Flutter에서 OpenRouter를 직접 호출합니다. Node.js 서버를 실행할 필요가 없습니다. 기본 AI 모델은 `deepseek/deepseek-v4.1-flash`입니다.

## 1. 키 파일 생성

프로젝트 루트에서 실행합니다.

```powershell
Copy-Item ai_keys.example.json ai_keys.json
notepad ai_keys.json
```

파일 내용:

```json
{
  "OPENROUTER_API_KEY": "여기에_수업용_API_키"
}
```

## 2. Chrome 개발 실행

```powershell
flutter pub get
flutter run -d chrome --dart-define-from-file=ai_keys.json
```

## 3. Android APK 생성

```powershell
flutter build apk --release --dart-define-from-file=ai_keys.json
```

생성 위치: `build/app/outputs/flutter-apk/app-release.apk`

## 사용 한도 및 키 주의사항

수업용 키의 하루 $10 한도는 해당 키를 사용하는 모든 학생이 공유합니다. 앱 바이너리에 키를 포함하면 추출 가능하므로 배포 담당자는 사용량을 모니터링하고 필요하면 키를 교체해야 합니다. `ai_keys.json`은 Git에 올리지 마세요.
