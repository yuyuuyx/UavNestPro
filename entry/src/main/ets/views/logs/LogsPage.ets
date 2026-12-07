import { formatDateTime } from '../../common/Formatters';
import { LogFormatter } from '../../common/LogFormatter';
import { AppStrings, Language, languageOf } from '../../localization/AppStrings';
import { TextId } from '../../localization/TextId';
import { AuditLog } from '../../model/AuditLog';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { AppIconButton } from '../../components/AppIconButton';
import { EmptyState } from '../../components/EmptyState';

/** 后台日志全屏页。 */
@Component
export struct LogsPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop logs: AuditLog[] = [];
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;
  onBack: () => void = () => {
  };
  onClear: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private language(): Language {
    return languageOf(this.languageCode);
  }

  build() {
    Column() {
      Row({ space: Dimens.GAP_MD }) {
        AppIconButton({
          symbol: $r('sys.symbol.chevron_left'),
          buttonSize: 40,
          iconSize: 20,
          onTap: () => this.onBack()
        })
        Column() {
          Text(AppStrings.text(TextId.LogsTitle, this.language()))
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
          Text(AppStrings.format(TextId.LogsCount, this.language(), this.logs.length.toString()))
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text(AppStrings.text(TextId.LogsClear, this.language()))
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().danger)
          .padding({ left: 12, right: 12, top: 7, bottom: 7 })
          .borderRadius(Dimens.RADIUS_MEDIUM)
          .backgroundColor(this.scheme().surface)
          .border({ width: 1, color: this.scheme().border })
          .onClick(() => this.onClear())
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: 8, bottom: Dimens.GAP_LG })

      if (this.logs.length === 0) {
        EmptyState({
          message: AppStrings.text(TextId.LogsEmpty, this.language()),
          symbol: $r('sys.symbol.list_bullet')
        })
      } else {
        List({ space: 10 }) {
          ForEach(this.logs, (log: AuditLog) => {
            ListItem() {
              Column() {
                Row() {
                  Text(formatDateTime(log.time))
                    .fontSize(Dimens.FONT_CAPTION)
                    .fontColor(this.scheme().textTertiary)
                    .layoutWeight(1)
                  Text(log.actor === 'system' ? AppStrings.text(TextId.SystemActor, this.language()) : log.actor)
                    .fontSize(Dimens.FONT_SMALL)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.scheme().textSecondary)
                }
                .width('100%')

                Text(LogFormatter.action(log, this.language()))
                  .width('100%')
                  .fontSize(Dimens.FONT_BODY)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(LogFormatter.color(log, this.scheme()))
                  .margin({ top: 5 })

                Text(LogFormatter.detail(log, this.language()))
                  .width('100%')
                  .fontSize(Dimens.FONT_SMALL)
                  .lineHeight(18)
                  .fontColor(this.scheme().textTertiary)
                  .margin({ top: 2 })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
              .padding(Dimens.CARD_PADDING)
              .borderRadius(Dimens.CARD_RADIUS)
              .backgroundColor(this.scheme().surface)
              .border({ width: 1, color: this.scheme().border })
            }
          }, (log: AuditLog) => log.id)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }

      Text(AppStrings.text(TextId.LogsFooter, this.language()))
        .width('100%')
        .textAlign(TextAlign.Center)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: Dimens.GAP_MD, bottom: this.bottomInset })
    }
    .width('100%')
    .height('100%')
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL, top: this.topInset })
    .alignItems(HorizontalAlign.Start)
    .backgroundColor(this.scheme().pageBackground)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
