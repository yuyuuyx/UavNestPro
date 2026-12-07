import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 首页大号快捷操作按钮。 */
@Component
export struct QuickActionButton {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop symbol: Resource = $r('sys.symbol.arrow_clockwise');
  @Prop label: string = '';
  @Prop primary: boolean = false;
  onTap: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Row({ space: Dimens.GAP_SM }) {
      SymbolGlyph(this.symbol)
        .fontSize(Dimens.FONT_BODY)
        .fontColor([this.primary ? this.scheme().onAccent : this.scheme().accent])
      Text(this.label)
        .fontSize(Dimens.FONT_BODY)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.primary ? this.scheme().onAccent : this.scheme().textSecondary)
    }
    .layoutWeight(1)
    .height(50)
    .justifyContent(FlexAlign.Center)
    .borderRadius(Dimens.RADIUS_MEDIUM)
    .backgroundColor(this.primary ? this.scheme().accent : this.scheme().surface)
    .border({ width: this.primary ? 0 : 1, color: this.scheme().border })
    .shadow({ radius: 12, color: this.scheme().shadow, offsetX: 0, offsetY: 4 })
    .onClick(() => this.onTap())
  }
}
