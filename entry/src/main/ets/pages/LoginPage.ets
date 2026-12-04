import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { AuthService, AuthResult } from '../utils/AuthService';
import { ThemeColor } from '../utils/UIUtils';

/**
 * 登录页 - 对齐 Android 版 activity_login.xml
 * 两种登录方式：
 *  1) 验证码登录（真实接口）：手机号 → 短信验证码 → LoginBySMS → Set-Cookie，历史同步服务端
 *  2) 密码登录（本地兜底）：手机号 + 密码注册/登录，仅本机历史隔离
 * 真机收不到短信或在线接口失败时，可切换到密码登录用本地账号。
 */
@Entry
@Component
struct LoginPage {
  /** 0=验证码登录(真实) 1=密码登录(本地) */
  @State mode: number = 0;
  @State isRegister: boolean = false;
  @State phone: string = '';
  @State password: string = '';
  @State code: string = '';
  @State agreed: boolean = false;
  @State busy: boolean = false;
  @State countdown: number = 0;

  private timerId: number = -1;

  aboutToDisappear(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
    }
  }

  /** 获取验证码（真实接口） */
  private async sendCode(): Promise<void> {
    if (!/^1\d{10}$/.test(this.phone.trim())) {
      promptAction.showToast({ message: '请输入正确的 11 位手机号' });
      return;
    }
    if (this.countdown > 0) {
      return;
    }
    this.busy = true;
    const result: AuthResult = await AuthService.sendCode(this.phone);
    this.busy = false;
    promptAction.showToast({ message: result.message });
    if (result.ok) {
      this.countdown = 60;
      this.timerId = setInterval(() => {
        this.countdown -= 1;
        if (this.countdown <= 0 && this.timerId !== -1) {
          clearInterval(this.timerId);
          this.timerId = -1;
        }
      }, 1000);
    }
  }

  private checkAgreed(): boolean {
    if (!this.agreed) {
      promptAction.showToast({ message: '请先阅读并同意用户协议' });
      return false;
    }
    return true;
  }

  /** 验证码登录（真实） */
  private async submitCodeLogin(): Promise<void> {
    if (!/^1\d{10}$/.test(this.phone.trim())) {
      promptAction.showToast({ message: '请输入正确的 11 位手机号' });
      return;
    }
    if (this.code.trim().length < 4) {
      promptAction.showToast({ message: '请输入短信验证码' });
      return;
    }
    if (!this.checkAgreed()) {
      return;
    }
    this.busy = true;
    const installTime = Date.now();
    const result: AuthResult = await AuthService.loginOnline(this.phone, this.code, installTime);
    this.busy = false;
    promptAction.showToast({ message: result.message });
    if (result.ok) {
      router.back();
    }
  }

  /** 本地账号登录/注册（兜底） */
  private async submitLocal(): Promise<void> {
    if (!this.phone.trim() || !this.password) {
      promptAction.showToast({ message: '请填写手机号和密码' });
      return;
    }
    if (!this.checkAgreed()) {
      return;
    }
    this.busy = true;
    const result: AuthResult = this.isRegister
      ? await AuthService.register(this.phone, this.password)
      : await AuthService.loginLocal(this.phone, this.password);
    this.busy = false;
    promptAction.showToast({ message: result.message });
    if (result.ok) {
      router.back();
    }
  }

  private submit(): void {
    if (this.mode === 0) {
      this.submitCodeLogin();
    } else {
      this.submitLocal();
    }
  }

  private guestEnter(): void {
    router.back();
  }

  build() {
    Column() {
      // 顶部返回 + 标题
      Row() {
        Image($r('sys.media.ohos_ic_public_arrow_left'))
          .width(22).height(22).fillColor(ThemeColor.TEXT1)
          .onClick(() => router.back())
        Text('账号登录')
          .fontSize(18).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Medium)
          .margin({ left: 8 })
      }
      .width('100%').height(56).padding({ left: 16, right: 16 })

      // Logo 区
      Column({ space: 10 }) {
        Column() {
          Text('游').fontSize(38).fontColor(ThemeColor.WHITE).fontWeight(FontWeight.Bolder)
        }
        .width(76).height(76).borderRadius(18)
        .backgroundColor(ThemeColor.BRAND)
        .justifyContent(FlexAlign.Center)
        Text('游民星空').fontSize(20).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Bold)
        Text('登录后可在多设备查看你的查攻略历史').fontSize(12).fontColor(ThemeColor.TEXT3)
      }
      .width('100%').padding({ top: 24, bottom: 16 })

      // 登录方式切换
      Row({ space: 24 }) {
        Column() {
          Text('验证码登录').fontSize(15)
            .fontColor(this.mode === 0 ? ThemeColor.BRAND : ThemeColor.TEXT3)
            .fontWeight(this.mode === 0 ? FontWeight.Bold : FontWeight.Normal)
          if (this.mode === 0) {
            Column().width(24).height(2).backgroundColor(ThemeColor.BRAND).margin({ top: 4 })
          }
        }.onClick(() => { this.mode = 0; })
        Column() {
          Text('密码登录').fontSize(15)
            .fontColor(this.mode === 1 ? ThemeColor.BRAND : ThemeColor.TEXT3)
            .fontWeight(this.mode === 1 ? FontWeight.Bold : FontWeight.Normal)
          if (this.mode === 1) {
            Column().width(24).height(2).backgroundColor(ThemeColor.BRAND).margin({ top: 4 })
          }
        }.onClick(() => { this.mode = 1; })
      }
      .width('100%').justifyContent(FlexAlign.Center).margin({ bottom: 16 })

      // 输入区
      Column({ space: 16 }) {
        Row() {
          Text('+86').fontSize(15).fontColor(ThemeColor.TEXT1)
          TextInput({ placeholder: '请输入手机号', text: this.phone })
            .fontSize(15).fontColor(ThemeColor.TEXT1).placeholderColor(ThemeColor.TEXT3)
            .backgroundColor(Color.Transparent).borderRadius(0)
            .layoutWeight(1).height(44).margin({ left: 12 })
            .maxLength(11)
            .onChange((value: string) => { this.phone = value; })
        }
        .width('100%').height(46)
        .border({ width: { bottom: 1 }, color: ThemeColor.DIVIDER })

        if (this.mode === 0) {
          // 验证码输入 + 获取验证码
          Row() {
            TextInput({ placeholder: '请输入短信验证码', text: this.code })
              .fontSize(15).fontColor(ThemeColor.TEXT1).placeholderColor(ThemeColor.TEXT3)
              .backgroundColor(Color.Transparent).borderRadius(0)
              .layoutWeight(1).height(44)
              .maxLength(6)
              .onChange((value: string) => { this.code = value; })
              .onSubmit(() => this.submit())
            Text(this.countdown > 0 ? `${this.countdown}s 后重发` : '获取验证码')
              .fontSize(13)
              .fontColor(this.countdown > 0 ? ThemeColor.TEXT3 : ThemeColor.BRAND)
              .onClick(() => this.sendCode())
          }
          .width('100%').height(46)
          .border({ width: { bottom: 1 }, color: ThemeColor.DIVIDER })
          Text('验证码由游民星空服务器发送，真机可正常接收')
            .fontSize(11).fontColor(ThemeColor.TEXT3).alignSelf(ItemAlign.Start)
        } else {
          Row() {
            TextInput({ placeholder: this.isRegister ? '请设置密码（至少6位）' : '请输入密码', text: this.password })
              .fontSize(15).fontColor(ThemeColor.TEXT1).placeholderColor(ThemeColor.TEXT3)
              .backgroundColor(Color.Transparent).borderRadius(0)
              .layoutWeight(1).height(44)
              .type(InputType.Password)
              .onChange((value: string) => { this.password = value; })
              .onSubmit(() => this.submit())
          }
          .width('100%').height(46)
          .border({ width: { bottom: 1 }, color: ThemeColor.DIVIDER })
          Text('密码登录为本地账号，历史仅存本机，用于无网络时兜底')
            .fontSize(11).fontColor(ThemeColor.TEXT3).alignSelf(ItemAlign.Start)
        }
      }
      .width('100%').padding({ left: 24, right: 24 })

      // 协议勾选
      Row({ space: 8 }) {
        Stack() {
          if (this.agreed) {
            Text('✓').fontSize(12).fontColor(ThemeColor.WHITE)
          }
        }
        .width(18).height(18).borderRadius(3)
        .backgroundColor(this.agreed ? ThemeColor.BRAND : Color.Transparent)
        .border({ width: 1, color: this.agreed ? ThemeColor.BRAND : ThemeColor.TEXT3 })
        .onClick(() => { this.agreed = !this.agreed; })
        Text('我已阅读并同意').fontSize(12).fontColor(ThemeColor.TEXT3)
          .onClick(() => { this.agreed = !this.agreed; })
        Text('《用户协议与隐私政策》').fontSize(12).fontColor(ThemeColor.BRAND)
          .onClick(() => { this.agreed = !this.agreed; })
      }
      .width('100%').padding({ left: 24, right: 24, top: 14 })

      // 提交按钮
      Button(this.busy ? '请稍候...' : (this.mode === 1 && this.isRegister ? '注册并登录' : '登录'))
        .fontSize(16).fontColor(ThemeColor.WHITE)
        .width('calc(100% - 48vp)').height(46)
        .backgroundColor(ThemeColor.BRAND).borderRadius(23)
        .margin({ top: 20 })
        .enabled(!this.busy)
        .onClick(() => this.submit())

      // 密码模式下显示注册/登录切换
      if (this.mode === 1) {
        Row() {
          Text(this.isRegister ? '已有账号？去登录' : '没有账号？去注册')
            .fontSize(14).fontColor(ThemeColor.BRAND)
            .onClick(() => { this.isRegister = !this.isRegister; })
        }
        .width('100%').justifyContent(FlexAlign.Center).margin({ top: 14 })
      }

      Row() {
        Text('以游客身份继续')
          .fontSize(13).fontColor(ThemeColor.TEXT3)
          .onClick(() => this.guestEnter())
      }
      .width('100%').justifyContent(FlexAlign.Center).margin({ top: 20 })
    }
    .width('100%').height('100%')
    .backgroundColor(ThemeColor.BG_PAGE)
  }
}
