import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import bundleManager from '@ohos.bundle.bundleManager';
import { UserSession } from '../model/Models';
import { AuthService } from '../utils/AuthService';
import { ThemeColor } from '../utils/UIUtils';

/**
 * 个人中心页
 * 显示登录状态、查攻略历史入口、退出登录。
 * 会话通过 AppStorage('session') 响应式感知登录/退出。
 */
@Entry
@Component
struct MinePage {
  @StorageProp('session') session: UserSession = { loggedIn: false, phone: '', nickname: '', source: 'guest', cookie: '', userId: '', avatar: '' };
  @State appVersion: string = '1.0.4';

  aboutToAppear(): void {
    // 运行时读取应用真实版本（app.json5 的 versionName），避免"关于"里版本号滞后。
    try {
      const info = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION);
      const v: string = info.versionName;
      if (v && v.length > 0) {
        this.appVersion = v;
      }
    } catch (err) {
      // 读取失败保留默认值
    }
  }

  private goLogin(): void {
    router.pushUrl({ url: 'pages/LoginPage' });
  }

  private goHistory(): void {
    router.pushUrl({ url: 'pages/HistoryPage' });
  }

  private async logout(): Promise<void> {
    try {
      const cancelBtn: promptAction.Button = { text: '取消', color: '#666666' };
      const okBtn: promptAction.Button = { text: '确定', color: '#EB413D' };
      const options: promptAction.ShowDialogOptions = {
        title: '退出登录',
        message: '退出后该账号的历史仍会保留，重新登录即可查看。确定退出？',
        buttons: [cancelBtn, okBtn],
      };
      const response: promptAction.ShowDialogSuccessResponse = await promptAction.showDialog(options);
      if (response.index === 1) {
        await AuthService.logout();
        promptAction.showToast({ message: '已退出登录' });
      }
    } catch (err) {
      // 用户取消或异常，忽略
    }
  }

  @Builder
  UserHeader() {
    Column({ space: 10 }) {
      Column() {
        Text(this.session.loggedIn ? this.session.nickname.charAt(0).toUpperCase() : '游')
          .fontSize(34).fontColor(ThemeColor.WHITE).fontWeight(FontWeight.Bolder)
      }
      .width(72).height(72).borderRadius(36)
      .backgroundColor(ThemeColor.BRAND)
      .justifyContent(FlexAlign.Center)

      if (this.session.loggedIn) {
        Text(this.session.nickname).fontSize(18).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Bold)
        Row({ space: 8 }) {
          Text(this.maskPhone(this.session.phone)).fontSize(12).fontColor(ThemeColor.TEXT3)
          Text(this.session.source === 'online' ? '● 在线账号 · 历史云同步' : '● 本地账号 · 仅本机')
            .fontSize(10)
            .fontColor(this.session.source === 'online' ? '#4CAF50' : ThemeColor.TEXT3)
        }
      } else {
        Text('未登录').fontSize(18).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Bold)
        Text('登录后可查看你的查攻略历史').fontSize(12).fontColor(ThemeColor.TEXT3)
      }
    }
    .width('100%').padding({ top: 28, bottom: 28 })
    .backgroundColor(ThemeColor.BG_CARD)
  }

  private maskPhone(phone: string): string {
    if (phone.length === 11) {
      return phone.substring(0, 3) + '****' + phone.substring(7);
    }
    return phone;
  }

  @Builder
  ActionRow(iconText: string, label: string, sub: string, onClick: () => void) {
    Row({ space: 12 }) {
      Text(iconText).fontSize(18).fontColor(ThemeColor.BRAND).width(28).textAlign(TextAlign.Center)
      Column({ space: 2 }) {
        Text(label).fontSize(15).fontColor(ThemeColor.TEXT1)
        Text(sub).fontSize(11).fontColor(ThemeColor.TEXT3)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Image($r('sys.media.ohos_ic_public_arrow_right'))
        .width(16).height(16).fillColor(ThemeColor.TEXT3)
    }
    .width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .backgroundColor(ThemeColor.BG_CARD)
    .onClick(onClick)
  }

  build() {
    Column() {
      // 顶部栏
      Row() {
        Image($r('sys.media.ohos_ic_public_arrow_left'))
          .width(20).height(20).fillColor(ThemeColor.TEXT1)
          .onClick(() => router.back())
        Text('我的').fontSize(17).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Medium).margin({ left: 8 })
      }
      .width('100%').height(56).padding({ left: 16, right: 16 })
      .backgroundColor(ThemeColor.BG_CARD)

      Scroll() {
        Column({ space: 12 }) {
          this.UserHeader()

          if (!this.session.loggedIn) {
            Button('登录 / 注册')
              .fontSize(16).fontColor(ThemeColor.WHITE)
              .width('calc(100% - 48vp)').height(44)
              .backgroundColor(ThemeColor.BRAND).borderRadius(22)
              .onClick(() => this.goLogin())
          }

          Column({ space: 0 }) {
            this.ActionRow('史', '查攻略历史', '搜索记录 + 浏览过的攻略', () => this.goHistory())
          }
          .width('100%').borderRadius(10).clip(true)

          Column({ space: 0 }) {
            this.ActionRow('说', '关于游民星空', '鸿蒙版 · 攻略查询', () => {
              promptAction.showToast({ message: '游民星空鸿蒙版 v' + this.appVersion });
            })
          }
          .width('100%').borderRadius(10).clip(true)

          if (this.session.loggedIn) {
            Button('退出登录')
              .fontSize(15).fontColor(ThemeColor.BRAND)
              .width('calc(100% - 48vp)').height(44)
              .backgroundColor(ThemeColor.BG_CARD).borderRadius(22)
              .margin({ top: 8 })
              .onClick(() => this.logout())
          }

          Text('历史记录仅保存在本机，按账号隔离').fontSize(11).fontColor(ThemeColor.TEXT3)
            .margin({ top: 12 })
        }
        .width('100%').padding({ left: 16, right: 16, top: 16, bottom: 24 })
      }.layoutWeight(1)
    }
    .width('100%').height('100%').backgroundColor(ThemeColor.BG_PAGE)
  }
}
