import { Article } from '../model/Models';
import { ThemeColor, UIUtils } from '../utils/UIUtils';

/**
 * 攻略文章列表项
 * 布局参照 Android 版 lib_game_strategy_more_list_item / strategy_collection_item：
 * 左侧标题(16sp) + 来源/时间(12sp)，右侧缩略图 100x70
 */
@Component
export struct GuideItem {
  @Prop article: Article;
  @StorageProp('isDark') isDark: boolean = false;
  onItemClick?: (article: Article) => void;

  build() {
    Row({ space: 12 }) {
      Column({ space: 8 }) {
        Text(this.article.title)
          .fontSize(16)
          .fontColor(ThemeColor.TEXT1)
          .fontWeight(FontWeight.Medium)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .lineHeight(22)
          .alignSelf(ItemAlign.Start)

        Row({ space: 8 }) {
          Text('攻略')
            .fontSize(11)
            .fontColor(ThemeColor.BRAND)
            .backgroundColor(ThemeColor.BRAND_LIGHT)
            .borderRadius(3)
            .padding({ left: 5, right: 5, top: 1, bottom: 1 })
          if (this.article.publishTime) {
            Text(this.article.publishTime)
              .fontSize(12)
              .fontColor(ThemeColor.TEXT3)
          }
        }
        .alignSelf(ItemAlign.Start)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.SpaceBetween)
      .height(76)

      // 右侧缩略图
      Stack() {
        Column()
          .width(100)
          .height(70)
          .borderRadius(4)
          .linearGradient({
            angle: 135,
            colors: [[UIUtils.colorForKey(this.article.title), 0], [UIUtils.gradientEnd(this.isDark), 1]]
          })
        Image(this.article.cover)
          .width(100)
          .height(70)
          .borderRadius(4)
          .objectFit(ImageFit.Cover)
      }
      .width(100)
      .height(70)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .backgroundColor(ThemeColor.BG_CARD)
    .onClick(() => {
      if (this.onItemClick) {
        this.onItemClick(this.article);
      }
    })
  }
}
