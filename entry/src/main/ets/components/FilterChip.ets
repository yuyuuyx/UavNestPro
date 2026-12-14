import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 顶部文字筛选页签。 */
@Component
export struct FilterChip {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop label: string = '';
  @Prop count: number = 0;
  @Prop active: boolean = false;
  onTap: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Column() {
      Row({ space: 3 }) {
        Text(this.label)
          .fontSize(Dimens.FONT_BODY)
          .fontWeight(this.active ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.active ? this.scheme().textPrimary : this.scheme().textTertiary)
        Text(this.count.toString())
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.active ? this.scheme().accent : this.scheme().textDisabled)
          .margin({ top: 2 })
      }
      Row()
        .width(18)
        .height(3)
        .borderRadius(2)
        .backgroundColor(this.active ? this.scheme().accent : Color.Transparent)
        .margin({ top: 6 })
    }
    .alignItems(HorizontalAlign.Center)
    .padding({ left: 2, right: 2 })
    .animation({ duration: 180, curve: Curve.EaseOut })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
    .onClick(() => this.onTap())
  }
}
