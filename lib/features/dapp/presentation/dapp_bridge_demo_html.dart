String buildDappBridgeDemoHtml({bool autoRunSmoke = false}) {
  return _dappBridgeDemoHtmlTemplate.replaceFirst(
    '__XONOVO_AUTO_RUN_SMOKE__',
    autoRunSmoke ? 'true' : 'false',
  );
}

const String _dappBridgeDemoHtmlTemplate = r'''<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>XONOVO Bridge Demo</title>
  <style>
    body {
      font-family: -apple-system, BlinkMacSystemFont, Segoe UI, sans-serif;
      margin: 0;
      padding: 16px;
      background: #f5f8ff;
      color: #18212f;
    }
    h1 {
      margin: 0 0 12px 0;
      font-size: 20px;
    }
    .row {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
      margin-bottom: 12px;
    }
    button {
      border: 0;
      border-radius: 10px;
      background: #1957ff;
      color: #fff;
      padding: 8px 12px;
      cursor: pointer;
    }
    #log {
      background: #0f1726;
      color: #d9e5ff;
      padding: 12px;
      border-radius: 10px;
      height: 56vh;
      overflow: auto;
      white-space: pre-wrap;
      margin: 0;
      font-size: 12px;
      line-height: 1.45;
    }
  </style>
</head>
<body>
  <h1>XONOVO Wallet Bridge Demo</h1>
  <div class="row">
    <button id="btn-connect">connect()</button>
    <button id="btn-cap">getCapabilities()</button>
    <button id="btn-sign">signMessage()</button>
    <button id="btn-send">sendTransaction()</button>
    <button id="btn-smoke">run smoke</button>
    <button id="btn-clear">clear log</button>
  </div>
  <pre id="log"></pre>
  <script>
    const AUTO_RUN_SMOKE = __XONOVO_AUTO_RUN_SMOKE__;
    const logEl = document.getElementById('log');
    let walletReady = false;
    let smokeStarted = false;

    function log(label, payload) {
      const line = '[' + new Date().toISOString() + '] ' + label +
        (payload === undefined ? '' : ' ' + JSON.stringify(payload));
      logEl.textContent += line + '\n';
      logEl.scrollTop = logEl.scrollHeight;
    }

    function bindWalletEvents() {
      if (!window.xonovoWallet || walletReady) {
        return;
      }
      walletReady = true;
      log('bridge.injected');
      window.xonovoWallet.on('walletReady', (event) => log('event.walletReady', event));
      window.xonovoWallet.on('accountChanged', (event) => log('event.accountChanged', event));
      window.xonovoWallet.on('chainChanged', (event) => log('event.chainChanged', event));
      window.xonovoWallet.on('capabilitiesChanged', (event) => log('event.capabilitiesChanged', event));
      window.xonovoWallet.on('walletError', (event) => log('event.walletError', event));
    }

    const timer = setInterval(() => {
      bindWalletEvents();
      if (walletReady) {
        clearInterval(timer);
      }
    }, 200);

    async function callBridge(name, fn) {
      try {
        const result = await fn();
        log('ok.' + name, result);
        return { ok: true, result };
      } catch (error) {
        log('err.' + name, error);
        return { ok: false, error };
      }
    }

    async function runSmoke() {
      if (smokeStarted) {
        log('smoke.skipped', { reason: 'already_running' });
        return;
      }
      smokeStarted = true;
      const steps = [];
      log('smoke.begin');

      const cap = await callBridge('smoke.getCapabilities', () => window.xonovoWallet.getCapabilities());
      steps.push({
        name: 'getCapabilities',
        ok: cap.ok && cap.result && Array.isArray(cap.result.methods),
      });

      const conn = await callBridge('smoke.connect', () => window.xonovoWallet.connect());
      steps.push({
        name: 'connect',
        ok: conn.ok && conn.result && conn.result.connected === true,
      });

      const passed = steps.every((step) => step.ok === true);
      const summary = { mode: 'quick', passed, steps };
      log('smoke.summary', summary);
      smokeStarted = false;
      return summary;
    }

    document.getElementById('btn-connect').onclick = () => {
      callBridge('connect', () => window.xonovoWallet.connect());
    };
    document.getElementById('btn-cap').onclick = () => {
      callBridge('getCapabilities', () => window.xonovoWallet.getCapabilities());
    };
    document.getElementById('btn-sign').onclick = () => {
      callBridge('signMessage', () => window.xonovoWallet.signMessage({
        message: 'Sign in to XONOVO wallet demo'
      }));
    };
    document.getElementById('btn-send').onclick = () => {
      callBridge('sendTransaction', () => window.xonovoWallet.sendTransaction({
        to: '0x1111111111111111111111111111111111111111',
        amount: '0.01',
        domain: 'evm_plugin',
        chain: '1',
        standard: 'native',
        assetId: 'NOVO',
        memo: 'demo'
      }));
    };
    document.getElementById('btn-smoke').onclick = () => {
      runSmoke();
    };
    document.getElementById('btn-clear').onclick = () => {
      logEl.textContent = '';
    };

    log('demo.page.ready', { autoRunSmoke: AUTO_RUN_SMOKE });
    if (AUTO_RUN_SMOKE) {
      const autoTimer = setInterval(() => {
        if (!window.xonovoWallet) {
          return;
        }
        clearInterval(autoTimer);
        runSmoke();
      }, 250);
    }
  </script>
</body>
</html>
''';
