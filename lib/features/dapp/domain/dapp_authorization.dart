enum DappAuthorizationType {
  signMessage,
  sendTransaction;

  String get label {
    switch (this) {
      case DappAuthorizationType.signMessage:
        return 'sign_message';
      case DappAuthorizationType.sendTransaction:
        return 'send_transaction';
    }
  }
}

class DappAuthorizationRequest {
  const DappAuthorizationRequest({
    required this.origin,
    required this.type,
    this.message,
    this.to,
    this.amount,
    this.domain = 'evm_plugin',
    this.chain = '1',
    this.standard = 'native',
    this.assetId = 'NOVO',
    this.memo,
  });

  final String origin;
  final DappAuthorizationType type;
  final String? message;
  final String? to;
  final String? amount;
  final String domain;
  final String chain;
  final String standard;
  final String assetId;
  final String? memo;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'origin': origin,
      'type': type.label,
      if (message != null) 'message': message,
      if (to != null) 'to': to,
      if (amount != null) 'amount': amount,
      'domain': domain,
      'chain': chain,
      'standard': standard,
      'assetId': assetId,
      if (memo != null) 'memo': memo,
    };
  }
}
