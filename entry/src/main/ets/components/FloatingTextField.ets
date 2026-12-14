import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/**
 * 浮动标签输入框。
 *
 * 未输入且未聚焦时标签显示在框内；聚焦或有内容后标签缩小并移到框上方，
 * 之后一直保持在上方，不会退回到框内。
 */
@Component
export struct FloatingTextField {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop password: boolean = false;
  @Prop errorText: string = '';
  @Prop maxLength: number = 32;
  onValueChange: (value: string) => void = () => {
  };
  onSubmitted: () => void = () => {
  };

  @State private focused: boolean = false;
  @State private revealed: boolean = false;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private floated(): boolean {
    return this.focused || this.value.length > 0;
  }

  private fieldBorderColor(): string {
    if (this.errorText.length > 0) {
      return this.scheme().danger;
    }
    return this.focused ? this.scheme().accent : this.scheme().border;
  }

  build() {
    Column() {
      Stack({ alignContent: Alignment.TopStart }) {
        Row() {
          TextInput({ text: this.value })
            .type(this.password && !this.revealed ? InputType.Password : InputType.Normal)
            .showPasswordIcon(false)
            .maxLength(this.maxLength)
            .height('100%')
            .layoutWeight(1)
            .padding({
              left: 18,
              right: this.password ? 44 : 18,
              top: this.floated() ? 18 : 0
            })
            .backgroundColor(Color.Transparent)
            .fontSize(Dimens.FONT_BODY)
            .fontColor(this.scheme().textPrimary)
            .caretColor(this.scheme().accent)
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
            .width(44)
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.86 })
            .onClick(() => {
              this.revealed = !this.revealed;
            })
          }
        }
        .width('100%')
        .height('100%')

        Text(this.label)
          .fontSize(this.floated() ? Dimens.FONT_CAPTION : Dimens.FONT_BODY)
          .fontColor(this.floated() ?
            (this.focused ? this.scheme().accent : this.scheme().textTertiary) : this.scheme().placeholder)
          .position({ x: 18, y: this.floated() ? 7 : 19 })
          .hitTestBehavior(HitTestMode.None)
          .animation({ duration: 160, curve: Curve.EaseOut })
      }
      .width('100%')
      .height(Dimens.INPUT_HEIGHT)
      .backgroundColor(this.scheme().inputBackground)
      .border({ width: 1, color: this.fieldBorderColor() })
      .borderRadius(Dimens.RADIUS_PILL)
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