import 'dapp_authorization.dart';

class DappAuthorizationOutcome {
  const DappAuthorizationOutcome({
    required this.timeIso8601,
    required this.request,
    required this.dapp,
    required this.approved,
    required this.policyApplied,
    this.execution,
    this.message,
    this.policyNote,
  });

  final String timeIso8601;
  final DappAuthorizationRequest request;
  final String dapp;
  final bool approved;
  final bool policyApplied;
  final Map<String, dynamic>? execution;
  final String? message;
  final String? policyNote;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'time': timeIso8601,
      'decision': approved ? '已同意' : '已拒绝',
      'policyApplied': policyApplied,
      'requestType': request.type.label,
      'origin': request.origin,
      'dapp': dapp,
      'request': request.toJson(),
      if (execution != null) 'execution': execution,
      if (message != null) 'message': message,
      if (policyNote != null && policyNote!.isNotEmpty)
        'policyNote': policyNote,
    };
  }
}
