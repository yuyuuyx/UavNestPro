import { Dimens } from '../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';

/** 首页统计卡。 */
@Component
export struct HomeStatCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop symbol: Resource = $r('sys.symbol.house');
  @Prop value: string = '0';
  @Prop label: string = '';
  @Prop accent: string = '#2563EB';
  @Prop gradientStart: string = '#E9F2FF';
  @Prop gradientEnd: string = '#D7E7FF';

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Row({ space: 10 }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph(this.symbol)
          .fontSize(20)
          .fontColor([this.accent])
      }
      .width(38)
      .height(38)
      .borderRadius(13)
      .backgroundColor('rgba(255, 255, 255, 0.68)')

      Column({ space: 2 }) {
        Text(this.value)
          .fontSize(26)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.label)
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .layoutWeight(1)
    .height(82)
    .padding({ left: 14, right: 12, top: 10, bottom: 10 })
    .alignItems(VerticalAlign.Center)
    .borderRadius(Dimens.HOME_CARD_RADIUS)
    .linearGradient({
      angle: 135,
      colors: [[this.gradientStart, 0.0], [this.gradientEnd, 1.0]]
    })
    .border({ width: 1, color: this.scheme().homeGlassBorder })
    .shadow({ radius: 14, color: this.scheme().shadow, offsetX: 0, offsetY: 5 })
  }
}