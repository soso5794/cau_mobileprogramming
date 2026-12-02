#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Same-origin release build: do not bake a teammate's localhost into the bundle.
flutter build web --release --dart-define=USE_SERVER=true
printf '%s\n' '웹 빌드 완료. 서버 WEB_ROOT를 이 프로젝트의 build/web 절대 경로로 설정하세요.'
