import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 搜索输入框。 */
@Component
export struct SearchField {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop value: string = '';
  @Prop placeholder: string = '';
  /** 打开后自动聚焦并弹出键盘。 */
  @Prop autoFocus: boolean = false;
  onValueChange: (value: string) => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private inputId(): string {
    return 'search_field_' + this.placeholder;
  }

  aboutToAppear(): void {
    if (this.autoFocus) {
      setTimeout(() => {
        focusControl.requestFocus(this.inputId());
      }, 120);
    }
  }

  build() {
    Row({ space: Dimens.GAP_SM }) {
      SymbolGlyph($r('sys.symbol.magnifyingglass'))
        .fontSize(Dimens.FONT_TITLE)
        .fontColor([this.scheme().textTertiary])
      TextInput({ text: this.value, placeholder: this.placeholder })
        .id(this.inputId())
        .layoutWeight(1)
        .height(40)
        .fontSize(Dimens.FONT_SMALL)
        .fontColor(this.scheme().textPrimary)
        .placeholderColor(this.scheme().textDisabled)
        .backgroundColor(Color.Transparent)
        .borderRadius(0)
        .padding({ left: 0, right: 0 })
        .defaultFocus(this.autoFocus)
        .onFocus(() => AppStorage.setOrCreate('searchFieldFocused', true))
        .onBlur(() => AppStorage.setOrCreate('searchFieldFocused', false))
        .onChange((value: string) => this.onValueChange(value))
    }
    .width('100%')
    .height(Dimens.INPUT_HEIGHT_COMPACT)
    .padding({ left: Dimens.GAP_MD, right: Dimens.GAP_MD })
    .borderRadius(Dimens.RADIUS_MEDIUM)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
  }
}
