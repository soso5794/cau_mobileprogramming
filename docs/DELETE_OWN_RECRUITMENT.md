# 회원 모집글 삭제

알림 기능 적용본(main 40504a3 + notification_jaemin.patch)을 기반으로 한 별도 변경입니다.

- 모집글 상세의 휴지통 버튼은 회원 본인이 등록한 병합 미확정 글에만 표시합니다. 삭제 확인을 거쳐 실제 글을 제거합니다.
- DEMO/로컬 저장소에서는 `deleteOwnRecruitment`가 회원/작성자/모집 유형을 검증한 뒤 글과 관련 대기 병합 요청을 한 번의 저장으로 갱신합니다.
- 공용 계정에서는 `delete-own-post` 요청을 서버가 인증하고 SQLite 트랜잭션 내에서 같은 권한 및 상태를 검사합니다. 기존 운영자 삭제 권한은 변경하지 않습니다.
- 관련 진행 중 병합 요청은 `expired` 상태로 보존합니다. 확정 병합 글은 삭제하지 않습니다. 개인 캘린더 삭제는 담당 팀원과 별도 연동해야 합니다.
- 이전에 참가 상태를 관찰한 계정은 다음 정상 데이터 조회 때 글이 없어진 것을 알림으로 기록합니다. 병합 완료로 원본이 제거된 경우는 제외합니다. 기존 알림 DB와 호환되며, 서버 이벤트 로그/푸시/기기 간 읽음 동기화는 아닙니다. 처음 조회하기 전에 사라진 글은 알 수 없습니다.
- 서버 제거 작업과 통합할 때 로컬 저장소 경로를 보존하고, 공용 서버를 계속 쓴다면 서버도 갱신합니다.

## 검증

```
flutter analyze
flutter test test/delete_own_recruitment_test.dart test/notification_center_test.dart test/notification_widget_test.dart
cd server
node --test delete-own-post.test.mjs
```

서버 테스트 2개는 Node 22.16.0 내장 SQLite에서 통과했습니다(프로젝트 권장 Node >=24). Flutter SDK가 없는 제작 환경에서 Dart/UI 테스트는 작성만 했으며 실제 실행은 별도입니다.
