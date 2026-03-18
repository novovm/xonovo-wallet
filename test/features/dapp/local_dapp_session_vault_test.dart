import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/features/dapp/data/local_dapp_session_vault.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  test('normalizeOrigin trims path/query and lowercases host', () {
    final vault = LocalDappSessionVault();
    final origin = vault.normalizeOrigin(
      'https://APP.Example.com:443/path?a=1#hash',
    );
    expect(origin, 'https://app.example.com');
  });

  test('upsert + read + remove sessions', () async {
    final vault = LocalDappSessionVault();
    await vault.upsertSession(
      DappSession(
        origin: 'https://app.example.com/path',
        displayName: 'Example DApp',
        allowSignMessage: true,
        allowSendTransaction: true,
        connectedAtIso8601: '2026-03-18T00:00:00.000Z',
      ),
    );

    var sessions = await vault.readSessions();
    expect(sessions.length, 1);
    expect(sessions.first.origin, 'https://app.example.com');
    expect(sessions.first.displayName, 'Example DApp');

    await vault.removeSessionByOrigin('https://app.example.com/abc');
    sessions = await vault.readSessions();
    expect(sessions, isEmpty);
  });
}
