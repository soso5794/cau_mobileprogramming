# Monochrome light UI

Base: bd4cc1fd173e92860feb66334db23ea665fb6b60 (main ZIP 7).

- Always use the light app theme, including startup failure; remove the theme toggle from the shell and settings.
- Neutral primary, secondary and surface roles; retain existing semantic orange and error roles.
- Keep sport colors, score colors, medal and tier colors, GPS and running control accents, and existing photo banners/assets. Replace the shared sport selector's images with ball icons and a local vector shoe. Selection callbacks, profile sport restrictions and keys are unchanged.
- Remove obsolete dark-toggle expectations from app-level tests, preserve the layout/navigation assertions, and add monochrome theme/selector tests.
- No dependency, backend, database or matching algorithm changes.

Validation: git diff --check and git apply --check against a clean copy of the source archive. Flutter SDK unavailable in the editing environment; run flutter analyze and flutter test locally before pushing.

## 2026-12-06 추가 디자인 (main c618a6c 기반)
- 기존 home_ / recruitment_ 사진 6개 유지, 공유 기본 종목 사진 3개 교체.
- 홈 농구 타일은 Alignment.centerLeft (BoxFit.cover 유지)로 왼쪽에 있는 공 노출 개선.
- 일반 선택: #C7F53B, 종목 선택: 기존 종목별 색. 캘린더 오늘은 선택과 무관하게 연두색.
- 내 정보 참여/완료 수치 카드는 연두색 배경, 홈 안내 배너는 무채색.
- 랭킹은 단일 세로 목록, 메달 색 및 상세 보기, 동점·순위 산정 로직 유지.
- DateUtils import 보완. Flutter SDK 없는 환경에서 패치 적용 검사만 수행.
