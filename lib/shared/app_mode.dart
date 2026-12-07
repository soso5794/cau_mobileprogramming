/// 이 배포본은 서버 모드를 사용하지 않습니다.
/// 회원·프로필·일정·커뮤니티 데이터는 이 기기의 로컬 저장소에 보관하고,
/// 실제 AI가 필요한 요청만 Flutter에서 OpenRouter로 직접 보냅니다.
///
/// 예전 서버 전용 코드와 호환성을 위해 상수는 남겨 두되 항상 false입니다.
/// `--dart-define=USE_SERVER=true`로 다시 켤 수 없습니다.
const bool useServer = false;
