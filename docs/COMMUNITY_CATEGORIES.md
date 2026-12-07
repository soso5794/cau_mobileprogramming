# Community categories (Jaemin)

- The existing bottom navigation and theme remain unchanged.
- Top pills: 모임 / 운동 메이트. Each mode has two persistent subtabs.
- The 62dp recruitment FAB is shown only in both group subtabs.
- Group discovery displays the existing supported recruitment sports; mate discovery displays only the signed-in profile's interests. Both share bundled photo cards with an icon fallback for future sports.
- Existing mate scoring, optional AI analysis, invitation copy, merge, QR history, and 30-day display policy are retained. An outdated AI response is ignored after switching sports.
- The old /community/mates route still works for profile links; the main community uses the same widget inline.
- Widget regression coverage: test/my_group_history_test.dart (category changes, independent tabs, FAB, interest sports and history).
