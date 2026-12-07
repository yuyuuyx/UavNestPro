import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 空状态占位。 */
@Component
export struct EmptyState {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop message: string = '';
  @Prop symbol: Resource = $r('sys.symbol.doc_text');
  @Prop minHeight: number = 160;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Column({ space: Dimens.GAP_MD }) {
      SymbolGlyph(this.symbol)
        .fontSize(30)
        .fontColor([this.scheme().textDisabled])
      Text(this.message)
        .fontSize(Dimens.FONT_SMALL)
        .fontColor(this.scheme().textTertiary)
        .textAlign(TextAlign.Center)
    }
    .width('100%')
    .constraintSize({ minHeight: this.minHeight })
    .justifyContent(FlexAlign.Center)
    .borderRadius(Dimens.CARD_RADIUS)
    .border({ width: 1, color: this.scheme().border, style: BorderStyle.Dashed })
  }
}
