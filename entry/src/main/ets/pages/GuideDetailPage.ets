import router from '@ohos.router';
import webview from '@ohos.web.webview';
import { Article, ArticleDetail, ArticlePage, AttrItem } from '../model/Models';
import { GameRepository } from '../data/GameRepository';
import { ThemeColor } from '../utils/UIUtils';
import { HistoryService } from '../utils/HistoryService';
import { WebUtil } from '../utils/WebUtil';

/**
 * 攻略文章详情页 - 对齐 Android 版图文攻略页
 * 标题 + 元信息 + 导语 + 分页目录浮层 + 正文 + 属性表 + 上下页
 * 可切换 WebView 查看原文
 */
@Entry
@Component
struct GuideDetailPage {
  @State title: string = '';
  @State cover: string = '';
  @State url: string = '';
  @State detail: ArticleDetail | undefined = undefined;
  @State currentPage: number = 1;
  @State showCatalog: boolean = false;
  // 默认加载真实 H5 原文（与 APK 行为一致）；切换到离线条目用本地结构化正文
  @State showWeb: boolean = true;
  @StorageProp('isDark') webIsDark: boolean = false;
  private webController: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    WebUtil.applyUserAgent(this.webController);
    const params = router.getParams() as Record<string, string>;
    if (params) {
      this.title = params.title || '';
      this.cover = params.cover || '';
      this.url = params.url || '';
    }
    const article: Article = { title: this.title, cover: this.cover, url: this.url };
    this.detail = GameRepository.getArticleDetail(article);
    // 记录浏览历史（按账号隔离）；url 为空时用标题构造唯一 key
    if (this.title) {
      HistoryService.addBrowseHistory({
        url: this.url || ('article:' + this.title),
        title: this.title,
        cover: this.cover,
        type: 'article',
        extra: '图文攻略',
        timestamp: Date.now(),
      });
    }
  }

  /** 返回键：WebView 有内部历史时先回退，避免直接退出页面 */
  onBackPress(): boolean {
    if (this.showWeb && this.url) {
      try {
        if (this.webController.accessBackward()) {
          return true;
        }
      } catch (err) {
        // 忽略
      }
    }
    return false;
  }

  private getCurrentPage(): ArticlePage | undefined {
    return this.detail?.pages.find(p => p.page === this.currentPage);
  }

  private switchPage(page: number): void {
    this.currentPage = page;
    this.showCatalog = false;
  }

  build() {
    Column() {
      // 顶部栏
      Row() {
        Image($r('sys.media.ohos_ic_public_arrow_left'))
          .width(20).height(20)
          .fillColor(ThemeColor.WHITE)
          .onClick(() => router.back())
        Text('攻略详情')
          .fontSize(17)
          .fontColor(ThemeColor.WHITE)
          .fontWeight(FontWeight.Medium)
          .margin({ left: 8 })
        Blank()
        if (this.detail && this.detail.pages.length > 1 && !this.showWeb) {
          Text('目录')
            .fontSize(14)
            .fontColor(ThemeColor.WHITE)
            .onClick(() => { this.showCatalog = !this.showCatalog; })
        }
        Text(this.showWeb ? '离线正文' : '图文正文')
          .fontSize(14)
          .fontColor(ThemeColor.WHITE)
          .margin({ left: 16 })
          .onClick(() => { this.showWeb = !this.showWeb; })
      }
      .width('100%')
      .height(56)
      .padding({ left: 16, right: 16 })
      .backgroundColor(ThemeColor.BRAND)

      if (this.showWeb) {
        if (this.url) {
          // 用空 src 创建，等 controller 绑定并设好 UA 后再手动 loadUrl，
          // 避免 Web 首帧用默认 UA 请求被游民识别为站外 → 空白/跳 PC 版。
          Web({
            src: '',
            controller: this.webController
          })
            .width('100%')
            .layoutWeight(1)
            .domStorageAccess(true)
            .javaScriptAccess(true)
            .imageAccess(true)
            .onControllerAttached(() => {
              // controller 绑定到 Web 后立即设置 UA，确保首次加载即被识别为 APP 内嵌
              WebUtil.applyUserAgent(this.webController);
              const target: string = WebUtil.decorateUrl(WebUtil.resolveArticleUrl(this.url), this.webIsDark);
              this.webController.loadUrl(target);
            })
            .onPageEnd(() => {
              WebUtil.inject(this.webController, WebUtil.CLEAN_JS);
              WebUtil.inject(this.webController, WebUtil.EXPAND_JS);
            })
            .onLoadIntercept((event: OnLoadInterceptEvent) => {
              // 只拦截主框架导航；XHR/图片/脚本等子请求一律放行，
              // 否则正文页的相关内容 XHR（URL 含 .shtml 参数）会被误拦截导致整页空白。
              if (!event.data.isMainFrame()) {
                return false;
              }
              // 正文内"点击此处查看/相关内容"等推荐文章是 PC 站 .shtml（404），
              // 拦截后转成官方 H5 正文页在当前 WebView 打开。
              const target: string = event.data.getRequestUrl();
              const rewritten: string = WebUtil.interceptNavigation(target, this.webIsDark);
              if (rewritten) {
                this.webController.loadUrl(rewritten);
                return true;
              }
              return false;
            })
            .onWindowNew((event: OnWindowNewEvent) => {
              // 推荐文章若要求新窗口打开，取消新窗口并在当前 WebView 内导航。
              const target: string = event.targetUrl;
              event.handler.setWebController(null);
              const rewritten: string = WebUtil.interceptNavigation(target, this.webIsDark);
              this.webController.loadUrl(rewritten ? rewritten : WebUtil.decorateUrl(target, this.webIsDark));
            })
        } else {
          // 无原文链接时回退到本地结构化正文
          Column() {
            Text('该条目暂无原文链接').fontSize(14).fontColor(ThemeColor.TEXT3)
          }
          .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        }
      } else if (this.detail) {
        Stack() {
          Scroll() {
            Column({ space: 0 }) {
              // 在线正文入口（离线正文为精简摘要，完整图文请在线查看）
              if (this.url) {
                Row() {
                  Text('当前为离线摘要 · 查看完整图文正文 ›')
                    .fontSize(13).fontColor(ThemeColor.BRAND)
                }
                .width('100%').padding({ top: 12, bottom: 12 })
                .justifyContent(FlexAlign.Center)
                .backgroundColor(ThemeColor.WHITE)
                .onClick(() => { this.showWeb = true; })
              }
              // 标题区
              Column({ space: 10 }) {
                Text(this.detail.article.title)
                  .fontSize(20)
                  .fontColor(ThemeColor.TEXT1)
                  .fontWeight(FontWeight.Bolder)
                  .alignSelf(ItemAlign.Start)
                Row({ space: 12 }) {
                  Text('游民星空').fontSize(12).fontColor(ThemeColor.BRAND)
                  Text('攻略').fontSize(12).fontColor(ThemeColor.TEXT3)
                }.alignSelf(ItemAlign.Start)
              }
              .width('100%')
              .padding(16)
              .backgroundColor(ThemeColor.WHITE)

              // 导语
              Text(this.detail.intro)
                .fontSize(15)
                .fontColor(ThemeColor.TEXT2)
                .lineHeight(24)
                .width('100%')
                .padding(16)
                .backgroundColor(ThemeColor.WHITE)
                .margin({ top: 8 })

              // 当前分页标识
              if (this.detail.pages.length > 1) {
                Row() {
                  Text(`第${this.currentPage}页：${this.getCurrentPage()?.title || ''}`)
                    .fontSize(15).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Bold)
                  Blank()
                  Text(`${this.currentPage}/${this.detail.pages.length}`)
                    .fontSize(12).fontColor(ThemeColor.TEXT3)
                }.width('100%').padding(16).backgroundColor(ThemeColor.WHITE).margin({ top: 8 })
              }

              // 正文段落
              Column({ space: 12 }) {
                ForEach(this.getCurrentPage()?.paragraphs || [], (para: string) => {
                  Text(para)
                    .fontSize(15)
                    .fontColor(ThemeColor.TEXT1)
                    .lineHeight(26)
                    .width('100%')
                })
              }
              .width('100%')
              .padding(16)
              .backgroundColor(ThemeColor.WHITE)

              // 属性表
              if (this.getCurrentPage() && this.getCurrentPage()!.attributes.length > 0) {
                Column() {
                  Text('属性一览')
                    .fontSize(16).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Bold)
                    .alignSelf(ItemAlign.Start).margin({ bottom: 10 })
                  ForEach(this.getCurrentPage()!.attributes, (attr: AttrItem) => {
                    Row() {
                      Text(attr.label).fontSize(14).fontColor(ThemeColor.TEXT2).width('40%')
                      Text(attr.value).fontSize(14).fontColor(ThemeColor.TEXT1).layoutWeight(1)
                    }
                    .width('100%').padding({ top: 8, bottom: 8 })
                    .border({ width: { bottom: 1 }, color: ThemeColor.DIVIDER })
                  })
                }
                .width('100%')
                .padding(16)
                .backgroundColor(ThemeColor.WHITE)
                .margin({ top: 8 })
              }

              // 上下页
              if (this.detail.pages.length > 1) {
                Row() {
                  Button('上一页')
                    .fontSize(14)
                    .backgroundColor(this.currentPage > 1 ? ThemeColor.BRAND : ThemeColor.BTN_DISABLED)
                    .enabled(this.currentPage > 1)
                    .onClick(() => { if (this.currentPage > 1) this.switchPage(this.currentPage - 1); })
                  Blank()
                  Button('下一页')
                    .fontSize(14)
                    .backgroundColor(this.currentPage < this.detail!.pages.length ? ThemeColor.BRAND : ThemeColor.BTN_DISABLED)
                    .enabled(this.currentPage < this.detail!.pages.length)
                    .onClick(() => {
                      if (this.currentPage < this.detail!.pages.length) this.switchPage(this.currentPage + 1);
                    })
                }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 30 })
              }
            }
            .width('100%')
          }
          .layoutWeight(1)
          .backgroundColor(ThemeColor.BG_PAGE)

          // 分页目录浮层
          if (this.showCatalog) {
            Column() {
              Row() {
                Text('分页目录').fontSize(16).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Bold)
                Blank()
                Text('关闭').fontSize(13).fontColor(ThemeColor.TEXT3)
                  .onClick(() => { this.showCatalog = false; })
              }.width('100%').padding({ left: 16, right: 16, top: 14, bottom: 10 })

              List() {
                ForEach(this.detail.pages, (page: ArticlePage) => {
                  ListItem() {
                    Row({ space: 10 }) {
                      Text(`${page.page}`)
                        .fontSize(13)
                        .fontColor(page.page === this.currentPage ? ThemeColor.BRAND : ThemeColor.TEXT3)
                        .width(28).textAlign(TextAlign.Center)
                      Text(page.title)
                        .fontSize(14)
                        .fontColor(page.page === this.currentPage ? ThemeColor.BRAND : ThemeColor.TEXT1)
                        .layoutWeight(1).maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                    .width('100%').padding({ top: 10, bottom: 10 })
                    .onClick(() => this.switchPage(page.page))
                  }
                }, (page: ArticlePage) => page.page.toString())
              }.layoutWeight(1).width('100%').divider({ strokeWidth: 1, color: ThemeColor.DIVIDER })
            }
            .width('100%').height('70%')
            .backgroundColor(ThemeColor.WHITE)
            .borderRadius({ topLeft: 16, topRight: 16 })
            .justifyContent(FlexAlign.End)
            .shadow({ radius: 20, color: ThemeColor.OVERLAY_SHADOW, offsetY: -4 })
          }
        }
        .width('100%')
        .layoutWeight(1)
      }
    }
    .width('100%')
    .height('100%')
  }
}
