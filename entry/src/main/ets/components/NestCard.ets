import {
  formatReading,
  formatRelativeTime,
  lidText,
  workModeText
} from '../common/Formatters';
import { AppStrings, Language, languageOf } from '../localization/AppStrings';
import { TextId } from '../localization/TextId';
import { ChargingState, Nest, NestStatus } from '../model/Nest';
import { MiniMetric } from './MiniMetric';
import { StatusChip } from './StatusChip';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 机巢卡片。 */
@Component
export struct NestCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop nest: Nest = new Nest();
  @Prop selectMode: boolean = false;
  @Prop selected: boolean = false;
  onOpen: () => void = () => {
  };
  onToggleSelect: () => void = () => {
  };
  onLongPress: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private language(): Language {
    return languageOf(this.languageCode);
  }

  private chargingValue(): string {
    return this.nest.charging === ChargingState.Charging ?
      AppStrings.text(TextId.ChargingActive, this.language()) :
      AppStrings.text(TextId.ChargingIdle, this.language());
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
        } else {
          Row()
            .width(8)
            .height(8)
            .borderRadius(4)
            .backgroundColor(this.nest.status === NestStatus.Online ? this.scheme().statusOnline :
              this.nest.status === NestStatus.Alarm ? this.scheme().statusAlarm :
                this.nest.status === NestStatus.Charging ? this.scheme().statusCharging : this.scheme().statusOffline)
        }
        Text(this.nest.name)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        StatusChip({ status: this.nest.status })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text(this.nest.deviceId + ' · ' + this.nest.address)
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: Dimens.GAP_XS })
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Row({ space: Dimens.GAP_SM }) {
        MiniMetric({
          value: formatReading(this.nest.temperature, 1),
          unit: '℃',
          label: AppStrings.text(TextId.DetailSensorTemperature, this.language())
        })
        MiniMetric({
          value: formatReading(this.nest.humidity),
          unit: '%',
          label: AppStrings.text(TextId.DetailSensorHumidity, this.language())
        })
        MiniMetric({
          value: formatReading(this.nest.illuminance),
          unit: 'lx',
          label: AppStrings.text(TextId.DetailSensorIlluminance, this.language())
        })
        MiniMetric({
          value: this.chargingValue(),
          unit: '',
          label: AppStrings.text(TextId.DetailSensorCharging, this.language())
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_MD })

      Row() {
        Text(AppStrings.format(TextId.CardLidMode, this.language(), lidText(this.nest.lid, this.language()),
          workModeText(this.nest.mode, this.language())))
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
          .layoutWeight(1)
        Text(AppStrings.format(TextId.CardUpdated, this.language(),
          formatRelativeTime(this.nest.updatedAt, this.language())))
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.nest.status === NestStatus.Alarm ? this.scheme().danger : this.scheme().textTertiary)
      }
      .width('100%')
      .margin({ top: Dimens.GAP_MD })
    }
    .width('100%')
    .padding(Dimens.CARD_PADDING)
    .borderRadius(Dimens.RADIUS_MEDIUM)
    .backgroundColor(this.scheme().surface)
    .border({
      width: this.selected ? 1.5 : 1,
      color: this.selected ? this.scheme().accent : this.scheme().border
    })
    .shadow({ radius: 10, color: this.scheme().shadow, offsetX: 0, offsetY: 3 })
    .onClick(() => {
      if (this.selectMode) {
        this.onToggleSelect();
      } else {
        this.onOpen();
      }
    })
    .parallelGesture(LongPressGesture({ repeat: false, duration: 500 })
      .onAction(() => {
        if (!this.selectMode) {
          this.onLongPress();
        }
      }))
  }
}
