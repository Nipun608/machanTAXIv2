class MessageTemplate {
  final String id;
  final String title;
  final String content;
  final String userId;

  MessageTemplate({
    required this.id,
    required this.title,
    required this.content,
    required this.userId,
  });

  Map<String, dynamic> toFirestore() {
    return {'title': title, 'content': content, 'userId': userId};
  }

  factory MessageTemplate.fromFirestore(String id, Map<String, dynamic> data) {
    return MessageTemplate(
      id: id,
      title: data['title'] ?? '',
      content: data['content'] ?? '',
      userId: data['userId'] ?? '',
    );
  }

  MessageTemplate copyWith({
    String? id,
    String? title,
    String? content,
    String? userId,
  }) {
    return MessageTemplate(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      userId: userId ?? this.userId,
    );
  }
}
