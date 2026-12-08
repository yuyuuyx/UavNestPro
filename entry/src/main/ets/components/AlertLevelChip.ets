import { AlertLevel } from '../model/Alert';
import { alertLevelText } from '../common/Formatters';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { alertLevelStyleOf } from '../theme/StatusStyles';
import { Dimens } from '../theme/Dimens';

/** 告警等级标签。 */
@Component
export struct AlertLevelChip {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop level: AlertLevel = AlertLevel.Info;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Text(alertLevelText(this.level))
      .fontSize(Dimens.FONT_CAPTION)
      .fontWeight(FontWeight.Medium)
      .fontColor(alertLevelStyleOf(this.level, this.scheme()).foreground)
      .padding({ left: Dimens.GAP_SM, right: Dimens.GAP_SM, top: 3, bottom: 3 })
      .borderRadius(Dimens.RADIUS_PILL)
      .backgroundColor(alertLevelStyleOf(this.level, this.scheme()).background)
  }
}
