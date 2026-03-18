class DappCallbackTopic {
  const DappCallbackTopic._(this.label);

  final String label;

  static const DappCallbackTopic authorizationResolved = DappCallbackTopic._(
    'authorization_resolved',
  );
}

class DappCallbackEvent {
  const DappCallbackEvent({
    required this.id,
    required this.origin,
    required this.topic,
    required this.payload,
    required this.createdAtIso8601,
  });

  final String id;
  final String origin;
  final DappCallbackTopic topic;
  final Map<String, dynamic> payload;
  final String createdAtIso8601;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'origin': origin,
      'topic': topic.label,
      'payload': payload,
      'createdAtIso8601': createdAtIso8601,
    };
  }
}
