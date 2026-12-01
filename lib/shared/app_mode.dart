/// 앱 실행 모드.
///
/// 기본은 **로컬 모드**: 서버 없이 이 기기(shared_preferences)에 내정보를 저장하고,
/// 다른 회원·모집글·랭킹은 앱에 들어 있는 더미(예시) 데이터와 연결해서 보여준다.
/// AI·장소 검색·병합 분석도 서버 대신 규칙 기반 로컬 버전이 답한다.
///
/// 팀이 만든 공용 서버(server/ 폴더) 코드는 그대로 남겨 두었다. 다시 쓰려면
///   flutter run --dart-define=USE_SERVER=true
/// 로 실행하면 이전처럼 공용 서버 계정·DB·OpenRouter AI·Geoapify를 사용한다.
const bool useServer = bool.fromEnvironment('USE_SERVER');
