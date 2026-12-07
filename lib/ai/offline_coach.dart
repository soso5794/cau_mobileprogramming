/// Rule-based English tips used when the online AI cannot answer
/// (no internet, rate limit, timeout). Keywords work in English and Korean.
String offlineCoachTip(String question) {
  final q = question.toLowerCase().replaceAll(' ', '');
  bool has(List<String> words) => words.any(q.contains);
  if (has([
    'pain',
    'hurt',
    'injur',
    'sprain',
    'swell',
    '아파',
    '통증',
    '부상',
    '다쳤',
    '삐었',
  ])) {
    return 'If something hurts, stop and rest. If there is swelling, strong pain or numbness, '
        'or it does not get better in a few days, see a doctor first. While recovering, '
        'only do gentle stretching and walking that does not hurt.';
  }
  if (has(['warm', 'stretch', '준비운동', '워밍업', '스트레칭'])) {
    return '5–10 minute warm-up:\n'
        '1. 3 minutes of easy jogging or marching in place\n'
        '2. Arm and hip circles, 10 each\n'
        '3. Walking lunges and leg swings for 2 minutes\n'
        '4. Slow sport moves (dribbles, passes, short sprints)\n'
        'Save long static stretches for after the workout.';
  }
  if (has([
    'rain',
    'weather',
    'dust',
    'hot',
    'cold',
    'wind',
    'indoor',
    '비',
    '날씨',
    '미세먼지',
    '더워',
    '추워',
  ])) {
    return 'Check rain chance, temperature and wind in the Weather tab before going out. '
        'On rainy days move indoors: 3 rounds of 20 squats, 10 push-ups, 30-second plank '
        'and 20 jumping jacks. On hot days avoid midday and drink water often.';
  }
  if (has(['run', 'jog', 'marathon', 'pace', '5k', '10k', '러닝', '달리', '마라톤'])) {
    return 'Start at a pace where you can still talk. Run 3 times a week for 20–30 minutes '
        'and add no more than 10% distance per week. Mix one long easy run with one '
        'interval day (1 minute fast + 2 minutes easy, 5 times).';
  }
  if (has([
    'basketball',
    'shoot',
    'dribble',
    'layup',
    '농구',
    '슛',
    '드리블',
    '레이업',
  ])) {
    return 'Basketball practice:\n'
        '1. 5 minutes of two-hand dribbling (standing, then moving)\n'
        '2. 20 layups on each side\n'
        '3. 30 free throws, track your percentage\n'
        '4. Finish with a 3x3 game. Find players in the Community tab.';
  }
  if (has([
    'soccer',
    'football',
    'futsal',
    'pass',
    'kick',
    '축구',
    '풋살',
    '패스',
    '킥',
  ])) {
    return 'Soccer and futsal improve fastest with short passing and first touch: '
        '5 minutes of inside-foot passing in pairs, 5 minutes of cone dribbling, '
        '6 short sprints, then a mini game. Warm up ankles and hamstrings first.';
  }
  return 'A balanced week: 2 days of your main sport, 1 day of running or cycling, '
      '1 day of strength (squats, push-ups, planks) and at least 1 rest day. '
      'Ask about a sport, a warm-up or a rainy-day workout for more specific tips.';
}
