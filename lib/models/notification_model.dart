class NotificationModel {
  final String id;
  final String heading;
  final String message;
  final DateTime createdAt;
  final String userId;

  NotificationModel({
    required this.id,
    required this.heading,
    required this.message,
    required this.createdAt,
    required this.userId,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'heading': heading,
      'message': message,
      'createdAt': createdAt.toIso8601String(),
      'userId': userId,
    };
  }

  factory NotificationModel.fromMap(Map<String, dynamic> map) {
    return NotificationModel(
      id: map['id'],
      heading: map['heading'],
      message: map['message'],
      createdAt: DateTime.parse(map['createdAt']),
      userId: map['userId'],
    );
  }
}
