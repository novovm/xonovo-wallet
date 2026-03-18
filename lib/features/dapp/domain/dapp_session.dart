class DappSession {
  const DappSession({
    required this.origin,
    required this.displayName,
    required this.allowSignMessage,
    required this.allowSendTransaction,
    required this.connectedAtIso8601,
  });

  final String origin;
  final String displayName;
  final bool allowSignMessage;
  final bool allowSendTransaction;
  final String connectedAtIso8601;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'origin': origin,
      'displayName': displayName,
      'allowSignMessage': allowSignMessage,
      'allowSendTransaction': allowSendTransaction,
      'connectedAtIso8601': connectedAtIso8601,
    };
  }

  static DappSession fromJson(Map<String, dynamic> json) {
    return DappSession(
      origin: (json['origin'] as String? ?? '').trim(),
      displayName: (json['displayName'] as String? ?? '').trim(),
      allowSignMessage: json['allowSignMessage'] as bool? ?? true,
      allowSendTransaction: json['allowSendTransaction'] as bool? ?? true,
      connectedAtIso8601: (json['connectedAtIso8601'] as String? ?? '').trim(),
    );
  }

  DappSession copyWith({
    String? origin,
    String? displayName,
    bool? allowSignMessage,
    bool? allowSendTransaction,
    String? connectedAtIso8601,
  }) {
    return DappSession(
      origin: origin ?? this.origin,
      displayName: displayName ?? this.displayName,
      allowSignMessage: allowSignMessage ?? this.allowSignMessage,
      allowSendTransaction: allowSendTransaction ?? this.allowSendTransaction,
      connectedAtIso8601: connectedAtIso8601 ?? this.connectedAtIso8601,
    );
  }
}
