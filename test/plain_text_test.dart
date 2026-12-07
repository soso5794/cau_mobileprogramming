import 'package:exercise_assist/ai/plain_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AI Markdown is shown as clean plain text', () {
    final text = plainAiText(
      'Here:\n\n**올라운드메이트**\n- Intermediate *player*\n* second\n## Plan\n---\n`drill` 3 * 4 = 12\n\n\n\nend',
    );
    expect(text, isNot(contains('**')));
    expect(text, isNot(contains('#')));
    expect(text, isNot(contains('`')));
    expect(text, contains('올라운드메이트\n- Intermediate player\n- second\nPlan'));
    expect(text, contains('3 * 4 = 12'), reason: 'math stays untouched');
    expect(text, isNot(contains('\n\n\n')));
  });
}
