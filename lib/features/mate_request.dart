import 'package:flutter/foundation.dart';

/// A real invitation between two member accounts.
/// Status transitions: pending -> accepted/rejected -> schedule_proposed -> confirmed.
@immutable
class MateRequest {
  const MateRequest({
    required this.id,
    required this.senderId,
    required this.recipientId,
    required this.senderNickname,
    required this.recipientNickname,
    required this.sport,
    required this.message,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.scheduledAt,
    this.place = '',
    this.minutes = 60,
    this.proposedBy,
  });

  final String id;
  final String senderId;
  final String recipientId;
  final String senderNickname;
  final String recipientNickname;
  final String sport;
  final String message;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? scheduledAt;
  final String place;
  final int minutes;
  final String? proposedBy;

  bool involves(String memberId) =>
      senderId == memberId || recipientId == memberId;
  bool get hasSchedule => scheduledAt != null && place.trim().isNotEmpty;
  String otherNickname(String memberId) =>
      senderId == memberId ? recipientNickname : senderNickname;
  bool isIncomingTo(String memberId) => recipientId == memberId;

  Map<String, Object?> toJson() => {
    'id': id,
    'senderId': senderId,
    'recipientId': recipientId,
    'senderNickname': senderNickname,
    'recipientNickname': recipientNickname,
    'sport': sport,
    'message': message,
    'status': status,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    if (scheduledAt != null)
      'scheduledAt': scheduledAt!.toUtc().toIso8601String(),
    'place': place,
    'minutes': minutes,
    if (proposedBy != null) 'proposedBy': proposedBy,
  };

  factory MateRequest.fromJson(Map<String, dynamic> json) => MateRequest(
    id: json['id'] as String,
    senderId: json['senderId'] as String,
    recipientId: json['recipientId'] as String,
    senderNickname: json['senderNickname'] as String? ?? '회원',
    recipientNickname: json['recipientNickname'] as String? ?? '회원',
    sport: json['sport'] as String,
    message: json['message'] as String? ?? '',
    status: json['status'] as String? ?? 'pending',
    createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
    updatedAt: DateTime.parse(json['updatedAt'] as String).toLocal(),
    scheduledAt: json['scheduledAt'] == null
        ? null
        : DateTime.parse(json['scheduledAt'] as String).toLocal(),
    place: json['place'] as String? ?? '',
    minutes: json['minutes'] as int? ?? 60,
    proposedBy: json['proposedBy'] as String?,
  );
}
