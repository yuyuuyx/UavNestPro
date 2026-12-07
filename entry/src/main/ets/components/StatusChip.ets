import { Language, languageOf } from '../localization/AppStrings';
import { NestStatus } from '../model/Nest';
import { statusText } from '../common/Formatters';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { statusStyleOf } from '../theme/StatusStyles';
import { Dimens } from '../theme/Dimens';

/** 机巢状态标签。 */
@Component
export struct StatusChip {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop status: NestStatus = NestStatus.Offline;
  @Prop showDot: boolean = true;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private language(): Language {
    return languageOf(this.languageCode);
  }

  build() {
    Row({ space: Dimens.GAP_XS }) {
      if (this.showDot) {
        Row()
          .width(6)
          .height(6)
          .borderRadius(3)
          .backgroundColor(statusStyleOf(this.status, this.scheme()).foreground)
      }
      Text(statusText(this.status, this.language()))
        .fontSize(Dimens.FONT_CAPTION)
        .fontWeight(FontWeight.Medium)
        .fontColor(statusStyleOf(this.status, this.scheme()).foreground)
    }
    .padding({ left: Dimens.GAP_SM, right: Dimens.GAP_SM, top: 4, bottom: 4 })
    .borderRadius(Dimens.RADIUS_PILL)
    .backgroundColor(statusStyleOf(this.status, this.scheme()).background)
  }
}
