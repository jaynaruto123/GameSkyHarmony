import UIAbility from '@ohos.app.ability.UIAbility';
import hilog from '@ohos.hilog';
import window from '@ohos.window';
import AbilityConstant from '@ohos.app.ability.AbilityConstant';
import Want from '@ohos.app.ability.Want';
import { Configuration, ConfigurationConstant } from '@kit.AbilityKit';
import webview from '@ohos.web.webview';
import { AuthService } from '../utils/AuthService';
import { HistoryService } from '../utils/HistoryService';
import { WebUtil } from '../utils/WebUtil';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x0000, 'GameSky', '%{public}s', 'Ability onCreate');
    // 全局设置 APP 内嵌 UA（应用级，一次生效，不在页面 onControllerAttached 里调用，
    // 否则 setCustomUserAgent 会触发 WebView 重载，导致"先显示后空白"）。
    try {
      webview.WebviewController.setAppCustomUserAgent(WebUtil.GAMERSKY_UA);
    } catch (err) {
      hilog.error(0x0000, 'GameSky', 'setAppCustomUserAgent failed: %{public}s', JSON.stringify(err));
    }
    // 初始化深色模式状态（跟随系统）
    this.updateColorMode(this.context.config.colorMode ?? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
    // 初始化账号与历史服务（本地偏好存储，异步），并校验在线登录态是否仍有效
    AuthService.init(this.context).then(() => {
      return HistoryService.init(this.context);
    }).then(() => {
      return AuthService.verifyOnlineSession();
    }).then(() => {
      hilog.info(0x0000, 'GameSky', '%{public}s', 'Auth/History service initialized');
    }).catch((err: Error) => {
      hilog.error(0x0000, 'GameSky', 'Auth/History init failed: %{public}s', JSON.stringify(err));
    });
  }

  /** 系统配置变化（深浅色切换）时写入 AppStorage，供页面与 WebView 感知 */
  onConfigurationUpdate(newConfig: Configuration): void {
    hilog.info(0x0000, 'GameSky', 'onConfigurationUpdate colorMode=%{public}d', newConfig.colorMode);
    this.updateColorMode(newConfig.colorMode ?? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
  }

  private updateColorMode(colorMode: ConfigurationConstant.ColorMode): void {
    const isDark = colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    AppStorage.setOrCreate('isDark', isDark);
    // 同步状态栏/导航栏配色，避免深色页面配白色状态栏的割裂感
    try {
      const win = window.getLastWindow(this.context);
      win.then((w: window.Window) => {
        w.setWindowLayoutFullScreen(false);
        const barProps: window.SystemBarProperties = {
          statusBarColor: isDark ? '#191919' : '#FFFFFF',
          navigationBarColor: isDark ? '#191919' : '#FFFFFF',
        };
        w.setWindowSystemBarProperties(barProps);
      }).catch((err: Error) => {
        hilog.error(0x0000, 'GameSky', 'setWindowSystemBarProperties failed: %{public}s', JSON.stringify(err));
      });
    } catch (err) {
      hilog.error(0x0000, 'GameSky', 'updateColorMode error: %{public}s', JSON.stringify(err));
    }
  }

  onDestroy(): void {
    hilog.info(0x0000, 'GameSky', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(0x0000, 'GameSky', '%{public}s', 'Ability onWindowStageCreate');
    windowStage.loadContent('pages/Index', (err, data) => {
      if (err.code) {
        hilog.error(0x0000, 'GameSky', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(0x0000, 'GameSky', 'Succeeded in loading the content. Data: %{public}s', JSON.stringify(data));
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(0x0000, 'GameSky', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(0x0000, 'GameSky', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(0x0000, 'GameSky', '%{public}s', 'Ability onBackground');
  }
}
