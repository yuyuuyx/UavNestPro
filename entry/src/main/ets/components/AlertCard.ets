import {
  alertTypeText,
  formatDateTime,
  formatRelativeTime
} from '../common/Formatters';
import { AppStrings, Language, languageOf } from '../localization/AppStrings';
import { TextId } from '../localization/TextId';
import { AlertRecord, AlertState } from '../model/Alert';
import { AlertLevelChip } from './AlertLevelChip';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 告警卡片：支持展开详情、标记已读、处理完成与多选。 */
@Component
export struct AlertCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop alert: AlertRecord = new AlertRecord();
  @Prop nestName: string = '';
  @Prop nestDeviceId: string = '';
  @Prop selectMode: boolean = false;
  @Prop selected: boolean = false;
  @Prop expanded: boolean = false;
  onToggleSelect: () => void = () => {
  };
  onToggleExpand: () => void = () => {
  };
  onRead: () => void = () => {
  };
  onResolve: () => void = () => {
  };
  onLongPress: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private language(): Language {
    return languageOf(this.languageCode);
  }

  private valueText(): string {
    if (this.alert.binary) {
      return AppStrings.text(TextId.AlertValueTriggered, this.language());
    }
    return this.alert.value.toString() + ' ' + this.alert.unit;
  }

  private thresholdText(): string {
    if (this.alert.binary) {
      return AppStrings.text(TextId.AlertThresholdBinary, this.language());
    }
    return AppStrings.format(TextId.AlertThresholdUpper, this.language(),
      this.alert.threshold.toString() + ' ' + this.alert.unit);
  }

  build() {
    Column() {
      Row({ space: Dimens.GAP_SM }) {
        if (this.selectMode) {
          Stack({ alignContent: Alignment.Center }) {
            if (this.selected) {
              SymbolGlyph($r('sys.symbol.checkmark'))
                .fontSize(Dimens.FONT_CAPTION)
                .fontColor([Color.White])
            }
          }
          .width(20)
          .height(20)
          .borderRadius(10)
          .backgroundColor(this.selected ? this.scheme().accent : Color.Transparent)
          .border({
            width: 1.5,
            color: this.selected ? this.scheme().accent : this.scheme().textDisabled
          })
        }
        Text(alertTypeText(this.alert.type, this.language()) + ' · ' + this.nestName)
          .fontSize(Dimens.FONT_BODY)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        AlertLevelChip({ level: this.alert.level })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Row({ space: Dimens.GAP_SM }) {
        Text(formatDateTime(this.alert.time) + ' · ' + formatRelativeTime(this.alert.time, this.language()))
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
        Text(AppStrings.text(this.alert.state === AlertState.Pending ? TextId.AlertPending : TextId.AlertDone,
          this.language()))
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.alert.state === AlertState.Pending ? this.scheme().danger : this.scheme().success)
        if (!this.alert.read) {
          Text(AppStrings.text(TextId.AlertUnread, this.language()))
            .fontSize(Dimens.FONT_CAPTION)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.scheme().accent)
        }
      }
      .width('100%')
      .margin({ top: Dimens.GAP_XS })

      if (this.expanded) {
        Column() {
          Text(AppStrings.format(TextId.AlertDetailLine, this.language(), this.valueText(),
              this.thresholdText(), this.nestDeviceId))
            .width('100%')
            .fontSize(Dimens.FONT_SMALL)
            .lineHeight(18)
            .fontColor(this.scheme().textSecondary)
            .padding({ top: Dimens.GAP_SM })

          Row({ space: Dimens.GAP_SM }) {
            if (!this.alert.read) {
              this.actionButton(AppStrings.text(TextId.AlertReadAction, this.language()), false,
                () => this.onRead())
            }
            if (this.alert.state === AlertState.Pending) {
              this.actionButton(AppStrings.text(TextId.AlertResolveAction, this.language()), true,
                () => this.onResolve())
            }
            Blank()
          }
          .width('100%')
          .margin({ top: Dimens.GAP_MD })
        }
        .width('100%')
        .margin({ top: Dimens.GAP_SM })
        .padding({ top: Dimens.GAP_SM })
        .border({ width: { top: 1 }, color: { top: this.scheme().border }, style: BorderStyle.Dashed })
      }
    }
    .width('100%')
    .padding(Dimens.CARD_PADDING)
    .borderRadius(Dimens.CARD_RADIUS)
    .backgroundColor(this.scheme().surface)
    .border({
      width: this.selected ? 1.5 : 1,
      color: this.selected ? this.scheme().accent : this.scheme().border
    })
    .opacity(this.alert.read ? 0.86 : 1)
    .onClick(() => {
      if (this.selectMode) {
        this.onToggleSelect();
      } else {
        this.onToggleExpand();
      }
    })
    .parallelGesture(LongPressGesture({ repeat: false, duration: 500 })
      .onAction(() => {
        if (!this.selectMode) {
          this.onLongPress();
        }
      }))
  }

  @Builder
  actionButton(label: string, primary: boolean, action: () => void) {
    Text(label)
      .fontSize(Dimens.FONT_CAPTION)
      .fontColor(primary ? this.scheme().onAccent : this.scheme().textSecondary)
      .backgroundColor(primary ? this.scheme().accent : this.scheme().surfaceMuted)
      .border({ width: primary ? 0 : 1, color: this.scheme().border })
      .padding({ left: 12, right: 12, top: 7, bottom: 7 })
      .borderRadius(Dimens.RADIUS_SMALL)
      .onClick(action)
  }
}
