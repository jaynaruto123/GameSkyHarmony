import router from '@ohos.router';
import { LengthMetrics } from '@kit.ArkUI';
import { Article, GameSet } from '../model/Models';
import { GameRepository, HOT_KEYWORDS, RepoResult } from '../data/GameRepository';
import { GuideItem } from '../components/GuideItem';
import { GameCover } from '../components/GameCover';
import { ThemeColor } from '../utils/UIUtils';
import { HistoryService } from '../utils/HistoryService';

/**
 * 搜索页 - 对齐 Android 版 SearchActivity
 * 在线搜索（complexSearch）+ 防抖 + 历史 + 热门词 + 结果分类
 */
@Entry
@Component
struct SearchPage {
  @State keyword: string = '';
  @State resultTab: number = 0; // 0=攻略 1=游戏
  @State searched: boolean = false;
  @State searching: boolean = false;
  @State articleResults: Article[] = [];
  @State gameResults: GameSet[] = [];
  @State fromNetwork: boolean = false;
  @State history: string[] = [];

  private debounceTimer: number = -1;

  aboutToAppear(): void {
    // 加载当前账号（或游客）的搜索历史
    HistoryService.getSearchHistory().then((list: string[]) => { this.history = list; });
    // 支持从历史页带关键词跳转直接搜索
    const params = router.getParams() as Record<string, string>;
    if (params && params.keyword) {
      this.keyword = params.keyword;
      this.submitSearch();
    }
  }

  private doSearch(value: string): void {
    this.keyword = value;
    if (this.debounceTimer !== -1) {
      clearTimeout(this.debounceTimer);
    }
    this.debounceTimer = setTimeout(() => {
      this.performSearch(value);
    }, 400);
  }

  /** 在线搜索攻略（异步） */
  private async performSearch(value: string): Promise<void> {
    const kw = value.trim();
    if (!kw) {
      this.searched = false;
      this.articleResults = [];
      this.gameResults = [];
      return;
    }
    this.searching = true;
    this.searched = true;
    const articleResult: RepoResult<Article[]> = await GameRepository.fetchSearchArticles(kw, 1);
    const gameResult: RepoResult<GameSet[]> = await GameRepository.fetchSearchGames(kw, 1);
    this.articleResults = articleResult.data;
    this.gameResults = gameResult.data;
    this.fromNetwork = articleResult.fromNetwork || gameResult.fromNetwork;
    this.searching = false;
  }

  private submitSearch(): void {
    const kw = this.keyword.trim();
    if (!kw) {
      return;
    }
    this.performSearch(kw);
    // 持久化搜索历史（按账号隔离）
    HistoryService.addSearchHistory(kw).then(() => {
      return HistoryService.getSearchHistory();
    }).then((list: string[]) => { this.history = list; });
  }

  private async clearHistory(): Promise<void> {
    await HistoryService.clearSearchHistory();
    this.history = [];
  }

  private searchByTerm(term: string): void {
    this.keyword = term;
    this.submitSearch();
  }

  private clearInput(): void {
    this.keyword = '';
    this.searched = false;
    this.articleResults = [];
    this.gameResults = [];
  }

  private goToArticle(article: Article): void {
    router.pushUrl({
      url: 'pages/GuideDetailPage',
      params: { title: article.title, cover: article.cover, url: article.url }
    });
  }

  private goToGameSet(game: GameSet): void {
    router.pushUrl({
      url: 'pages/GameHandbookPage',
      params: { title: game.title, cover: game.cover, subtitle: game.subtitle, url: game.url }
    });
  }

  build() {
    Column() {
      // 搜索栏
      Row({ space: 8 }) {
        Image($r('sys.media.ohos_ic_public_arrow_left'))
          .width(20).height(20).fillColor(ThemeColor.TEXT1)
          .onClick(() => router.back())
        TextInput({ placeholder: '搜索游戏、攻略、秘籍...', text: this.keyword })
          .fontSize(14).fontColor(ThemeColor.TEXT1)
          .placeholderColor(ThemeColor.TEXT3)
          .backgroundColor(ThemeColor.BG_INPUT)
          .borderRadius(18).height(36).layoutWeight(1)
          .onChange((value: string) => this.doSearch(value))
          .onSubmit(() => this.submitSearch())
        if (this.keyword.length > 0) {
          Text('搜索')
            .fontSize(14).fontColor(ThemeColor.BRAND).fontWeight(FontWeight.Medium)
            .onClick(() => this.submitSearch())
        }
      }
      .width('100%').height(56).padding({ left: 12, right: 16 })
      .backgroundColor(ThemeColor.BG_CARD)

      if (this.searched) {
        Column() {
          if (this.searching) {
            Row() {
              LoadingProgress().width(24).height(24).color(ThemeColor.BRAND)
              Text('搜索中...').fontSize(13).fontColor(ThemeColor.TEXT3).margin({ left: 8 })
            }.width('100%').justifyContent(FlexAlign.Center).padding(10)
          } else {
            Row() {
              Text(this.fromNetwork ? '● 在线结果' : '● 离线结果')
                .fontSize(11).fontColor(this.fromNetwork ? '#4CAF50' : ThemeColor.TEXT3)
            }.width('100%').padding({ left: 16, top: 6, bottom: 2 })
          }

          Tabs({ barPosition: BarPosition.Start, index: this.resultTab }) {
            TabContent() { this.ArticleResults() }
              .tabBar(`攻略 (${this.articleResults.length})`)
            TabContent() { this.GameResults() }
              .tabBar(`游戏 (${this.gameResults.length})`)
          }
          .barMode(BarMode.Fixed).barWidth('100%').barHeight(44)
          .onChange((index: number) => { this.resultTab = index; })
        }
        .width('100%').layoutWeight(1)
      } else {
        Scroll() {
          Column({ space: 24 }) {
            this.HistorySection()
            this.HotSection()
          }
          .width('100%').padding(16).alignItems(HorizontalAlign.Start)
        }.layoutWeight(1)
      }
    }
    .width('100%').height('100%').backgroundColor(ThemeColor.BG_PAGE)
  }

  @Builder
  HistorySection() {
    Column() {
      Row() {
        Text('搜索历史').fontSize(15).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Bold)
        Blank()
        Text('清空').fontSize(12).fontColor(ThemeColor.TEXT3)
          .onClick(() => this.clearHistory())
      }.width('100%').margin({ bottom: 12 })

      if (this.history.length > 0) {
        Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(8) } }) {
          ForEach(this.history, (term: string) => {
            Text(term).fontSize(13).fontColor(ThemeColor.TEXT2)
              .backgroundColor(ThemeColor.TAG_BG).borderRadius(14)
              .padding({ left: 12, right: 12, top: 6, bottom: 6 })
              .onClick(() => this.searchByTerm(term))
          })
        }.width('100%')
      } else {
        Text('暂无搜索历史').fontSize(13).fontColor('#BBBBBB')
      }
    }.width('100%')
  }

  @Builder
  HotSection() {
    Column() {
      Text('热门搜索').fontSize(15).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Bold)
        .margin({ bottom: 12 }).alignSelf(ItemAlign.Start)

      Column({ space: 0 }) {
        ForEach(HOT_KEYWORDS, (term: string, idx: number) => {
          Row({ space: 12 }) {
            Text(`${idx + 1}`).fontSize(14)
              .fontColor(idx < 3 ? ThemeColor.BRAND : ThemeColor.TEXT3)
              .fontWeight(idx < 3 ? FontWeight.Bold : FontWeight.Normal).width(20)
            Text(term).fontSize(14).fontColor(ThemeColor.TEXT1).layoutWeight(1)
          }
          .width('100%').padding({ top: 10, bottom: 10 })
          .onClick(() => this.searchByTerm(term))
        })
      }
      .width('100%').backgroundColor(ThemeColor.BG_CARD).borderRadius(8)
      .padding({ left: 14, right: 14 })
    }.width('100%')
  }

  @Builder
  ArticleResults() {
    if (this.articleResults.length > 0) {
      List() {
        ForEach(this.articleResults, (article: Article) => {
          ListItem() {
            GuideItem({ article: article, onItemClick: (a: Article) => this.goToArticle(a) })
          }
        }, (article: Article) => article.title)
      }
      .width('100%').height('100%')
      .divider({ strokeWidth: 1, color: ThemeColor.DIVIDER, startMargin: 16, endMargin: 16 })
    } else if (!this.searching) {
      this.EmptyView('没有找到相关攻略')
    }
  }

  @Builder
  GameResults() {
    if (this.gameResults.length > 0) {
      List() {
        ForEach(this.gameResults, (game: GameSet) => {
          ListItem() {
            Row({ space: 12 }) {
              GameCover({ name: game.title, coverUrl: game.cover, coverWidth: 56, coverHeight: 72, radius: 4 })
              Column({ space: 6 }) {
                Text(game.title).fontSize(15).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Medium)
                Text(game.subtitle).fontSize(12).fontColor(ThemeColor.TEXT3)
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            }
            .width('100%').padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .backgroundColor(ThemeColor.BG_CARD)
            .onClick(() => this.goToGameSet(game))
          }
        }, (game: GameSet) => game.title)
      }
      .width('100%').height('100%')
      .divider({ strokeWidth: 1, color: ThemeColor.DIVIDER, startMargin: 84, endMargin: 16 })
    } else if (!this.searching) {
      this.EmptyView('没有找到相关游戏')
    }
  }

  @Builder
  EmptyView(msg: string) {
    Column() {
      Text(msg).fontSize(15).fontColor(ThemeColor.TEXT3).margin({ top: 80 })
      Text('换个关键词试试吧').fontSize(13).fontColor('#BBBBBB').margin({ top: 8 })
    }.width('100%').height('100%')
  }
}
