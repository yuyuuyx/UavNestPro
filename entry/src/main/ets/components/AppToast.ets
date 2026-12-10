import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 底部浮层提示。 */
@Component
export struct AppToast {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  /** 底部手势区高度，提示条默认浮在安全区之上。 */
  @StorageProp('safeAreaBottom') bottomInset: number = 0;
  @Prop message: string = '';
  @Prop bottomOffset: number = Dimens.CONTENT_BOTTOM_SPACE;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Text(this.message)
      .fontSize(Dimens.FONT_SMALL)
      .fontColor(this.scheme().toastText)
      .backgroundColor(this.scheme().toastBackground)
      .padding({ left: Dimens.GAP_LG, right: Dimens.GAP_LG, top: 10, bottom: 10 })
      .borderRadius(Dimens.RADIUS_PILL)
      .constraintSize({ maxWidth: '86%' })
      .textAlign(TextAlign.Center)
      .shadow({ radius: 16, color: this.scheme().shadow, offsetX: 0, offsetY: 6 })
      .margin({ bottom: this.bottomOffset + this.bottomInset })
  }
}
