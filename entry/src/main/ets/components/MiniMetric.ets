import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 机巢卡片内的小指标：数值 + 单位 + 名称。 */
@Component
export struct MiniMetric {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop value: string = '--';
  @Prop unit: string = '';
  @Prop label: string = '';

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Column() {
      Row({ space: 2 }) {
        Text(this.value)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
        if (this.unit.length > 0) {
          Text(this.unit)
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
            .margin({ bottom: 2 })
        }
      }
      .alignItems(VerticalAlign.Bottom)

      Text(this.label)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: 2 })
        .maxLines(1)
    }
    .layoutWeight(1)
    .padding({ top: Dimens.GAP_SM, bottom: Dimens.GAP_SM })
    .borderRadius(Dimens.RADIUS_SMALL)
    .backgroundColor(this.scheme().surfaceMuted)
  }
}
