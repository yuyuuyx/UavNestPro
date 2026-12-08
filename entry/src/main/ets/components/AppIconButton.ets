import { ThemeMode, schemeOf, themeModeOf, ColorScheme } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/**
 * 圆形图标按钮。
 *
 * 图标统一使用系统 SymbolGlyph，避免依赖位图资源。
 */
@Component
export struct AppIconButton {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop symbol: Resource = $r('sys.symbol.plus');
  @Prop primary: boolean = false;
  @Prop danger: boolean = false;
  /** 用三个圆点代替图标，用于“更多”入口。 */
  @Prop dots: boolean = false;
  @Prop buttonSize: number = Dimens.ICON_BUTTON;
  @Prop iconSize: number = Dimens.ICON_MEDIUM;
  onTap: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private fillColor(): string {
    const scheme: ColorScheme = this.scheme();
    if (this.primary) {
      return scheme.accent;
    }
    if (this.danger) {
      return scheme.dangerSoft;
    }
    return scheme.surfaceElevated;
  }

  private iconColor(): string {
    const scheme: ColorScheme = this.scheme();
    if (this.primary) {
      return scheme.onAccent;
    }
    return this.danger ? scheme.danger : scheme.textSecondary;
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.dots) {
        Row({ space: 5 }) {
          this.dot()
          this.dot()
          this.dot()
        }
      } else {
        SymbolGlyph(this.symbol)
          .fontSize(this.iconSize)
          .fontColor([this.iconColor()])
          .renderingStrategy(SymbolRenderingStrategy.SINGLE)
      }
    }
    .width(this.buttonSize)
    .height(this.buttonSize)
    .borderRadius(this.buttonSize / 2)
    .backgroundColor(this.fillColor())
    .border({ width: 1, color: this.primary ? this.scheme().accent : this.scheme().border })
    .shadow({
      radius: 12,
      color: this.scheme().shadow,
      offsetX: 0,
      offsetY: 4
    })
    .onClick(() => this.onTap())
  }

  @Builder
  dot() {
    Row()
      .width(5)
      .height(5)
      .borderRadius(2.5)
      .backgroundColor(this.iconColor())
  }
}
