/// 사용자 입력 길이의 공통 상한입니다.
/// TextField의 maxLength와 저장 단계 검증에서 같은 값을 사용합니다.
abstract final class InputLimits {
  static const email = 254;
  static const password = 128;
  static const nickname = 16;
  static const profileBio = 200;
  static const profileRegion = 60;
  static const location = 120;
  static const search = 120;
  static const teamSearch = 80;
  static const teamName = 30;
  static const teamIntro = 300;
  static const sportAnswer = 80;
  static const career = 80;
  static const nationality = 40;
  static const runningPace = 8;

  /// UI의 길이 제한을 우회해 값이 전달되는 경우를 위한 방어 검증.
  /// runes 기준으로 계산해 한글 등 다국어 입력을 UTF-16 코드 단위보다
  /// 자연스럽게 계산합니다.
  static int lengthOf(String? value) => (value ?? '').runes.length;

  static bool exceeds(String? value, int max) => lengthOf(value) > max;
}
