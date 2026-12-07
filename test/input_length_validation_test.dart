import 'package:flutter_test/flutter_test.dart';
import 'package:exercise_assist/members/member_models.dart';
import 'package:exercise_assist/shared/input_limits.dart';

void main() {
  group('MemberValidation input length limits', () {
    test('email is limited to 254 characters', () {
      final localPart = List.filled(245, 'a').join();
      final longEmail = '$localPart@example.com';
      expect(MemberValidation.email(longEmail), isNotNull);
      expect(MemberValidation.email('user@example.com'), isNull);
    });

    test('nickname is limited to 16 characters', () {
      expect(MemberValidation.nickname('가나다라마바사아자차카타파하'), isNull);
      expect(MemberValidation.nickname(List.filled(17, '가').join()), isNotNull);
    });

    test('password is limited to 128 characters', () {
      expect(MemberValidation.password('Abcdefg1'), isNull);
      final repeatedPasswordTail = List.filled(127, 'a').join();
      final longPassword = 'A1$repeatedPasswordTail';
      expect(MemberValidation.password(longPassword), isNotNull);
    });

    test('profile text is checked again before saving', () {
      final longBio = List.filled(InputLimits.profileBio + 1, '가').join();
      final profile = MemberProfile(
        id: 'input-limit-test',
        email: 'test@example.com',
        nickname: '테스터',
        common: {'bio': longBio},
      );
      expect(MemberValidation.profileContent(profile), isNotNull);
    });
  });
}
