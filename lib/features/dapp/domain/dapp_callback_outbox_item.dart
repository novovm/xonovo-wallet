import 'dapp_callback_event.dart';

class DappCallbackOutboxItem {
  const DappCallbackOutboxItem({
    required this.event,
    required this.delivered,
    this.retryCount = 0,
    this.lastAttemptAtIso8601,
    this.lastError,
    this.deadLettered = false,
    this.deadLetteredAtIso8601,
    this.deliveredAtIso8601,
  });

  final DappCallbackEvent event;
  final bool delivered;
  final int retryCount;
  final String? lastAttemptAtIso8601;
  final String? lastError;
  final bool deadLettered;
  final String? deadLetteredAtIso8601;
  final String? deliveredAtIso8601;

  DappCallbackOutboxItem copyWith({
    DappCallbackEvent? event,
    bool? delivered,
    int? retryCount,
    String? lastAttemptAtIso8601,
    String? lastError,
    bool? deadLettered,
    String? deadLetteredAtIso8601,
    String? deliveredAtIso8601,
  }) {
    return DappCallbackOutboxItem(
      event: event ?? this.event,
      delivered: delivered ?? this.delivered,
      retryCount: retryCount ?? this.retryCount,
      lastAttemptAtIso8601: lastAttemptAtIso8601 ?? this.lastAttemptAtIso8601,
      lastError: lastError ?? this.lastError,
      deadLettered: deadLettered ?? this.deadLettered,
      deadLetteredAtIso8601:
          deadLetteredAtIso8601 ?? this.deadLetteredAtIso8601,
      deliveredAtIso8601: deliveredAtIso8601 ?? this.deliveredAtIso8601,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'event': event.toJson(),
      'delivered': delivered,
      'retryCount': retryCount,
      if (lastAttemptAtIso8601 != null)
        'lastAttemptAtIso8601': lastAttemptAtIso8601,
      if (lastError != null) 'lastError': lastError,
      'deadLettered': deadLettered,
      if (deadLetteredAtIso8601 != null)
        'deadLetteredAtIso8601': deadLetteredAtIso8601,
      if (deliveredAtIso8601 != null) 'deliveredAtIso8601': deliveredAtIso8601,
    };
  }

  static DappCallbackOutboxItem fromJson(Map<String, dynamic> json) {
    final eventRaw = json['event'];
    Map<String, dynamic> eventMap = const <String, dynamic>{};
    if (eventRaw is Map<String, dynamic>) {
      eventMap = eventRaw;
    } else if (eventRaw is Map) {
      eventMap = eventRaw.cast<String, dynamic>();
    }
    return DappCallbackOutboxItem(
      event: DappCallbackEvent(
        id: (eventMap['id'] as String? ?? '').trim(),
        origin: (eventMap['origin'] as String? ?? '').trim(),
        topic: _topicFromLabel((eventMap['topic'] as String? ?? '').trim()),
        payload: _mapFromDynamic(eventMap['payload']),
        createdAtIso8601: (eventMap['createdAtIso8601'] as String? ?? '')
            .trim(),
      ),
      delivered: json['delivered'] as bool? ?? false,
      retryCount: json['retryCount'] as int? ?? 0,
      lastAttemptAtIso8601: (json['lastAttemptAtIso8601'] as String?)?.trim(),
      lastError: (json['lastError'] as String?)?.trim(),
      deadLettered: json['deadLettered'] as bool? ?? false,
      deadLetteredAtIso8601: (json['deadLetteredAtIso8601'] as String?)?.trim(),
      deliveredAtIso8601: (json['deliveredAtIso8601'] as String?)?.trim(),
    );
  }

  static DappCallbackTopic _topicFromLabel(String label) {
    if (label == DappCallbackTopic.authorizationResolved.label) {
      return DappCallbackTopic.authorizationResolved;
    }
    return DappCallbackTopic.authorizationResolved;
  }

  static Map<String, dynamic> _mapFromDynamic(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    if (raw is Map) {
      return raw.cast<String, dynamic>();
    }
    return <String, dynamic>{};
  }
}
