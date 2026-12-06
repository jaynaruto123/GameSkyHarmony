import router from '@ohos.router';
import webview from '@ohos.web.webview';
import { Article, ArticleDetail, ArticlePage, AttrItem, OnlineArticle } from '../model/Models';
import { GameRepository } from '../data/GameRepository';
import { ThemeColor } from '../utils/UIUtils';
import { HistoryService } from '../utils/HistoryService';
import { WebUtil } from '../utils/WebUtil';
import { ArticleHtmlBuilder } from '../utils/ArticleHtmlBuilder';

/**
 * 攻略文章详情页 - 对齐 Android 版图文攻略页
 *
 * 正文渲染策略（1.0.10 起，根治"先显示后空白"）：
 *  - 默认用 postPage/index 接口在原生侧取干净正文 HTML，本地 loadData 渲染，
 *    不加载远程 H5 页面，彻底绕开 UA 判断/XHR/注入时序/二次重载等不可控环节。
 *  - 分页由原生按 pageNum 重新取正文（0/1=第1页，2=第2页 ...）。
 *  - 保留"在线原文"入口可打开远程 H5 页作为兜底；"离线正文"为本地结构化摘要。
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
  // showWeb=true 显示正文（本地渲染）；false 显示离线结构化摘要
  @State showWeb: boolean = true;
  @StorageProp('isDark') @Watch('onDarkChange') webIsDark: boolean = false;

  // 在线正文状态
  @State articleHtml: string = '';
  @State pageCount: number = 0;
  @State pageNames: string[] = [];
  @State loadingContent: boolean = true;
  @State contentFromNet: boolean = false;
  @State useRemoteFallback: boolean = false;

  private webController: webview.WebviewController = new webview.WebviewController();
  private controllerAttached: boolean = false;

  aboutToAppear(): void {
    // UA 已在 EntryAbility.onCreate 用 setAppCustomUserAgent 全局设置；
    // 页面级绝不能再调 setCustomUserAgent，否则会触发 WebView 二次重载导致正文空白。
    const params = router.getParams() as Record<string, string>;
    if (params) {
      this.title = params.title || '';
      this.cover = params.cover || '';
      this.url = params.url || '';
    }
    const article: Article = { title: this.title, cover: this.cover, url: this.url };
    this.detail = GameRepository.getArticleDetail(article);
    // 记录浏览历史（按账号隔离）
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
    this.loadContent(1);
  }

  /** 深浅色切换时用新配色重新渲染本地正文 */
  onDarkChange(): void {
    if (this.showWeb && this.articleHtml.length > 0 && this.controllerAttached) {
      this.renderLocalHtml();
    }
  }

  /** 原生取正文（page 为 1-based 页码），取到后本地渲染 */
  private async loadContent(page: number): Promise<void> {
    this.loadingContent = true;
    const result: OnlineArticle = await GameRepository.fetchArticleContent(this.url, page + 1);
    if (result.ok && result.contentHtml.length > 0) {
      this.pageNames = result.pageNames;
      this.pageCount = result.pageNames.length > 0 ? result.pageNames.length : 1;
      this.currentPage = page;
      // pageNum = page+1，返回 pageIndex 与页码的对应：page1 -> idx0, page2 -> idx1 ...
      this.articleHtml = ArticleHtmlBuilder.build(result.contentHtml, this.webIsDark);
      this.contentFromNet = true;
      this.useRemoteFallback = false;
      this.renderLocalHtml();
    } else {
      // 取不到正文（roadbooks 或网络异常）：降级加载远程 H5 原文页
      this.contentFromNet = false;
      this.useRemoteFallback = true;
    }
    this.loadingContent = false;
  }

  /** 把本地 HTML 写入 WebView（不触发重载） */
  private renderLocalHtml(): void {
    if (!this.controllerAttached || !this.articleHtml) {
      return;
    }
    try {
      this.webController.loadData(this.articleHtml, 'text/html', 'UTF-8', 'https://m.gamersky.com/');
    } catch (err) {
      // 控制器尚未就绪时忽略，onControllerAttached 会再渲染一次
    }
  }

  private switchPage(page: number): void {
    if (page < 1 || page > this.pageCount) {
      return;
    }
    this.loadContent(page);
  }

  /** 返回键：WebView 有内部历史时先回退，避免直接退出页面 */
  onBackPress(): boolean {
    if (this.showWeb && this.useRemoteFallback && this.url) {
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
        Stack() {
          if (this.useRemoteFallback && this.url) {
            // 兜底：加载远程 H5 原文页（如 roadbooks 新版图文攻略）
            Web({
              src: WebUtil.decorateUrl(WebUtil.resolveArticleUrl(this.url), this.webIsDark),
              controller: this.webController
            })
              .width('100%')
              .height('100%')
              .domStorageAccess(true)
              .javaScriptAccess(true)
              .imageAccess(true)
              .onControllerAttached(() => {
                this.controllerAttached = true;
              })
              .onPageEnd(() => {
                WebUtil.inject(this.webController, WebUtil.CLEAN_JS);
                WebUtil.inject(this.webController, WebUtil.EXPAND_JS);
                WebUtil.inject(this.webController, WebUtil.MAP_CLEAN_JS);
              })
          } else if (this.url) {
            // 主路径：本地渲染原生取到的正文
            Web({
              src: 'about:blank',
              controller: this.webController
            })
              .width('100%')
              .height('100%')
              .domStorageAccess(true)
              .javaScriptAccess(true)
              .imageAccess(true)
              .onControllerAttached(() => {
                this.controllerAttached = true;
                this.renderLocalHtml();
              })
          } else {
            Column() {
              Text('该条目暂无原文链接').fontSize(14).fontColor(ThemeColor.TEXT3)
            }
            .width('100%').height('100%').justifyContent(FlexAlign.Center)
          }

          if (this.loadingContent) {
            Row() {
              LoadingProgress().width(26).height(26).color(ThemeColor.BRAND)
              Text('正文加载中...').fontSize(13).fontColor(ThemeColor.TEXT2).margin({ left: 8 })
            }
            .padding(12)
            .backgroundColor(ThemeColor.BG_CARD)
            .borderRadius(8)
          }
        }
        .width('100%')
        .layoutWeight(1)

        // 分页控制条（正文多页时显示）
        if (this.contentFromNet && this.pageCount > 1) {
          Row() {
            Button('上一页')
              .fontSize(13).height(32)
              .backgroundColor(this.currentPage > 1 ? ThemeColor.BRAND : ThemeColor.BTN_DISABLED)
              .enabled(this.currentPage > 1)
              .onClick(() => this.switchPage(this.currentPage - 1))
            Column() {
              Text(`第 ${this.currentPage}/${this.pageCount} 页`)
                .fontSize(13).fontColor(ThemeColor.TEXT1)
              if (this.currentPage - 1 < this.pageNames.length) {
                Text(this.pageNames[this.currentPage - 1])
                  .fontSize(11).fontColor(ThemeColor.TEXT3).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
            }.layoutWeight(1).alignItems(HorizontalAlign.Center)
            Button('下一页')
              .fontSize(13).height(32)
              .backgroundColor(this.currentPage < this.pageCount ? ThemeColor.BRAND : ThemeColor.BTN_DISABLED)
              .enabled(this.currentPage < this.pageCount)
              .onClick(() => this.switchPage(this.currentPage + 1))
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .backgroundColor(ThemeColor.BG_CARD)
        }
      } else if (this.detail) {
        Stack() {
          Scroll() {
            Column({ space: 0 }) {
              if (this.url) {
                Row() {
                  Text(this.contentFromNet ? '当前为在线正文 · 查看完整图文原文 ›' : '当前为离线摘要 · 查看图文原文 ›')
                    .fontSize(13).fontColor(ThemeColor.BRAND)
                }
                .width('100%').padding({ top: 12, bottom: 12 })
                .justifyContent(FlexAlign.Center)
                .onClick(() => { this.showWeb = true; })
              }
              Column({ space: 10 }) {
                Text(this.detail.article.title)
                  .fontSize(20).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Bolder)
                  .alignSelf(ItemAlign.Start)
                Row({ space: 12 }) {
                  Text('游民星空').fontSize(12).fontColor(ThemeColor.BRAND)
                  Text('攻略').fontSize(12).fontColor(ThemeColor.TEXT3)
                }.alignSelf(ItemAlign.Start)
              }
              .width('100%').padding(16).backgroundColor(ThemeColor.WHITE)

              Text(this.detail.intro)
                .fontSize(15).fontColor(ThemeColor.TEXT2).lineHeight(24)
                .width('100%').padding(16).backgroundColor(ThemeColor.WHITE).margin({ top: 8 })

              Column({ space: 12 }) {
                ForEach(this.getCurrentPage()?.paragraphs || [], (para: string) => {
                  Text(para).fontSize(15).fontColor(ThemeColor.TEXT1).lineHeight(26).width('100%')
                })
              }
              .width('100%').padding(16).backgroundColor(ThemeColor.WHITE)

              if (this.getCurrentPage() && this.getCurrentPage()!.attributes.length > 0) {
                Column() {
                  Text('属性一览').fontSize(16).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Bold)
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
                .width('100%').padding(16).backgroundColor(ThemeColor.WHITE).margin({ top: 8 })
              }
            }
            .width('100%')
          }
          .layoutWeight(1)
          .backgroundColor(ThemeColor.BG_PAGE)
        }
        .width('100%')
        .layoutWeight(1)
      }
    }
    .width('100%')
    .height('100%')
  }
}
