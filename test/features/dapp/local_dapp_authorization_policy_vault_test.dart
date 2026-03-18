import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/features/dapp/data/local_dapp_authorization_policy_vault.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_authorization.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_authorization_policy.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  test('write/read/clear policy by origin and type', () async {
    final vault = LocalDappAuthorizationPolicyVault();
    const origin = 'https://app.example.com';
    const type = DappAuthorizationType.signMessage;

    var policy = await vault.readPolicy(origin: origin, type: type);
    expect(policy, DappAuthorizationPolicy.askEveryTime);

    await vault.writePolicy(
      origin: origin,
      type: type,
      policy: DappAuthorizationPolicy.alwaysAllow,
    );
    policy = await vault.readPolicy(origin: origin, type: type);
    expect(policy, DappAuthorizationPolicy.alwaysAllow);

    await vault.clearPolicy(origin: origin, type: type);
    policy = await vault.readPolicy(origin: origin, type: type);
    expect(policy, DappAuthorizationPolicy.askEveryTime);
  });

  test('clearPoliciesForOrigin removes all policy entries of origin', () async {
    final vault = LocalDappAuthorizationPolicyVault();

    await vault.writePolicy(
      origin: 'https://a.example.com',
      type: DappAuthorizationType.signMessage,
      policy: DappAuthorizationPolicy.alwaysAllow,
    );
    await vault.writePolicy(
      origin: 'https://a.example.com',
      type: DappAuthorizationType.sendTransaction,
      policy: DappAuthorizationPolicy.alwaysDeny,
    );
    await vault.writePolicy(
      origin: 'https://b.example.com',
      type: DappAuthorizationType.signMessage,
      policy: DappAuthorizationPolicy.alwaysAllow,
    );

    await vault.clearPoliciesForOrigin('https://a.example.com');

    final aSign = await vault.readPolicy(
      origin: 'https://a.example.com',
      type: DappAuthorizationType.signMessage,
    );
    final aTx = await vault.readPolicy(
      origin: 'https://a.example.com',
      type: DappAuthorizationType.sendTransaction,
    );
    final bSign = await vault.readPolicy(
      origin: 'https://b.example.com',
      type: DappAuthorizationType.signMessage,
    );

    expect(aSign, DappAuthorizationPolicy.askEveryTime);
    expect(aTx, DappAuthorizationPolicy.askEveryTime);
    expect(bSign, DappAuthorizationPolicy.alwaysAllow);
  });

  test('expired policy falls back to askEveryTime', () async {
    var now = DateTime.utc(2026, 3, 18, 0, 0, 0);
    final vault = LocalDappAuthorizationPolicyVault(nowProvider: () => now);

    await vault.writePolicy(
      origin: 'https://ttl.example.com',
      type: DappAuthorizationType.signMessage,
      policy: DappAuthorizationPolicy.alwaysAllow,
      ttl: const Duration(minutes: 10),
    );

    var policy = await vault.readPolicy(
      origin: 'https://ttl.example.com',
      type: DappAuthorizationType.signMessage,
    );
    expect(policy, DappAuthorizationPolicy.alwaysAllow);

    now = now.add(const Duration(minutes: 11));
    policy = await vault.readPolicy(
      origin: 'https://ttl.example.com',
      type: DappAuthorizationType.signMessage,
    );
    expect(policy, DappAuthorizationPolicy.askEveryTime);
  });

  test('policy without ttl stays valid', () async {
    var now = DateTime.utc(2026, 3, 18, 0, 0, 0);
    final vault = LocalDappAuthorizationPolicyVault(nowProvider: () => now);

    await vault.writePolicy(
      origin: 'https://forever.example.com',
      type: DappAuthorizationType.sendTransaction,
      policy: DappAuthorizationPolicy.alwaysDeny,
    );

    now = now.add(const Duration(days: 365));
    final policy = await vault.readPolicy(
      origin: 'https://forever.example.com',
      type: DappAuthorizationType.sendTransaction,
    );
    expect(policy, DappAuthorizationPolicy.alwaysDeny);
  });
}
