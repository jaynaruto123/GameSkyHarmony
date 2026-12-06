import router from '@ohos.router';
import webview from '@ohos.web.webview';
import { GameSet, VideoGuide } from '../model/Models';
import { GameRepository, CHANNELS, RepoResult } from '../data/GameRepository';
import { GameCover } from '../components/GameCover';
import { ThemeColor, UIUtils } from '../utils/UIUtils';
import { WebUtil } from '../utils/WebUtil';

/**
 * 首页 - 对齐 Android 版 LibStrategyFragment
 * 顶部频道：游戏攻略 / 视频攻略 / 游戏工具
 * 游戏攻略页：在线获取游戏攻略集列表，失败降级本地
 */
@Entry
@Component
struct Index {
  @State currentChannel: number = 0;
  @State gameSets: GameSet[] = [];
  @State loading: boolean = true;
  @State fromNetwork: boolean = false;
  @StorageProp('isDark') @Watch('onDarkChange') isDark: boolean = false;
  @State videoGuides: VideoGuide[] = GameRepository.getVideoGuides();
  @State videoLoading: boolean = false;
  private toolsController: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    WebUtil.applyUserAgent(this.toolsController);
    this.loadData();
    this.loadVideos();
  }

  /** 在线加载视频攻略 */
  private async loadVideos(): Promise<void> {
    this.videoLoading = true;
    const result: RepoResult<VideoGuide[]> = await GameRepository.fetchVideoGuides();
    this.videoGuides = result.data;
    this.videoLoading = false;
  }

  onDarkChange(): void {
    // 主题切换时仅 WebView 需重建，ArkUI 颜色资源自动切换
  }

  /** 返回键：工具频道 WebView 有内部历史时先回退（如从地图页返回工具首页） */
  onBackPress(): boolean {
    if (this.currentChannel === 2) {
      try {
        if (this.toolsController.accessBackward()) {
          return true;
        }
      } catch (err) {
        // 忽略
      }
    }
    return false;
  }

  /** 在线加载攻略集 */
  private async loadData(): Promise<void> {
    this.loading = true;
    const result: RepoResult<GameSet[]> = await GameRepository.fetchGameSets(1, 30);
    this.gameSets = result.data;
    this.fromNetwork = result.fromNetwork;
    this.loading = false;
  }

  private goToSearch(): void {
    router.pushUrl({ url: 'pages/SearchPage' });
  }

  private goToMine(): void {
    router.pushUrl({ url: 'pages/MinePage' });
  }

  private goToGameSet(game: GameSet): void {
    router.pushUrl({
      url: 'pages/GameHandbookPage',
      params: { title: game.title, cover: game.cover, subtitle: game.subtitle, url: game.url }
    });
  }

  private goToVideo(video: VideoGuide): void {
    router.pushUrl({
      url: 'pages/VideoPlayerPage',
      params: {
        title: video.title, cover: video.cover, videoUrl: video.videoUrl,
        embedUrl: video.embedUrl, source: video.source
      }
    });
  }

  build() {
    Column() {
      // 顶部频道导航（ScaleTabLayout：选中 20sp 加粗，未选中 16sp）
      Row() {
        Row({ space: 20 }) {
          Text('游戏攻略')
            .fontSize(this.currentChannel === 0 ? 20 : 16)
            .fontColor(this.currentChannel === 0 ? ThemeColor.TEXT1 : ThemeColor.TEXT2)
            .fontWeight(this.currentChannel === 0 ? FontWeight.Bold : FontWeight.Normal)
            .onClick(() => { this.currentChannel = 0; })
          Text('视频攻略')
            .fontSize(this.currentChannel === 1 ? 20 : 16)
            .fontColor(this.currentChannel === 1 ? ThemeColor.TEXT1 : ThemeColor.TEXT2)
            .fontWeight(this.currentChannel === 1 ? FontWeight.Bold : FontWeight.Normal)
            .onClick(() => { this.currentChannel = 1; })
          Text('工具')
            .fontSize(this.currentChannel === 2 ? 20 : 16)
            .fontColor(this.currentChannel === 2 ? ThemeColor.TEXT1 : ThemeColor.TEXT2)
            .fontWeight(this.currentChannel === 2 ? FontWeight.Bold : FontWeight.Normal)
            .onClick(() => { this.currentChannel = 2; })
        }
        .layoutWeight(1)
        .alignItems(VerticalAlign.Center)

        Image($r('sys.media.ohos_ic_public_search_filled'))
          .width(22).height(22)
          .fillColor(ThemeColor.TEXT1)
          .padding(10)
          .onClick(() => this.goToSearch())
        // 个人中心入口（登录 / 查攻略历史）
        Column() {
          Text('我').fontSize(13).fontColor(ThemeColor.WHITE).fontWeight(FontWeight.Medium)
        }
        .width(28).height(28).borderRadius(14)
        .backgroundColor(ThemeColor.BRAND)
        .justifyContent(FlexAlign.Center)
        .margin({ right: 8 })
        .onClick(() => this.goToMine())
      }
      .width('100%')
      .height(52)
      .padding({ left: 16, right: 8 })
      .backgroundColor(ThemeColor.BG_CARD)

      if (this.currentChannel === 0) {
        this.GameGuidePage()
      } else if (this.currentChannel === 1) {
        this.VideoGuidePage()
      } else {
        this.GameToolsPage()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(ThemeColor.BG_PAGE)
  }

  @Builder
  GameGuidePage() {
    Column() {
      // 明显的搜索入口（游戏 / 攻略 / 秘籍）
      Row() {
        Image($r('sys.media.ohos_ic_public_search_filled'))
          .width(18).height(18).fillColor(ThemeColor.TEXT3)
        Text('搜索游戏、攻略、秘籍...')
          .fontSize(14).fontColor(ThemeColor.TEXT3)
          .margin({ left: 8 })
          .layoutWeight(1)
      }
      .width('calc(100% - 32vp)')
      .height(40)
      .margin({ top: 12, bottom: 4 })
      .padding({ left: 14, right: 14 })
      .backgroundColor(ThemeColor.BG_INPUT)
      .borderRadius(20)
      .onClick(() => this.goToSearch())

      // 数据来源标识
      if (!this.loading) {
        Row() {
          Text(this.fromNetwork ? '● 在线数据' : '● 离线缓存')
            .fontSize(11)
            .fontColor(this.fromNetwork ? '#4CAF50' : ThemeColor.TEXT3)
          Blank()
          Text('下拉刷新请重新进入')
            .fontSize(11)
            .fontColor(ThemeColor.TEXT3)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      }

      if (this.loading) {
        Column() {
          LoadingProgress().width(40).height(40).color(ThemeColor.BRAND)
          Text('正在加载攻略...').fontSize(13).fontColor(ThemeColor.TEXT3).margin({ top: 12 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 0 }) {
          ForEach(this.gameSets, (game: GameSet) => {
            ListItem() {
              Row({ space: 12 }) {
                GameCover({ name: game.title, coverUrl: game.cover, coverWidth: 64, coverHeight: 84, radius: 4 })
                Column({ space: 8 }) {
                  Text(game.title)
                    .fontSize(16).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Medium)
                    .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                    .alignSelf(ItemAlign.Start)
                  Text(game.subtitle).fontSize(12).fontColor(ThemeColor.TEXT3).alignSelf(ItemAlign.Start)
                }
                .layoutWeight(1).alignItems(HorizontalAlign.Start).height(84).justifyContent(FlexAlign.Center)
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .backgroundColor(ThemeColor.BG_CARD)
              .onClick(() => this.goToGameSet(game))
            }
          }, (game: GameSet) => game.title)
        }
        .width('100%')
        .layoutWeight(1)
        .divider({ strokeWidth: 1, color: ThemeColor.DIVIDER, startMargin: 92, endMargin: 16 })
      }
    }
    .width('100%')
    .layoutWeight(1)
  }

  /** 视频攻略页 */
  @Builder
  VideoGuidePage() {
    Column() {
      Row() {
        Text('视频攻略')
          .fontSize(14).fontColor(ThemeColor.TEXT2)
        Blank()
        if (this.videoLoading) {
          LoadingProgress().width(20).height(20).color(ThemeColor.BRAND)
        } else {
          Text('在线 · 游民星空')
            .fontSize(11).fontColor(ThemeColor.TEXT3)
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 10, bottom: 10 })

      List({ space: 0 }) {
        ForEach(this.videoGuides, (video: VideoGuide) => {
          ListItem() {
            Column() {
              Stack() {
                Image(video.cover)
                  .width('100%')
                  .height(180)
                  .objectFit(ImageFit.Cover)
                  .borderRadius({ topLeft: 8, topRight: 8 })
                // 播放按钮
                Column() {
                  Image($r('sys.media.ohos_ic_public_play'))
                    .width(28).height(28).fillColor(Color.White)
                }
                .width(52).height(52)
                .borderRadius(26)
                .backgroundColor('#99000000')
                .justifyContent(FlexAlign.Center)
              }
              .width('100%')
              .height(180)

              Column({ space: 6 }) {
                Text(video.title)
                  .fontSize(15).fontColor(ThemeColor.TEXT1).fontWeight(FontWeight.Medium)
                  .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                  .alignSelf(ItemAlign.Start)
                Row() {
                  Text(video.source)
                    .fontSize(11).fontColor(ThemeColor.BRAND)
                    .backgroundColor(ThemeColor.BRAND_LIGHT)
                    .borderRadius(3).padding({ left: 5, right: 5, top: 2, bottom: 2 })
                  Text(video.duration)
                    .fontSize(11).fontColor(ThemeColor.TEXT3).margin({ left: 8 })
                }.alignSelf(ItemAlign.Start)
              }
              .width('100%')
              .padding({ left: 12, right: 12, top: 10, bottom: 12 })
            }
            .width('100%')
            .backgroundColor(ThemeColor.BG_CARD)
            .borderRadius(8)
            .margin({ left: 16, right: 16, bottom: 12 })
            .onClick(() => this.goToVideo(video))
          }
        }, (video: VideoGuide) => video.title)
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .layoutWeight(1)
    .backgroundColor(ThemeColor.BG_PAGE)
  }

  @Builder
  GameToolsPage() {
    Column() {
      Web({
        src: WebUtil.decorateUrl(CHANNELS[1].contentUrl || '', this.isDark),
        controller: this.toolsController
      })
        .width('100%')
        .layoutWeight(1)
        .domStorageAccess(true)
        .javaScriptAccess(true)
        .imageAccess(true)
        .onControllerAttached(() => {
          WebUtil.applyUserAgent(this.toolsController);
        })
        .onPageEnd(() => {
          WebUtil.inject(this.toolsController, WebUtil.CLEAN_JS);
          WebUtil.inject(this.toolsController, WebUtil.MAP_CLEAN_JS);
        })
        .onWindowNew((event: OnWindowNewEvent) => {
          // 地图链接是 target="_blank"，新窗口会丢失 UA/APP 参数并导致返回键异常。
          // 取消新窗口，改在当前 WebView 内导航并补上 APP 内嵌参数。
          const target: string = event.targetUrl;
          event.handler.setWebController(null);
          const rewritten: string = WebUtil.interceptNavigation(target, this.isDark);
          this.toolsController.loadUrl(rewritten ? rewritten : WebUtil.decorateUrl(target, this.isDark));
        })
        .onLoadIntercept((event: OnLoadInterceptEvent) => {
          // 只拦截主框架导航，XHR/子资源放行，避免误伤页面数据请求导致空白。
          if (!event.data.isMainFrame()) {
            return false;
          }
          const target: string = event.data.getRequestUrl();
          const rewritten: string = WebUtil.interceptNavigation(target, this.isDark);
          if (rewritten) {
            this.toolsController.loadUrl(rewritten);
            return true;
          }
          return false;
        })
    }
    .width('100%')
    .layoutWeight(1)
  }
}
