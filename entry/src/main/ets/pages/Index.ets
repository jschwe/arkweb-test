import { webview } from '@kit.ArkWeb';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;

@Entry
@Component
struct Index {
  @StorageLink('startUrl') @Watch('onStartUrlChanged') startUrl: string = 'about:blank';
  @State urlBar: string = 'about:blank';
  @State currentUrl: string = 'about:blank';
  @State progress: number = 100;
  private controllerReady: boolean = false;
  private controller: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    if (this.startUrl.length > 0) {
      this.urlBar = this.startUrl;
      this.currentUrl = this.startUrl;
    }
  }

  onStartUrlChanged(): void {
    if (this.startUrl.length === 0 || this.startUrl === this.currentUrl) {
      return;
    }
    this.urlBar = this.startUrl;
    this.currentUrl = this.startUrl;
    if (this.controllerReady) {
      try {
        this.controller.loadUrl(this.startUrl);
      } catch (err) {
        const e = err as BusinessError;
        hilog.error(DOMAIN, 'arkwebtest', 'loadUrl failed: %{public}d %{public}s', e.code, e.message);
      }
    }
  }

  private navigate(url: string): void {
    if (url.length === 0) {
      return;
    }
    this.currentUrl = url;
    if (!this.controllerReady) {
      return;
    }
    try {
      this.controller.loadUrl(url);
    } catch (err) {
      const e = err as BusinessError;
      hilog.error(DOMAIN, 'arkwebtest', 'loadUrl failed: %{public}d %{public}s', e.code, e.message);
    }
  }

  build() {
    Column() {
      Row({ space: 4 }) {
        Button('<')
          .onClick(() => {
            if (!this.controllerReady) return;
            try {
              if (this.controller.accessBackward()) {
                this.controller.backward();
              }
            } catch (_) { /* ignore */ }
          })
          .width(40)
        Button('>')
          .onClick(() => {
            if (!this.controllerReady) return;
            try {
              if (this.controller.accessForward()) {
                this.controller.forward();
              }
            } catch (_) { /* ignore */ }
          })
          .width(40)
        TextInput({ text: this.urlBar })
          .layoutWeight(1)
          .onChange((value: string) => {
            this.urlBar = value;
          })
          .onSubmit(() => {
            this.navigate(this.urlBar);
          })
        Button('Go')
          .onClick(() => {
            this.navigate(this.urlBar);
          })
          .width(50)
        Button('R')
          .onClick(() => {
            if (!this.controllerReady) return;
            try {
              this.controller.refresh();
            } catch (_) { /* ignore */ }
          })
          .width(40)
      }
      .width('100%')
      .padding(8)

      if (this.progress < 100) {
        Progress({ value: this.progress, total: 100 })
          .width('100%')
          .height(2)
      }

      Web({ src: this.currentUrl, controller: this.controller })
        .javaScriptAccess(true)
        .domStorageAccess(true)
        .mixedMode(MixedMode.All)
        .onControllerAttached(() => {
          this.controllerReady = true;
          hilog.info(DOMAIN, 'arkwebtest', 'controllerAttached, navigating to %{public}s', this.currentUrl);
          if (this.currentUrl.length > 0) {
            try {
              this.controller.loadUrl(this.currentUrl);
            } catch (err) {
              const e = err as BusinessError;
              hilog.error(DOMAIN, 'arkwebtest', 'initial loadUrl failed: %{public}d %{public}s', e.code, e.message);
            }
          }
        })
        .onProgressChange((event) => {
          if (event !== undefined) {
            this.progress = event.newProgress;
          }
        })
        .onPageBegin((event) => {
          if (event !== undefined) {
            this.urlBar = event.url;
          }
        })
        .onPageEnd((event) => {
          if (event !== undefined) {
            this.urlBar = event.url;
            this.progress = 100;
          }
        })
        .layoutWeight(1)
        .width('100%')
    }
    .width('100%')
    .height('100%')
  }
}
