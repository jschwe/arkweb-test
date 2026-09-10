import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

const DOMAIN = 0x0000;
const DEFAULT_URL = 'about:blank';

/// Flatten `aa start`'s want parameters into plain key/value pairs.
///
/// `--psn=<key>` — the form servoperf emits — creates a parameter whose *name*
/// is everything after the `=` and whose value is null, so a launch argument
/// like `--psn=--chrome=none` arrives as the key `--chrome=none` rather than
/// as `--chrome` with the value `none`. Reading `params['--chrome']` finds
/// nothing and the flag is silently ignored. (`--ps <key> <value>`, which the
/// pytest suite uses, does produce a real string value.)
///
/// So: split every key on its first `=`, and keep valued parameters as they
/// are. A key with no `=` maps to the empty string, which still reads as
/// present for the presence-only flags.
function normalizeParams(raw: Record<string, Object>): Record<string, string> {
  const out: Record<string, string> = {};
  for (const key of Object.keys(raw)) {
    const value = raw[key];
    if (typeof value === 'string' && value.length > 0) {
      out[key] = value;
      continue;
    }
    const eq = key.indexOf('=');
    if (eq > 0) {
      out[key.substring(0, eq)] = key.substring(eq + 1);
    } else {
      out[key] = '';
    }
  }
  return out;
}

export default class EntryAbility extends UIAbility {
  // Which page to load at startup, chosen by the `page` launch parameter (see `resolvePage`).
  // Defaults to the single-webview browser so existing (servoperf) launches are unaffected.
  private targetPage: string = 'pages/Index';

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
    this.targetPage = this.resolvePage(want);
    this.applyStartUrl(want);
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
  }

  // `--ps page tabs|split` selects a multi-webview test page; anything else is the browser.
  // Page switching after launch is done in-app (nav buttons) or by force-stop + relaunch.
  private resolvePage(want: Want): string {
    if (want.parameters !== undefined) {
      const params = want.parameters as Record<string, Object>;
      const page = params['page'];
      if (typeof page === 'string') {
        if (page === 'tabs') {
          return 'pages/TabsPage';
        }
        if (page === 'split') {
          return 'pages/SplitPage';
        }
        if (page === 'dialog') {
          return 'pages/DialogPage';
        }
        if (page === 'controller') {
          return 'pages/ControllerPage';
        }
      }
    }
    return 'pages/Index';
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.applyStartUrl(want);
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onNewWant');
  }

  private applyStartUrl(want: Want): void {
    let url: string = '';
    let proxyUri: string = '';
    let ignoreCertErrors: boolean = false;
    let showChrome: boolean = true;
    if (typeof want.uri === 'string' && want.uri.length > 0) {
      url = want.uri;
    }
    if (want.parameters !== undefined) {
      const params = normalizeParams(want.parameters as Record<string, Object>);
      if (url.length === 0) {
        const candidate = params['--url'];
        if (candidate !== undefined && candidate.length > 0) {
          url = candidate;
        }
      }
      // `--proxy-uri=http://host:port` — Index.ets calls
      // webview.ProxyController.applyProxyOverride before loadUrl. Used by
      // servoperf's wpr-replay path for the arkweb engine.
      const proxy = params['--proxy-uri'];
      if (proxy !== undefined && proxy.length > 0) {
        proxyUri = proxy;
      }
      // `--ignore-certificate-errors` (presence-detected). When set,
      // `onSslErrorEventReceive` auto-confirms self-signed cert errors,
      // needed for WPR replay's per-host leaf certs.
      if (params['--ignore-certificate-errors'] !== undefined) {
        ignoreCertErrors = true;
      }
      // `--chrome=none` or `--ps chrome none` hides the app's own toolbar so
      // the Web component fills the window. Measurements want the web content
      // alone: the toolbar costs ArkUI layout on every frame and, more
      // importantly, shrinks the viewport, which changes how much the page has
      // to lay out.
      const chrome = params['--chrome'] ?? params['chrome'];
      if (chrome === 'none' || chrome === 'false' || chrome === '0') {
        showChrome = false;
      }
    }
    if (url.length === 0) {
      url = DEFAULT_URL;
    }
    AppStorage.setOrCreate<string>('startUrl', url);
    AppStorage.setOrCreate<string>('proxyUri', proxyUri);
    AppStorage.setOrCreate<boolean>('ignoreCertErrors', ignoreCertErrors);
    AppStorage.setOrCreate<boolean>('showChrome', showChrome);
    hilog.info(DOMAIN, 'testTag',
      'startUrl=%{public}s proxy=%{public}s ignoreCertErrors=%{public}s showChrome=%{public}s',
      url, proxyUri.length > 0 ? proxyUri : '<none>', `${ignoreCertErrors}`, `${showChrome}`);
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    windowStage.loadContent(this.targetPage, (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading %{public}s', this.targetPage);
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}
