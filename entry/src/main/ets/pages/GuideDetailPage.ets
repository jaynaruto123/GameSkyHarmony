import router from '@ohos.router';
import webview from '@ohos.web.webview';
import { Article, ArticleDetail, ArticlePage, AttrItem, OnlineArticle, ContentBlock, ContentBlockType } from '../model/Models';
import { GameRepository } from '../data/GameRepository';
import { ThemeColor } from '../utils/UIUtils';
import { HistoryService } from '../utils/HistoryService';
import { WebUtil } from '../utils/WebUtil';
import { ArticleParser } from '../utils/ArticleParser';

/**
 * 攻略文章详情页 - 对齐 Android 版图文攻略页
 *
 * 正文渲染（1.0.13 起彻底重构）：
 *  - 原生取 postPage/index 正文，解析成结构化块，用原生 Text/Image 渲染。
 *    完全不使用 WebView 渲染正文，从根本上消除"先显示后空白"这类 WebView 重载问题。
 *  - 分页由原生按 pageNum 重新取正文。
 *  - 仅当取不到正文时（roadbooks 新版图文攻略等）才降级用 WebView 加载远程 H5。
 */
@Entry
@Component
struct GuideDetailPage {
  @State title: string = '';
  @State cover: string = '';
  @State url: string = '';
  @State detail: ArticleDetail | undefined = undefined;
  @State currentPage: number = 1;
  @StorageProp('isDark') webIsDark: boolean = false;

  @State showWeb: boolean = true;
  @State loadingContent: boolean = true;
  @State contentFromNet: boolean = false;
  @State pageCount: number = 0;
  @State pageNames: string[] = [];
  @State blocks: ContentBlock[] = [];

  // 仅远程兜底用
  @State useRemoteFallback: boolean = false;
  @State remoteUrl: string = '';
  private webController: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    // UA 已在 EntryAbility 全局设置；页面级绝不再 setCustomUserAgent（会触发重载）。
    const params = router.getParams() as Record<string, string>;
    if (params) {
      this.title = params.title || '';
      this.cover = params.cover || '';
      this.url = params.url || '';
    }
    const article: Article = { title: this.title, cover: this.cover, url: this.url };
    this.detail = GameRepository.getArticleDetail(article);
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

  /** 原生取正文(page 1-based)，解析成块，用原生组件渲染 */
  private async loadContent(page: number): Promise<void> {
    this.loadingContent = true;
    const result: OnlineArticle = await GameRepository.fetchArticleContent(this.url, page + 1);
    if (result.ok && result.contentHtml.length > 0) {
      this.blocks = ArticleParser.parse(result.contentHtml);
      this.pageNames = result.pageNames;
      this.pageCount = result.pageNames.length > 0 ? result.pageNames.length : 1;
      this.currentPage = page;
      this.contentFromNet = true;
      this.useRemoteFallback = false;
    } else {
      // 取不到正文：降级用 WebView 加载远程 H5 原文页
      this.contentFromNet = false;
      this.useRemoteFallback = true;
      this.remoteUrl = WebUtil.decorateUrl(WebUtil.resolveArticleUrl(this.url), this.webIsDark);
    }
    this.loadingContent = false;
  }

  private switchPage(page: number): void {
    if (page < 1 || page > this.pageCount) {
      return;
    }
    this.loadContent(page);
  }

  private openLink(href: string): void {
    if (!href) {
      return;
    }
    // 游民 PC .shtml 转 H5 正文页后打开
    const resolved: string = WebUtil.decorateUrl(WebUtil.resolveArticleUrl(href), this.webIsDark);
    router.pushUrl({
      url: 'pages/GuideDetailPage',
      params: { title: '', cover: '', url: resolved }
    });
  }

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

  /** 正文块渲染器（原生） */
  @Builder
  renderBlock(block: ContentBlock) {
    if (block.type === 'image' as ContentBlockType) {
      Image(block.url)
        .width('100%')
        .alt('攻略图片')
        .objectFit(ImageFit.Contain)
        .margin({ top: 10, bottom: 10 })
    } else if (block.type === 'heading' as ContentBlockType) {
      Text(block.text)
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor(ThemeColor.BRAND)
        .width('100%')
        .padding({ top: 14, bottom: 6 })
    } else if (block.type === 'link' as ContentBlockType) {
      Text(block.text)
        .fontSize(15)
        .fontColor(ThemeColor.BRAND)
        .lineHeight(26)
        .width('100%')
        .padding({ top: 4, bottom: 4 })
        .onClick(() => this.openLink(block.href))
    } else {
      Text(block.text)
        .fontSize(15)
        .fontColor(ThemeColor.TEXT1)
        .lineHeight(26)
        .width('100%')
        .margin({ top: 4, bottom: 4 })
    }
  }

  build() {
    Column() {
      Row() {
        Image($r('sys.media.ohos_ic_public_arrow_left'))
          .width(20).height(20)
          .fillColor(ThemeColor.WHITE)
          .onClick(() => router.back())
        Text('攻略详情')
          .fontSize(17).fontColor(ThemeColor.WHITE).fontWeight(FontWeight.Medium)
          .margin({ left: 8 })
        Blank()
        Text(this.showWeb ? '离线正文' : '图文正文')
          .fontSize(14).fontColor(ThemeColor.WHITE).margin({ left: 16 })
          .onClick(() => { this.showWeb = !this.showWeb; })
      }
      .width('100%').height(56).padding({ left: 16, right: 16 })
      .backgroundColor(ThemeColor.BRAND)

      if (this.showWeb) {
        Stack() {
          if (this.useRemoteFallback && this.remoteUrl.length > 0) {
            // 兜底：取不到正文时用 WebView 加载远程 H5（roadbooks 等）
            Web({
              src: this.remoteUrl,
              controller: this.webController
            })
              .width('100%').height('100%')
              .domStorageAccess(true)
              .javaScriptAccess(true)
              .imageAccess(true)
              .onPageEnd(() => {
                WebUtil.inject(this.webController, WebUtil.CLEAN_JS);
                WebUtil.inject(this.webController, WebUtil.EXPAND_JS);
                WebUtil.inject(this.webController, WebUtil.MAP_CLEAN_JS);
              })
          } else if (this.url) {
            // 主路径：原生 Text/Image 渲染正文
            Scroll() {
              Column({ space: 0 }) {
                // 标题
                Text(this.title || (this.detail?.article.title || ''))
                  .fontSize(20).fontWeight(FontWeight.Bolder)
                  .fontColor(ThemeColor.TEXT1).width('100%')
                  .padding({ bottom: 10 })
                Row({ space: 12 }) {
                  Text('游民星空').fontSize(12).fontColor(ThemeColor.BRAND)
                  Text('攻略').fontSize(12).fontColor(ThemeColor.TEXT3)
                }.width('100%').padding({ bottom: 12 })
                .border({ width: { bottom: 1 }, color: ThemeColor.DIVIDER })

                if (this.contentFromNet) {
                  ForEach(this.blocks, (block: ContentBlock) => {
                    this.renderBlock(block)
                  }, (block: ContentBlock) => block.type.toString() + block.text + block.url)
                } else if (!this.loadingContent) {
                  Text('正文暂时无法加载，请检查网络后重试，或点击右上角"离线正文"查看摘要。')
                    .fontSize(14).fontColor(ThemeColor.TEXT3)
                    .width('100%').padding(20)
                }
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 14, bottom: 24 })
            }
            .width('100%').height('100%')
            .backgroundColor(ThemeColor.BG_PAGE)
          }

          if (this.loadingContent) {
            Row() {
              LoadingProgress().width(26).height(26).color(ThemeColor.BRAND)
              Text('正文加载中...').fontSize(13).fontColor(ThemeColor.TEXT2).margin({ left: 8 })
            }
            .padding(12).backgroundColor(ThemeColor.BG_CARD).borderRadius(8)
          }
        }
        .width('100%').layoutWeight(1)

        if (this.contentFromNet && this.pageCount > 1) {
          Row() {
            Button('上一页').fontSize(13).height(32)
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
            Button('下一页').fontSize(13).height(32)
              .backgroundColor(this.currentPage < this.pageCount ? ThemeColor.BRAND : ThemeColor.BTN_DISABLED)
              .enabled(this.currentPage < this.pageCount)
              .onClick(() => this.switchPage(this.currentPage + 1))
          }
          .width('100%').padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .backgroundColor(ThemeColor.BG_CARD)
        }
      } else if (this.detail) {
        Stack() {
          Scroll() {
            Column({ space: 0 }) {
              if (this.url) {
                Row() {
                  Text('当前为离线摘要 · 查看图文正文 ›')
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
            }
            .width('100%')
          }
          .layoutWeight(1).backgroundColor(ThemeColor.BG_PAGE)
        }
        .width('100%').layoutWeight(1)
      }
    }
    .width('100%').height('100%')
  }
}
