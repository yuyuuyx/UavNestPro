import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 按钮类型。 */
export enum ButtonKind {
  Primary = 0,
  Secondary = 1,
  Ghost = 2,
  Danger = 3
}

/**
 * 通用按钮。
 *
 * 通过 ButtonKind 区分主按钮、次按钮、轻量按钮与危险按钮，保证全站按钮样式一致。
 */
@Component
export struct AppButton {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop label: string = '';
  @Prop kind: ButtonKind = ButtonKind.Primary;
  @Prop loading: boolean = false;
  @Prop isEnabled: boolean = true;
  @Prop compact: boolean = false;
  onTap: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private labelColor(): string {
    const scheme: ColorScheme = this.scheme();
    if (this.kind === ButtonKind.Primary) {
      return scheme.onAccent;
    }
    if (this.kind === ButtonKind.Danger) {
      return scheme.danger;
    }
    return scheme.accent;
  }

  private fillColor(): string {
    const scheme: ColorScheme = this.scheme();
    if (this.kind === ButtonKind.Primary) {
      return scheme.accent;
    }
    if (this.kind === ButtonKind.Secondary) {
      return scheme.surface;
    }
    if (this.kind === ButtonKind.Danger) {
      return scheme.dangerSoft;
    }
    return '#00000000';
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Text(this.label)
        .fontSize(this.compact ? Dimens.FONT_SMALL : Dimens.FONT_TITLE)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.labelColor())
        .letterSpacing(this.compact ? 0.4 : 1.2)
        .visibility(this.loading ? Visibility.Hidden : Visibility.Visible)
      if (this.loading) {
        LoadingProgress()
          .width(Dimens.ICON_MEDIUM)
          .height(Dimens.ICON_MEDIUM)
          .color(this.kind === ButtonKind.Primary ? this.scheme().onAccent : this.scheme().accent)
      }
    }
    .width('100%')
    .height(this.compact ? Dimens.BUTTON_HEIGHT_COMPACT : Dimens.BUTTON_HEIGHT)
    .borderRadius(Dimens.RADIUS_PILL)
    .backgroundColor(this.fillColor())
    .border({
      width: this.kind === ButtonKind.Primary ? 0 : 1,
      color: this.kind === ButtonKind.Danger ? this.scheme().danger : this.scheme().border
    })
    .opacity(this.isEnabled && !this.loading ? 1 : 0.45)
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
    .onClick(() => {
      if (this.isEnabled && !this.loading) {
        this.onTap();
      }
    })
  }
}
