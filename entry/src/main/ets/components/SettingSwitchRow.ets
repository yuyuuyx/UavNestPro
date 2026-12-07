import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 设置列表开关行。 */
@Component
export struct SettingSwitchRow {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop symbol: Resource = $r('sys.symbol.bell');
  @Prop iconColor: string = '#2563EB';
  @Prop label: string = '';
  @Prop isOn: boolean = false;
  onSwitch: (isOn: boolean) => void = () => {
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
        .fontColor(this.scheme().textPrimary)
        .layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: this.isOn })
        .selectedColor(this.scheme().accent)
        .onChange((isOn: boolean) => this.onSwitch(isOn))
    }
    .width('100%')
    .height(Dimens.SETTING_ROW_HEIGHT)
    .padding({ left: Dimens.CARD_PADDING, right: Dimens.CARD_PADDING })
  }
}
