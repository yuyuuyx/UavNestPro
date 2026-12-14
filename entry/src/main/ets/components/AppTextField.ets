import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/**
 * 带标签与错误提示的输入框。
 *
 * 密码输入支持明文切换，错误状态使用危险色描边。
 */
@Component
export struct AppTextField {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop placeholder: string = '';
  @Prop password: boolean = false;
  @Prop errorText: string = '';
  @Prop maxLength: number = 32;
  @Prop compact: boolean = false;
  onValueChange: (value: string) => void = () => {
  };
  onSubmitted: () => void = () => {
  };

  @State private focused: boolean = false;
  @State private revealed: boolean = false;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private fieldBorderColor(): string {
    const scheme: ColorScheme = this.scheme();
    if (this.errorText.length > 0) {
      return scheme.danger;
    }
    return this.focused ? scheme.accent : scheme.border;
  }

  build() {
    Column() {
      if (this.label.length > 0) {
        Text(this.label)
          .width('100%')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textTertiary)
          .margin({ bottom: Dimens.GAP_SM })
      }
      Row() {
        TextInput({ text: this.value, placeholder: this.placeholder })
          .type(this.password && !this.revealed ? InputType.Password : InputType.Normal)
          .showPasswordIcon(false)
          .maxLength(this.maxLength)
          .height('100%')
          .layoutWeight(1)
          .padding({ left: Dimens.GAP_LG, right: Dimens.GAP_SM })
          .backgroundColor(Color.Transparent)
          .fontSize(Dimens.FONT_BODY)
          .fontColor(this.scheme().textPrimary)
          .caretColor(this.scheme().accent)
          .placeholderColor(this.scheme().placeholder)
          .placeholderFont({ size: Dimens.FONT_BODY })
          .borderRadius(0)
          .onChange((value: string) => this.onValueChange(value))
          .onFocus(() => {
            this.focused = true;
          })
          .onBlur(() => {
            this.focused = false;
          })
          .onSubmit(() => this.onSubmitted())
        if (this.password) {
          Row() {
            SymbolGlyph(this.revealed ? $r('sys.symbol.eye') : $r('sys.symbol.eye_slash'))
              .fontSize(Dimens.ICON_SMALL)
              .fontColor([this.scheme().textTertiary])
          }
          .width(Dimens.ICON_BUTTON)
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.86 })
          .onClick(() => {
            this.revealed = !this.revealed;
          })
        }
      }
      .width('100%')
      .height(this.compact ? Dimens.INPUT_HEIGHT_COMPACT : Dimens.INPUT_HEIGHT)
      .backgroundColor(this.scheme().inputBackground)
      .border({ width: 1, color: this.fieldBorderColor() })
      .borderRadius(this.compact ? Dimens.RADIUS_SMALL : Dimens.RADIUS_PILL)
      .clip(true)

      if (this.errorText.length > 0) {
        Text(this.errorText)
          .width('100%')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().danger)
          .margin({ top: Dimens.GAP_XS, left: Dimens.GAP_SM })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
