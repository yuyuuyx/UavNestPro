import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 首页指标磁贴：图标 + 数值 + 说明。 */
@Component
export struct MetricTile {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop symbol: Resource = $r('sys.symbol.house');
  @Prop value: string = '0';
  @Prop label: string = '';
  @Prop accent: string = '';

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private accentColor(): string {
    return this.accent.length > 0 ? this.accent : this.scheme().accent;
  }

  build() {
    Column() {
      Row() {
        Stack({ alignContent: Alignment.Center }) {
          SymbolGlyph(this.symbol)
            .fontSize(Dimens.FONT_SMALL)
            .fontColor([this.accentColor()])
        }
        .width(20)
        .height(20)
        .borderRadius(10)
        .backgroundColor(this.scheme().accentSoft)
        Blank()
      }
      .width('100%')

      Text(this.value)
        .width('100%')
        .fontSize(19)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
        .margin({ top: Dimens.GAP_SM })
      Text(this.label)
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: 2 })
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
    .padding(10)
    .borderRadius(Dimens.RADIUS_MEDIUM)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
  }
}
