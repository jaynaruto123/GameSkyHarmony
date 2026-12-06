import router from '@ohos.router';
import webview from '@ohos.web.webview';
import { ThemeColor } from '../utils/UIUtils';
import { HistoryService } from '../utils/HistoryService';
import { WebUtil } from '../utils/WebUtil';

/**
 * 视频攻略播放页
 * 两种播放模式：
 *  1) 原生 Video 组件：播放自托管 MP4/HLS 直链（videoUrl 非空时）
 *  2) WebView：加载 B站/优酷移动端播放器（embedUrl），其 H5 播放器自适应且含完整控制
 *
 * 验证结论：游民星空视频攻略为「图文 + 第三方平台嵌入」，视频托管在 B站/优酷，
 * 无站点自托管直链，因此默认走 WebView 模式；Video 组件模式作为直链视频的通用能力保留。
 */
@Entry
@Component
struct VideoPlayerPage {
  @State title: string = '';
  @State cover: string = '';
  @State videoUrl: string = '';
  @State embedUrl: string = '';
  @State source: string = '';
  @State useNative: boolean = false;
  @State playError: boolean = false;
  @StorageProp('isDark') isDark: boolean = false;

  private controller: VideoController = new VideoController();
  private webController: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    // UA 已在 EntryAbility 全局设置，页面级 setCustomUserAgent 会触发 WebView 重载。
    const params = router.getParams() as Record<string, string>;
    if (params) {
      this.title = params.title || '';
      this.cover = params.cover || '';
      this.videoUrl = params.videoUrl || '';
      this.embedUrl = params.embedUrl || '';
      this.source = params.source || '';
    }
    // 有直链则优先原生播放，否则 WebView
    this.useNative = this.videoUrl.length > 0;
    // 记录浏览历史（按账号隔离）
    if (this.title) {
      HistoryService.addBrowseHistory({
        url: this.embedUrl || this.videoUrl || ('video:' + this.title),
        title: this.title,
        cover: this.cover,
        type: 'video',
        extra: this.source || '视频攻略',
        timestamp: Date.now(),
      });
    }
  }

  build() {
    Column() {
      // 顶部栏
      Row() {
        Image($r('sys.media.ohos_ic_public_arrow_left'))
          .width(20).height(20).fillColor(ThemeColor.TEXT1)
          .onClick(() => router.back())
        Text('视频攻略')
          .fontSize(17).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Medium)
          .margin({ left: 8 })
        Blank()
        if (this.videoUrl) {
          Text(this.useNative ? '网页' : '原生')
            .fontSize(13).fontColor(ThemeColor.BRAND)
            .onClick(() => { this.useNative = !this.useNative; this.playError = false; })
        }
      }
      .width('100%')
      .height(56)
      .padding({ left: 16, right: 16 })
      .backgroundColor(ThemeColor.BG_CARD)

      // 播放区
      if (this.useNative && this.videoUrl) {
        Column() {
          Video({
            src: this.videoUrl,
            previewUri: this.cover,
            controller: this.controller
          })
            .width('100%')
            .height(260)
            .controls(true)
            .autoPlay(false)
            .objectFit(ImageFit.Contain)
            .onError(() => { this.playError = true; })
          if (this.playError) {
            Text('视频加载失败，可尝试切换网页播放')
              .fontSize(13).fontColor(ThemeColor.TEXT3)
              .margin({ top: 8 })
          }
        }
        .width('100%')
      } else {
        Web({
          src: WebUtil.decorateIfGamersky(this.embedUrl, this.isDark),
          controller: this.webController
        })
          .width('100%')
          .height(260)
          .domStorageAccess(true)
          .javaScriptAccess(true)
          .imageAccess(true)
          .mixedMode(MixedMode.All)
      }

      // 标题与说明
      Scroll() {
        Column({ space: 12 }) {
          Text(this.title)
            .fontSize(18).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Bold)
            .alignSelf(ItemAlign.Start)
          Row({ space: 8 }) {
            Text(this.source || '视频')
              .fontSize(11).fontColor(ThemeColor.BRAND)
              .backgroundColor(ThemeColor.BRAND_LIGHT)
              .borderRadius(3).padding({ left: 6, right: 6, top: 2, bottom: 2 })
            Text('游民星空视频攻略')
              .fontSize(12).fontColor(ThemeColor.TEXT3)
          }.alignSelf(ItemAlign.Start)

          Text('播放说明')
            .fontSize(15).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Medium)
            .alignSelf(ItemAlign.Start).margin({ top: 8 })
          Text(this.useNative
            ? '当前使用鸿蒙原生 Video 组件播放直链视频，支持 MP4 / HLS 格式，可拖动进度、全屏。'
            : '当前使用 WebView 加载游民星空视频攻略原文，页面内 gsVideo 会渲染视频播放器（B站/优酷），功能完整。这是 Android 版采用的相同方式。')
            .fontSize(13).fontColor(ThemeColor.TEXT2).lineHeight(22)
            .alignSelf(ItemAlign.Start)
        }
        .width('100%')
        .padding(16)
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(ThemeColor.BG_PAGE)
  }
}
