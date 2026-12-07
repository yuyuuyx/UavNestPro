import { AlertLevel } from '../model/Alert';
import { alertLevelText } from '../common/Formatters';
import { Language, languageOf } from '../localization/AppStrings';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { alertLevelStyleOf } from '../theme/StatusStyles';
import { Dimens } from '../theme/Dimens';

/** 告警等级标签。 */
@Component
export struct AlertLevelChip {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop level: AlertLevel = AlertLevel.Info;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private language(): Language {
    return languageOf(this.languageCode);
  }

  build() {
    Text(alertLevelText(this.level, this.language()))
      .fontSize(Dimens.FONT_CAPTION)
      .fontWeight(FontWeight.Medium)
      .fontColor(alertLevelStyleOf(this.level, this.scheme()).foreground)
      .padding({ left: Dimens.GAP_SM, right: Dimens.GAP_SM, top: 3, bottom: 3 })
      .borderRadius(Dimens.RADIUS_PILL)
      .backgroundColor(alertLevelStyleOf(this.level, this.scheme()).background)
  }
}
