# 러닝 기록 가져오기

내정보 → 내 활동 → 러닝 기록 → 기록 가져오기. Android Health Connect에서 최근 30일의 러닝 기록을 조회하고, 선택한 운동의 GPS 경로 접근을 허용하면 기기에 저장합니다. 원본 앱은 제한하지 않습니다. 웹·미지원 기기는 Android 앱 이용을 안내합니다.

DEMO 계정은 웹에서도 목록·GPS 상세를 확인할 수 있도록 가상 러닝 기록 3개를 표시합니다. 한강 아침 러닝(5km·26분 30초), 공원 가벼운 러닝(3km·20분 15초), 주말 10km 러닝(10km·55분)이며 각 기록에 가상 GPS 경로가 있습니다. 목록과 상세에서 예시임을 표시하고, Health Connect·기기 기록 DB·서버·랭킹에는 저장하지 않습니다. 일반 계정으로 전환하면 이 예시는 표시되지 않습니다.

## 가져오기 조건

- 운동과 거리 읽기 권한이 필요합니다. GPS 경로 동의는 기록 선택 시 요청합니다. 쓰기·심박·백그라운드·과거 전체 이력 권한은 요청하지 않습니다.
- 운동 및 거리 표본의 기록 방식이 능동 또는 자동 측정이어야 합니다. 수동·불명 기록은 제외합니다.
- 동일 원본 앱과 운동 시간 범위의 거리 표본을 사용합니다. 운동 시간 범위를 벗어나는 일일 거리, 겹치는 거리 표본, 같은 원본 앱의 겹치는 운동은 귀속이 불명확하므로 제외합니다.
- GPS 경로는 유효 좌표 2개 이상, 증가하는 시각, 운동 시간 범위 안의 표본과 실제 좌표 이동이 필요합니다. 경로 없음·동의 취소·잘못된 좌표는 저장하지 않습니다. 원본 GPS가 실제 달리기라는 완전한 증명은 아닙니다.
- 총 시간은 종료−시작입니다. 일시정지 시간을 포함하며, 페이스도 이 총 시간과 가져온 거리로 계산합니다. 원본 앱의 이동 시간 기반 페이스와 다를 수 있습니다.
- 속도나 위치 정확도의 임의 임계값으로 원본을 재작성하지 않습니다. 원본 수치 수정·직접 입력·파일 업로드 기능은 제공하지 않습니다.

## 저장과 계정

Android 앱 내부 `running_records.db`에 모드(local/server)·회원 ID별로 저장합니다. 재가져오기는 원본 Health Connect ID를 기준으로 원자적으로 교체하며 실패하면 기존 기록을 유지합니다. 저장 직전에 로그인 범위와 요청 세대 번호를 확인해 계정 변경 중 결과를 버립니다.

기록과 GPS 경로는 서버·회원 프로필·랭킹·캘린더·XP에 전송하거나 반영하지 않습니다. Android 자동 백업·기기 이전에서도 이 DB를 제외합니다. 지도 배경은 기존 OpenStreetMap 타일을 사용하며 지도 타일 요청은 외부로 전송됩니다. 타일 실패 시 저장된 경로와 수치는 유지합니다.

권한 철회는 새 조회를 막지만 이미 가져온 기록을 삭제하지 않습니다. 앱 데이터 삭제 시 기기 기록도 삭제됩니다. 원본 수정·삭제는 자동 감시하지 않으며, 수정은 재가져올 때 반영합니다. 원본에서 삭제된 운동의 기기 사본은 유지됩니다.

## 실행과 검증

- Health Connect SDK: `androidx.health.connect:connect-client:1.1.0`. 앱 최소 Android API 26, 실제 Health Connect 사용은 지원 기기(API 28 이상)에서 가능 여부를 검사합니다.
- `flutter test --no-pub test/running_record_test.dart test/running_record_screen_test.dart test/routing_test.dart test/member_widgets_test.dart`
- `android/gradlew.bat -p android :app:testDebugUnitTest` (`JAVA_HOME`은 JDK 21 사용. 앱 테스트만 지정해 외부 플러그인의 C:/D: 드라이브 경로 충돌을 피합니다.)
- `flutter analyze --no-pub --no-fatal-infos`
- `flutter build apk --debug --no-pub` / `flutter build web --release --no-pub`

실기기 검증은 별도로 필요합니다. 삼성헬스에 경로가 있어도 Health Connect에 운동·거리·경로가 모두 전달되는지는 기기·앱 버전에 따라 확인해야 합니다. 실제 경로가 제공되지 않으면 조건을 완화하거나 가짜 데이터를 만들지 않고 가져오기 불가를 안내합니다.

2026-12-03 검증: 전체 Flutter 253개 테스트 통과(러닝 관련 11개 포함), Android JVM 테스트 3개 통과. SQLite 테스트는 Robolectric Android API 28 환경에서 저장·중복 갱신·계정/모드 분리·쓰기 실패 후 기존 기록 유지·DB 재개방 복원을 확인했습니다. 정적 분석 오류·경고 0개이며 SDK 비권장·스타일 정보는 남아 있습니다. 최종 Android 디버그 APK·웹 릴리스 빌드 성공. 권한·경로 선택의 Flutter 자동 테스트는 가짜 서비스로 실행했으며 실제 Health Connect 기기 연동을 검증한 것은 아닙니다.

추가 브라우저 점검: 개발용 웹에서 DEMO 로그인·내정보·기록 카드 이동과 3개 예시 GPS 상세를 확인했습니다. flutter_map의 지도 복제 렌더링에서 반복 예외가 발생해 러닝 상세 지도만 단일 지도로 제한했습니다. 수정 후 경로가 표시됩니다. 별도로 화면 전환 중 뒤로가기 버튼 툴팁의 Overlay 레이아웃 예외를 관찰했으며, 해당 툴팁 문제와 Edge 자동 실행 연결은 추가 점검이 필요합니다. 웹의 Health Connect 가져오기는 지원하지 않습니다.

공식 문서: [Health Connect 경로](https://developer.android.com/health-and-fitness/health-connect/features/exercise-routes), [SDK 릴리스](https://developer.android.com/jetpack/androidx/releases/health-connect), [삼성 동기화 지원](https://developer.samsung.com/health/blog/en/accessing-samsung-health-data-through-health-connect).
