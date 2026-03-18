enum DappWebviewNavigationDecision { allow, requireUserConfirmation, block }

class DappWebviewNavigationPolicyResult {
  const DappWebviewNavigationPolicyResult({
    required this.decision,
    required this.reason,
    this.targetOrigin,
    this.targetHost,
  });

  final DappWebviewNavigationDecision decision;
  final String reason;
  final String? targetOrigin;
  final String? targetHost;
}

DappWebviewNavigationPolicyResult evaluateDappWebviewNavigation({
  required String sessionOrigin,
  required String targetUrl,
  required bool allowInitialLocalDocument,
  Set<String> allowedCrossOriginHosts = const <String>{},
}) {
  final session = _normalizeHttpOrigin(sessionOrigin);
  final targetRaw = targetUrl.trim();
  if (targetRaw.isEmpty) {
    return const DappWebviewNavigationPolicyResult(
      decision: DappWebviewNavigationDecision.block,
      reason: 'empty_target_url',
    );
  }
  if (allowInitialLocalDocument && _isLocalDocumentUrl(targetRaw)) {
    return const DappWebviewNavigationPolicyResult(
      decision: DappWebviewNavigationDecision.allow,
      reason: 'local_document_allowed',
    );
  }
  final targetUri = _parseHttpUri(targetRaw);
  if (targetUri == null) {
    return const DappWebviewNavigationPolicyResult(
      decision: DappWebviewNavigationDecision.block,
      reason: 'unsupported_scheme_or_invalid_url',
    );
  }
  final target = _buildHttpOrigin(targetUri);
  if (session.isEmpty) {
    return const DappWebviewNavigationPolicyResult(
      decision: DappWebviewNavigationDecision.block,
      reason: 'invalid_session_origin',
    );
  }
  if (target == session) {
    return const DappWebviewNavigationPolicyResult(
      decision: DappWebviewNavigationDecision.allow,
      reason: 'same_origin_allowed',
    );
  }
  final targetHost = targetUri.host.toLowerCase();
  if (_isHostWhitelisted(targetHost, allowedCrossOriginHosts)) {
    return DappWebviewNavigationPolicyResult(
      decision: DappWebviewNavigationDecision.requireUserConfirmation,
      reason: 'cross_origin_whitelisted_requires_confirmation',
      targetOrigin: target,
      targetHost: targetHost,
    );
  }
  return const DappWebviewNavigationPolicyResult(
    decision: DappWebviewNavigationDecision.block,
    reason: 'cross_origin_blocked',
  );
}

String _normalizeHttpOrigin(String raw) {
  final uri = _parseHttpUri(raw);
  if (uri == null) {
    return '';
  }
  return _buildHttpOrigin(uri);
}

Uri? _parseHttpUri(String raw) {
  final input = raw.trim();
  if (input.isEmpty) {
    return null;
  }
  final uri = Uri.tryParse(input);
  if (uri == null || !uri.hasScheme || uri.host.trim().isEmpty) {
    return null;
  }
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') {
    return null;
  }
  return uri;
}

String _buildHttpOrigin(Uri uri) {
  final scheme = uri.scheme.toLowerCase();
  final host = uri.host.toLowerCase();
  final portPart = uri.hasPort ? ':${uri.port}' : '';
  return '$scheme://$host$portPart';
}

bool _isLocalDocumentUrl(String raw) {
  final lower = raw.toLowerCase();
  return lower == 'about:blank' ||
      lower.startsWith('data:') ||
      lower.startsWith('file:');
}

bool _isHostWhitelisted(String host, Set<String> allowedHosts) {
  final normalizedHost = host.trim().toLowerCase();
  if (normalizedHost.isEmpty) {
    return false;
  }
  for (final item in allowedHosts) {
    final allowed = item.trim().toLowerCase();
    if (allowed.isEmpty) {
      continue;
    }
    if (normalizedHost == allowed || normalizedHost.endsWith('.$allowed')) {
      return true;
    }
  }
  return false;
}
