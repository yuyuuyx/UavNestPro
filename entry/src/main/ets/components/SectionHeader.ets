import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 区块标题：主标题 + 数量 + 右侧文字操作。 */
@Component
export struct SectionHeader {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop title: string = '';
  @Prop countText: string = '';
  @Prop actionLabel: string = '';
  onAction: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Row() {
      Text(this.title)
        .fontSize(Dimens.FONT_TITLE)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
      if (this.countText.length > 0) {
        Text(this.countText)
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
          .margin({ left: Dimens.GAP_SM })
      }
      Blank()
      if (this.actionLabel.length > 0) {
        Text(this.actionLabel)
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().accent)
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
          .onClick(() => this.onAction())
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .margin({ top: Dimens.GAP_XL, bottom: Dimens.GAP_MD })
  }
}
