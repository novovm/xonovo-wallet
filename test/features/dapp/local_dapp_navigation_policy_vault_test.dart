import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/features/dapp/data/local_dapp_navigation_policy_vault.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  test('read fallback hosts when storage is empty', () async {
    final vault = LocalDappNavigationPolicyVault();
    final hosts = await vault.readAllowedCrossOriginHosts(
      fallbackHosts: const <String>{'novovm.org'},
    );
    expect(hosts, <String>{'novovm.org'});
  });

  test('write/read hosts with normalization and dedupe', () async {
    final vault = LocalDappNavigationPolicyVault();
    await vault.writeAllowedCrossOriginHosts(const <String>{
      'NOVOVM.ORG',
      'https://docs.novovm.org/path',
      'docs.novovm.org',
    });
    final hosts = await vault.readAllowedCrossOriginHosts();
    expect(hosts, <String>{'novovm.org', 'docs.novovm.org'});
  });

  test('parse input supports line breaks commas and urls', () {
    final hosts = parseNavigationHostAllowListInput(
      'novovm.org,\nhttps://swap.novovm.org/swap ; docs.novovm.org',
    );
    expect(hosts, <String>{'novovm.org', 'swap.novovm.org', 'docs.novovm.org'});
  });

  test('remembered cross-origin approval respects ttl', () async {
    var now = DateTime.utc(2026, 3, 18, 0, 0, 0);
    final vault = LocalDappNavigationPolicyVault(nowProvider: () => now);

    await vault.rememberCrossOriginApproval(
      sessionOrigin: 'https://app.example.com/path',
      targetHost: 'https://docs.novovm.org/guide',
      ttl: const Duration(minutes: 10),
    );

    var remembered = await vault.hasRememberedCrossOriginApproval(
      sessionOrigin: 'https://app.example.com',
      targetHost: 'docs.novovm.org',
    );
    expect(remembered, isTrue);

    now = now.add(const Duration(minutes: 11));
    remembered = await vault.hasRememberedCrossOriginApproval(
      sessionOrigin: 'https://app.example.com',
      targetHost: 'docs.novovm.org',
    );
    expect(remembered, isFalse);
  });

  test('read remembered approvals and clear single item', () async {
    var now = DateTime.utc(2026, 3, 18, 0, 0, 0);
    final vault = LocalDappNavigationPolicyVault(nowProvider: () => now);

    await vault.rememberCrossOriginApproval(
      sessionOrigin: 'https://demo.xonovo.wallet/path',
      targetHost: 'docs.novovm.org',
      ttl: const Duration(minutes: 10),
    );
    await vault.rememberCrossOriginApproval(
      sessionOrigin: 'https://swap.novovm.org',
      targetHost: 'bridge.novovm.org',
      ttl: const Duration(minutes: 5),
    );

    final list = await vault.readRememberedCrossOriginApprovals();
    expect(list.length, 2);
    expect(list.first.sessionOrigin, 'https://swap.novovm.org');
    expect(list.first.targetHost, 'bridge.novovm.org');
    expect(list.last.sessionOrigin, 'https://demo.xonovo.wallet');
    expect(list.last.targetHost, 'docs.novovm.org');

    await vault.clearRememberedCrossOriginApproval(
      sessionOrigin: 'https://demo.xonovo.wallet',
      targetHost: 'docs.novovm.org',
    );
    final afterClear = await vault.readRememberedCrossOriginApprovals();
    expect(afterClear.length, 1);
    expect(afterClear.first.sessionOrigin, 'https://swap.novovm.org');
    expect(afterClear.first.targetHost, 'bridge.novovm.org');

    now = now.add(const Duration(minutes: 6));
    final afterExpire = await vault.readRememberedCrossOriginApprovals();
    expect(afterExpire, isEmpty);
  });

  test('clear remembered approvals by origin', () async {
    final vault = LocalDappNavigationPolicyVault();
    await vault.rememberCrossOriginApproval(
      sessionOrigin: 'https://demo.xonovo.wallet',
      targetHost: 'docs.novovm.org',
      ttl: const Duration(minutes: 10),
    );
    await vault.rememberCrossOriginApproval(
      sessionOrigin: 'https://demo.xonovo.wallet',
      targetHost: 'bridge.novovm.org',
      ttl: const Duration(minutes: 10),
    );
    await vault.rememberCrossOriginApproval(
      sessionOrigin: 'https://swap.novovm.org',
      targetHost: 'docs.novovm.org',
      ttl: const Duration(minutes: 10),
    );

    await vault.clearRememberedCrossOriginApprovalsForSessionOrigin(
      sessionOrigin: 'https://demo.xonovo.wallet/path',
    );
    final approvals = await vault.readRememberedCrossOriginApprovals();
    expect(approvals.length, 1);
    expect(approvals.single.sessionOrigin, 'https://swap.novovm.org');
    expect(approvals.single.targetHost, 'docs.novovm.org');
  });
}
