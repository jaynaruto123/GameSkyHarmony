import { UIUtils } from '../utils/UIUtils';

/**
 * 游戏封面组件
 * 优先加载真实网络封面；加载失败时降级为渐变 + 游戏名首字
 */
@Component
export struct GameCover {
  @Prop name: string = '';
  @Prop coverUrl: string = '';
  @Prop coverWidth: number = 64;
  @Prop coverHeight: number = 84;
  @Prop radius: number = 6;
  @State loadFailed: boolean = false;
  @StorageProp('isDark') isDark: boolean = false;

  private color: string = '';

  aboutToAppear(): void {
    this.color = UIUtils.colorForKey(this.name);
  }

  build() {
    Stack() {
      // 渐变兜底背景（末端色随深浅模式变化）
      Column()
        .width(this.coverWidth)
        .height(this.coverHeight)
        .borderRadius(this.radius)
        .linearGradient({
          angle: 135,
          colors: [[this.color, 0], [UIUtils.gradientEnd(this.isDark), 1]]
        })

      if (this.coverUrl && !this.loadFailed) {
        // 真实网络封面
        Image(this.coverUrl)
          .width(this.coverWidth)
          .height(this.coverHeight)
          .borderRadius(this.radius)
          .objectFit(ImageFit.Cover)
          .onError(() => { this.loadFailed = true; })
      } else {
        // 降级：首字占位
        Text(UIUtils.firstChar(this.name))
          .fontSize(this.coverWidth * 0.5)
          .fontColor(Color.White)
          .opacity(0.9)
          .fontWeight(FontWeight.Bolder)
      }
    }
    .width(this.coverWidth)
    .height(this.coverHeight)
  }
}
