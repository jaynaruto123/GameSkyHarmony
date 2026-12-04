import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { BrowseHistory, UserSession } from '../model/Models';
import { HistoryService } from '../utils/HistoryService';
import { AuthService } from '../utils/AuthService';
import { GameCover } from '../components/GameCover';
import { ThemeColor } from '../utils/UIUtils';

/**
 * 查攻略历史页
 * 两个 Tab：搜索历史 / 浏览历史。按当前账号（或游客）隔离，数据来自本地偏好持久化。
 * 支持单条删除、清空；点击条目跳转到对应攻略详情/游戏专区/视频。
 */
@Entry
@Component
struct HistoryPage {
  @State currentTab: number = 0;
  @State searchHistory: string[] = [];
  @State browseHistory: BrowseHistory[] = [];
  /** 会话变化（登录/退出、切换账号）时重新加载对应账号的历史 */
  @StorageProp('session') @Watch('onSessionChange') session: UserSession = { loggedIn: false, phone: '', nickname: '', source: 'guest', cookie: '', userId: '', avatar: '' };

  aboutToAppear(): void {
    this.reload();
  }

  onSessionChange(): void {
    this.reload();
  }

  private async reload(): Promise<void> {
    this.searchHistory = await HistoryService.getSearchHistory();
    this.browseHistory = await HistoryService.getBrowseList();
  }

  private async clearSearch(): Promise<void> {
    await HistoryService.clearSearchHistory();
    this.searchHistory = [];
    promptAction.showToast({ message: '搜索历史已清空' });
  }

  private async clearBrowse(): Promise<void> {
    await HistoryService.clearBrowseHistory();
    this.browseHistory = [];
    promptAction.showToast({ message: '浏览历史已清空' });
  }

  private async removeBrowse(url: string): Promise<void> {
    await HistoryService.removeBrowseHistory(url);
    this.browseHistory = await HistoryService.getBrowseList();
  }

  private searchByTerm(term: string): void {
    router.pushUrl({ url: 'pages/SearchPage', params: { keyword: term } });
  }

  private openItem(item: BrowseHistory): void {
    if (item.type === 'video') {
      router.pushUrl({
        url: 'pages/VideoPlayerPage',
        params: { title: item.title, cover: item.cover, embedUrl: item.url, source: item.extra }
      });
    } else if (item.type === 'game') {
      router.pushUrl({
        url: 'pages/GameHandbookPage',
        params: { title: item.title, cover: item.cover, subtitle: item.extra, url: item.url }
      });
    } else {
      router.pushUrl({
        url: 'pages/GuideDetailPage',
        params: { title: item.title, cover: item.cover, url: item.url }
      });
    }
  }

  private typeLabel(type: string): string {
    if (type === 'video') return '视频';
    if (type === 'game') return '游戏';
    return '攻略';
  }

  private timeLabel(ts: number): string {
    const d = new Date(ts);
    const pad = (n: number): string => (n < 10 ? '0' + n : '' + n);
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
  }

  build() {
    Column() {
      // 顶部栏
      Row() {
        Image($r('sys.media.ohos_ic_public_arrow_left'))
          .width(20).height(20).fillColor(ThemeColor.TEXT1)
          .onClick(() => router.back())
        Text('查攻略历史').fontSize(17).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Medium).margin({ left: 8 })
        Blank()
        Text(this.session.loggedIn ? this.session.nickname : '游客')
          .fontSize(12).fontColor(ThemeColor.TEXT3)
      }
      .width('100%').height(56).padding({ left: 16, right: 16 })
      .backgroundColor(ThemeColor.BG_CARD)

      if (!this.session.loggedIn) {
        Row() {
          Text('当前为游客历史，登录账号后可查看该账号的记录')
            .fontSize(11).fontColor(ThemeColor.TEXT3).layoutWeight(1)
          Text('去登录').fontSize(12).fontColor(ThemeColor.BRAND)
            .onClick(() => router.pushUrl({ url: 'pages/LoginPage' }))
        }
        .width('100%').padding({ left: 16, right: 16, top: 10, bottom: 10 })
        .backgroundColor(ThemeColor.BG_SUBTLE)
      }

      Tabs({ barPosition: BarPosition.Start, index: this.currentTab }) {
        TabContent() { this.SearchTab() }
          .tabBar(`搜索历史 (${this.searchHistory.length})`)
        TabContent() { this.BrowseTab() }
          .tabBar(`浏览历史 (${this.browseHistory.length})`)
      }
      .barMode(BarMode.Fixed).barWidth('100%').barHeight(44)
      .onChange((index: number) => { this.currentTab = index; })
      .layoutWeight(1)
    }
    .width('100%').height('100%').backgroundColor(ThemeColor.BG_PAGE)
  }

  @Builder
  SearchTab() {
    Column() {
      Row() {
        Text('按时间倒序').fontSize(11).fontColor(ThemeColor.TEXT3)
        Blank()
        if (this.searchHistory.length > 0) {
          Text('清空').fontSize(12).fontColor(ThemeColor.BRAND).onClick(() => this.clearSearch())
        }
      }.width('100%').padding({ left: 16, right: 16, top: 10, bottom: 6 })

      if (this.searchHistory.length > 0) {
        List() {
          ForEach(this.searchHistory, (term: string) => {
            ListItem() {
              Row({ space: 10 }) {
                Image($r('sys.media.ohos_ic_public_search_filled'))
                  .width(16).height(16).fillColor(ThemeColor.TEXT3)
                Text(term).fontSize(14).fontColor(ThemeColor.TEXT1).layoutWeight(1)
                Image($r('sys.media.ohos_ic_public_close'))
                  .width(14).height(14).fillColor(ThemeColor.TEXT3)
                  .onClick(async () => {
                    await HistoryService.removeSearchHistory(term);
                    this.searchHistory = await HistoryService.getSearchHistory();
                  })
              }
              .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .onClick(() => this.searchByTerm(term))
            }
          }, (term: string) => term)
        }
        .width('100%').layoutWeight(1)
        .divider({ strokeWidth: 1, color: ThemeColor.DIVIDER, startMargin: 16, endMargin: 16 })
      } else {
        this.EmptyView('还没有搜索记录')
      }
    }.width('100%').height('100%')
  }

  @Builder
  BrowseTab() {
    Column() {
      Row() {
        Text('按时间倒序').fontSize(11).fontColor(ThemeColor.TEXT3)
        Blank()
        if (this.browseHistory.length > 0) {
          Text('清空').fontSize(12).fontColor(ThemeColor.BRAND).onClick(() => this.clearBrowse())
        }
      }.width('100%').padding({ left: 16, right: 16, top: 10, bottom: 6 })

      if (this.browseHistory.length > 0) {
        List() {
          ForEach(this.browseHistory, (item: BrowseHistory) => {
            ListItem() {
              Row({ space: 12 }) {
                GameCover({ name: item.title, coverUrl: item.cover, coverWidth: 56, coverHeight: 72, radius: 4 })
                Column({ space: 6 }) {
                  Text(item.title).fontSize(14).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Medium)
                    .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                    .alignSelf(ItemAlign.Start)
                  Row({ space: 8 }) {
                    Text(this.typeLabel(item.type)).fontSize(10).fontColor(ThemeColor.BRAND)
                      .backgroundColor(ThemeColor.BRAND_LIGHT).borderRadius(3)
                      .padding({ left: 4, right: 4, top: 1, bottom: 1 })
                    Text(this.timeLabel(item.timestamp)).fontSize(10).fontColor(ThemeColor.TEXT3)
                  }.alignSelf(ItemAlign.Start)
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                Image($r('sys.media.ohos_ic_public_close'))
                  .width(14).height(14).fillColor(ThemeColor.TEXT3)
                  .onClick(() => this.removeBrowse(item.url))
              }
              .width('100%').padding({ left: 16, right: 16, top: 10, bottom: 10 })
              .backgroundColor(ThemeColor.BG_CARD)
              .onClick(() => this.openItem(item))
            }
          }, (item: BrowseHistory) => item.url)
        }
        .width('100%').layoutWeight(1)
        .divider({ strokeWidth: 1, color: ThemeColor.DIVIDER, startMargin: 84, endMargin: 16 })
      } else {
        this.EmptyView('还没有浏览记录')
      }
    }.width('100%').height('100%')
  }

  @Builder
  EmptyView(msg: string) {
    Column() {
      Text('📚').fontSize(40).margin({ bottom: 12 })
      Text(msg).fontSize(14).fontColor(ThemeColor.TEXT3)
    }
    .width('100%').height('100%').justifyContent(FlexAlign.Center)
  }
}
