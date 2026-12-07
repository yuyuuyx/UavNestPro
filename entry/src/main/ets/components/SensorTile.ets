import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 详情页传感器读数磁贴：图标 + 名称 / 大号数值 + 小单位。 */
@Component
export struct SensorTile {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop symbol: Resource = $r('sys.symbol.thermometer');
  @Prop label: string = '';
  @Prop value: string = '--';
  @Prop unit: string = '';
  @Prop accent: string = '#2563EB';
  @Prop smallValue: boolean = false;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Column() {
      Row({ space: Dimens.GAP_SM }) {
        Stack({ alignContent: Alignment.Center }) {
          SymbolGlyph(this.symbol)
            .fontSize(Dimens.FONT_SMALL)
            .fontColor([this.accent])
        }
        .width(22)
        .height(22)
        .borderRadius(8)
        .backgroundColor(this.scheme().accentSoft)

        Text(this.label)
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textTertiary)
      }
      .width('100%')

      Row({ space: 3 }) {
        Text(this.value)
          .fontSize(this.smallValue ? 19 : 28)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.unit.length > 0) {
          Text(this.unit)
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().textTertiary)
            .margin({ bottom: 5 })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Bottom)
      .margin({ top: Dimens.GAP_SM })
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
    .padding(Dimens.GAP_MD)
    .borderRadius(Dimens.CARD_RADIUS)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
  }
}
