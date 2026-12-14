import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 设置列表行：彩色图标 + 标题 + 右侧值 + 箭头。 */
@Component
export struct SettingRow {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop symbol: Resource = $r('sys.symbol.gearshape');
  @Prop iconColor: string = '#2563EB';
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop showChevron: boolean = true;
  @Prop danger: boolean = false;
  onTap: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Row({ space: Dimens.GAP_MD }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph(this.symbol)
          .fontSize(Dimens.FONT_SMALL)
          .fontColor([Color.White])
      }
      .width(28)
      .height(28)
      .borderRadius(9)
      .backgroundColor(this.iconColor)

      Text(this.label)
        .fontSize(Dimens.FONT_BODY)
        .fontColor(this.danger ? this.scheme().danger : this.scheme().textPrimary)
        .layoutWeight(1)

      if (this.value.length > 0) {
        Text(this.value)
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textTertiary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      if (this.showChevron) {
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(Dimens.FONT_SMALL)
          .fontColor([this.scheme().textDisabled])
      }
    }
    .width('100%')
    .height(Dimens.SETTING_ROW_HEIGHT)
    .padding({ left: Dimens.CARD_PADDING, right: Dimens.CARD_PADDING })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
    .onClick(() => this.onTap())
  }
}
