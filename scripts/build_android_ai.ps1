$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$keyFile = Join-Path $projectRoot 'ai_keys.json'
if (-not (Test-Path $keyFile)) {
  throw "ai_keys.json not found. Copy ai_keys.example.json to ai_keys.json and paste the OpenRouter key."
}
$config = Get-Content $keyFile -Raw | ConvertFrom-Json
if ([string]::IsNullOrWhiteSpace($config.OPENROUTER_API_KEY) -or $config.OPENROUTER_API_KEY -like 'PASTE_*') {
  throw 'OPENROUTER_API_KEY is empty. Add the class key to ai_keys.json first.'
}
Set-Location $projectRoot
flutter pub get
flutter build apk --release --dart-define-from-file=ai_keys.json
Write-Host "APK created: build\app\outputs\flutter-apk\app-release.apk" -ForegroundColor Green
