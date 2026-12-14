import { ThemeMode, schemeOf, themeModeOf, ColorScheme } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';
import { AppMaterial } from '../common/AppMaterial';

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
  @Prop buttonSize: number = Dimens.ICON_BUTTON;
  @Prop iconSize: number = Dimens.ICON_MEDIUM;
  /** 是否使用不透明底色（标题栏等悬浮在滚动内容之上的位置）。 */
  @Prop opaque: boolean = false;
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
    return this.opaque ? scheme.surface : scheme.surfaceElevated;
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
      SymbolGlyph(this.symbol)
        .fontSize(this.iconSize)
        .fontColor([this.iconColor()])
        .renderingStrategy(SymbolRenderingStrategy.SINGLE)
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
    .systemMaterial(AppMaterial.overlay())
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.86 })
    .onClick(() => this.onTap())
  }
}
