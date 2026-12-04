import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../members/member_models.dart';

Uri accountBaseUrl() {
  const configured = String.fromEnvironment('ACCOUNT_BASE_URL');
  if (configured.isNotEmpty) return Uri.parse(configured);
  if (kIsWeb) {
    // Development web server is separate; a release build uses the same origin.
    if (kDebugMode) return Uri.parse('http://127.0.0.1:8787');
    return Uri.base.resolve('/');
  }
  return Uri.parse(
    defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:8787'
        : 'http://127.0.0.1:8787',
  );
}

class SharedApiFailure extends MemberFailure {
  const SharedApiFailure(super.message, this.code)
    : super(
        field: code == 'NICKNAME_TAKEN'
            ? 'nickname'
            : (code == 'ACCOUNT_EXISTS' ||
                  code == 'RESERVED_EMAIL' ||
                  code == 'INVALID_EMAIL')
            ? 'email'
            : null,
      );
  final String code;
}

// Memory-only access for authenticated auxiliary APIs, never a role authority.
abstract final class ApiSession {
  static String? token;
}

class SharedApi {
  SharedApi({http.Client? client, Uri? baseUrl})
    : client = client ?? http.Client(),
      baseUrl = baseUrl ?? accountBaseUrl();
  final http.Client client;
  final Uri baseUrl;
  Future<Map<String, dynamic>> call(
    String action,
    Map<String, dynamic> body, {
    String? token,
  }) async {
    try {
      final response = await client
          .post(
            baseUrl.resolve('/api/shared/$action'),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 45));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200) {
        final code = data is Map
            ? data['error'] as String? ?? 'SERVER_ERROR'
            : 'SERVER_ERROR';
        throw SharedApiFailure(switch (code) {
          'INVALID_CREDENTIALS' =>
            '이메일 또는 비밀번호를 확인해주세요. 기존 기기 계정은 아래 이전 기능을 이용해주세요.',
          'SESSION_EXPIRED' => '공용 서버 로그인이 만료됐어요. 로그아웃 후 다시 로그인해주세요.',
          'MERGE_STALE' => '모집 인원·조건이 변경되었거나 요청이 종료됐어요. 새로고침 후 다시 확인해주세요.',
          'MATE_STALE' => '메이트 요청 상태가 변경되었어요. 새로고침 후 다시 확인해주세요.',
          'MATE_DUPLICATE' => '이미 진행 중인 메이트 요청이 있어요.',
          'MATE_RECIPIENT' => '초대할 회원을 찾지 못했거나 해당 종목을 선택하지 않았어요.',
          'MATE_SCHEDULE_INVALID' => '제안한 운동 날짜·시간·장소를 확인해주세요.',
          'MERGE_DUPLICATE' => '같은 모임에 진행 중인 병합 요청이 있어요.',
          'POST_UNAVAILABLE' => '참가 가능한 모집글이 아니거나 운동 시간이 지났어요.',
          'POST_DELETE_UNAVAILABLE' =>
            '이미 삭제되었거나 병합 확정된 모집글이에요. 새로고침 후 확인해주세요.',
          'POST_FULL' => '모집 인원이 가득 찼어요.',
          'INVALID_MERGE' => '병합 조건과 제안 내용을 확인해주세요.',
          'INVALID_QR' =>
            '서버에서 발급 기록을 확인하지 못했거나 QR이 만료·변경됐어요. 공용 서버에서 새로 발급해주세요.',
          'QR_ALREADY_CONFIRMED' => '이미 인증한 운동입니다. 중복 저장하지 않았어요.',
          'IMPORT_NOT_EMPTY' =>
            '서버에 운영 데이터가 이미 있어요. 덮어쓰지 않았습니다. 필요한 항목만 운영 관리에서 추가해주세요.',
          'ACCOUNT_EXISTS' => '이미 공용 서버에 가입된 이메일입니다. 로그인 또는 비밀번호 재설정을 이용해주세요.',
          'NICKNAME_TAKEN' => '이미 사용 중인 닉네임입니다.',
          'LINKED_EVENT_READ_ONLY' => '모집에 연결된 일정은 모집 상세에서 관리해주세요.',
          'CONFLICT' => '다른 기기에서 변경됐어요. 편집창을 닫고 공용 데이터 새로고침 후 다시 수정해주세요.',
          'FORBIDDEN' => '이 작업에 필요한 권한이 없어요.',
          'MAIL_NOT_CONFIGURED' => '서버의 인증메일 발송 설정이 필요해요.',
          'MAIL_DELIVERY_FAILED' => '메일을 발송하지 못했어요. 잠시 후 다시 요청해주세요.',
          'EMAIL_INVALID_OR_EXPIRED' =>
            '이메일 인증번호가 틀렸거나 만료·사용됐어요. 5회 틀리면 새 번호를 요청해주세요.',
          'EMAIL_RATE_LIMITED' =>
            '인증메일은 60초 후 재전송할 수 있어요. 반복 요청이 많으면 1시간 뒤 다시 시도해주세요.',
          'INVALID_EMAIL' ||
          'RESERVED_EMAIL' => '인증메일을 받을 수 있는 일반 이메일 주소를 입력해주세요.',
          'RESET_INVALID_OR_EXPIRED' => '인증번호가 틀렸거나 만료·사용됐어요. 새 번호를 요청해주세요.',
          'RESET_RATE_LIMITED' || 'RATE_LIMITED' => '요청이 많아요. 잠시 후 다시 시도해주세요.',
          'OPERATOR_RESET_DISABLED' => '운영자 비밀번호는 서버 담당자가 관리합니다.',
          _ => '요청을 처리하지 못했어요. 입력값과 서버 설정을 확인해주세요.',
        }, code);
      }
      if (data is! Map<String, dynamic>) throw const FormatException();
      return data;
    } on MemberFailure {
      rethrow;
    } catch (_) {
      throw const MemberFailure(
        '공용 서버에 연결하지 못했어요. 네트워크와 서버 주소를 확인해주세요. 로컬 데이터는 보존돼요.',
      );
    }
  }
}
