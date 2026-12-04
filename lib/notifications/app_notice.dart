/// A notification records when this device first observed a real state change.
/// The current data model does not contain server event timestamps.
class AppNotice {
  const AppNotice({
    required this.id,
    required this.targetId,
    required this.kind,
    required this.title,
    required this.message,
    required this.observedAt,
    this.isRead = false,
  });

  final String id, targetId, kind, title, message;
  final DateTime observedAt;
  final bool isRead;

  bool get isMerge => kind.startsWith('merge_');
  bool get isMate => kind.startsWith('mate_');

  AppNotice read() => AppNotice(
    id: id,
    targetId: targetId,
    kind: kind,
    title: title,
    message: message,
    observedAt: observedAt,
    isRead: true,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'targetId': targetId,
    'kind': kind,
    'title': title,
    'message': message,
    'observedAt': observedAt.toIso8601String(),
    'isRead': isRead,
  };

  factory AppNotice.fromJson(Map<String, dynamic> json) => AppNotice(
    id: json['id'] as String,
    targetId: json['targetId'] as String,
    kind: json['kind'] as String,
    title: json['title'] as String,
    message: json['message'] as String,
    observedAt: DateTime.parse(json['observedAt'] as String),
    isRead: json['isRead'] as bool,
  );
}
