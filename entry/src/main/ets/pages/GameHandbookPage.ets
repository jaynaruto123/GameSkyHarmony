import router from '@ohos.router';
import webview from '@ohos.web.webview';
import { Article } from '../model/Models';
import { GameRepository } from '../data/GameRepository';
import { GameCover } from '../components/GameCover';
import { GuideItem } from '../components/GuideItem';
import { ThemeColor } from '../utils/UIUtils';
import { HistoryService } from '../utils/HistoryService';

/**
 * 游戏攻略集页 - 对齐 Android 版游戏攻略集详情页
 * 顶部：游戏封面 + 名称 + "XXX 篇攻略"
 * 下方：该游戏的攻略文章列表；可切换到 H5 原文
 */
@Entry
@Component
struct GameHandbookPage {
  @State title: string = '';
  @State cover: string = '';
  @State subtitle: string = '';
  @State url: string = '';
  @State articles: Article[] = [];
  @State showWeb: boolean = false;

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, string>;
    if (params) {
      this.title = params.title || '';
      this.cover = params.cover || '';
      this.subtitle = params.subtitle || '';
      this.url = params.url || '';
    }
    this.articles = GameRepository.getArticlesForGame({
      title: this.title,
      subtitle: this.subtitle,
      cover: this.cover,
      url: this.url
    });
    // 记录浏览历史（按账号隔离）
    if (this.title) {
      HistoryService.addBrowseHistory({
        url: this.url || ('game:' + this.title),
        title: this.title,
        cover: this.cover,
        type: 'game',
        extra: this.subtitle,
        timestamp: Date.now(),
      });
    }
  }

  private goToArticle(article: Article): void {
    router.pushUrl({
      url: 'pages/GuideDetailPage',
      params: { title: article.title, cover: article.cover, url: article.url }
    });
  }

  build() {
    Column() {
      // 顶部返回栏
      Row() {
        Image($r('sys.media.ohos_ic_public_arrow_left'))
          .width(20).height(20)
          .fillColor(ThemeColor.WHITE)
          .onClick(() => router.back())
        Text('游戏攻略')
          .fontSize(17)
          .fontColor(ThemeColor.WHITE)
          .fontWeight(FontWeight.Medium)
          .margin({ left: 8 })
        Blank()
        Text(this.showWeb ? '列表' : '原文')
          .fontSize(14)
          .fontColor(ThemeColor.WHITE)
          .onClick(() => { this.showWeb = !this.showWeb; })
      }
      .width('100%')
      .height(56)
      .padding({ left: 16, right: 16 })
      .backgroundColor(ThemeColor.BRAND)

      if (this.showWeb) {
        // H5 原文（对齐 APP 内嵌 WebView）
        Web({ src: this.url, controller: new webview.WebviewController() })
          .width('100%')
          .layoutWeight(1)
          .domStorageAccess(true)
          .javaScriptAccess(true)
      } else {
        Scroll() {
          Column() {
            // 游戏信息头
            Row({ space: 16 }) {
              GameCover({ name: this.title, coverUrl: this.cover, coverWidth: 96, coverHeight: 128, radius: 6 })
              Column({ space: 12 }) {
                Text(this.title)
                  .fontSize(20)
                  .fontColor(ThemeColor.TEXT1)
                  .fontWeight(FontWeight.Bolder)
                  .maxLines(2)
                Text(this.subtitle)
                  .fontSize(14)
                  .fontColor(ThemeColor.BRAND)
                  .fontWeight(FontWeight.Medium)
                Text('游民星空 · 游戏攻略集')
                  .fontSize(12)
                  .fontColor(ThemeColor.TEXT3)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .padding(16)
            .backgroundColor(ThemeColor.WHITE)

            // 攻略文章列表标题
            Row() {
              Text('攻略文章')
                .fontSize(17)
                .fontColor(ThemeColor.TEXT1)
                .fontWeight(FontWeight.Bold)
              Blank()
              Text(`${this.articles.length} 篇`)
                .fontSize(12)
                .fontColor(ThemeColor.TEXT3)
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 16, bottom: 8 })

            // 文章列表
            Column() {
              ForEach(this.articles, (article: Article) => {
                GuideItem({ article: article, onItemClick: (a: Article) => this.goToArticle(a) })
              }, (article: Article) => article.title)
            }
            .width('100%')
            .backgroundColor(ThemeColor.WHITE)
            .padding({ left: 0, right: 0 })
          }
          .width('100%')
        }
        .layoutWeight(1)
        .backgroundColor(ThemeColor.BG_PAGE)
      }
    }
    .width('100%')
    .height('100%')
  }
}
