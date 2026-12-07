import {
  chargingText,
  formatCoordinate,
  formatReading,
  formatRelativeTime,
  lidText,
  workModeText
} from '../../common/Formatters';
import { AppStrings, Language, languageOf } from '../../localization/AppStrings';
import { TextId } from '../../localization/TextId';
import { NestCommand } from '../../model/Command';
import { LidState, Nest } from '../../model/Nest';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { AppIconButton } from '../../components/AppIconButton';
import { SensorTile } from '../../components/SensorTile';
import { StatusChip } from '../../components/StatusChip';

/** 机巢详情全屏页。 */
@Component
export struct NestDetailPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop nest: Nest = new Nest();
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;
  @Prop resultText: string = '';
  @Prop resultError: boolean = false;
  onClose: () => void = () => {
  };
  onCommand: (command: NestCommand) => void = () => {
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
          onTap: () => this.onClose()
        })

        Column() {
          Row({ space: Dimens.GAP_SM }) {
            Text(this.nest.name)
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.scheme().textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            StatusChip({ status: this.nest.status })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Text(this.nest.deviceId + ' · ' + workModeText(this.nest.mode, this.language()) + ' · ' +
            formatRelativeTime(this.nest.updatedAt, this.language()))
            .width('100%')
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
            .margin({ top: 5 })
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL, top: this.topInset + 8, bottom: 10 })

      Scroll() {
        Column() {
          Row({ space: Dimens.GAP_SM }) {
            SensorTile({
              symbol: $r('sys.symbol.thermometer'),
              label: AppStrings.text(TextId.DetailSensorTemperature, this.language()),
              value: formatReading(this.nest.temperature, 1),
              unit: '℃',
              accent: this.scheme().statusAlarm
            })
            SensorTile({
              symbol: $r('sys.symbol.drop'),
              label: AppStrings.text(TextId.DetailSensorHumidity, this.language()),
              value: formatReading(this.nest.humidity),
              unit: '%',
              accent: this.scheme().accent
            })
          }
          .width('100%')

          Row({ space: Dimens.GAP_SM }) {
            SensorTile({
              symbol: $r('sys.symbol.lightbulb'),
              label: AppStrings.text(TextId.DetailSensorIlluminance, this.language()),
              value: formatReading(this.nest.illuminance),
              unit: 'lx',
              accent: this.scheme().statusCharging
            })
            SensorTile({
              symbol: this.nest.lid === LidState.Open ? $r('sys.symbol.doors_and_windows_open') :
                $r('sys.symbol.doors_and_windows_closed'),
              label: AppStrings.text(TextId.DetailSensorLid, this.language()),
              value: lidText(this.nest.lid, this.language()),
              accent: this.scheme().info
            })
          }
          .width('100%')
          .margin({ top: Dimens.GAP_SM })

          Row({ space: Dimens.GAP_SM }) {
            SensorTile({
              symbol: $r('sys.symbol.bolt'),
              label: AppStrings.text(TextId.DetailSensorCharging, this.language()),
              value: chargingText(this.nest.charging, this.language()),
              accent: this.scheme().statusOnline
            })
            SensorTile({
              symbol: $r('sys.symbol.location_up'),
              label: AppStrings.text(TextId.DetailSensorCoordinates, this.language()),
              value: formatCoordinate(this.nest.longitude) + ', ' + formatCoordinate(this.nest.latitude),
              accent: this.scheme().sensorViolet,
              smallValue: true
            })
          }
          .width('100%')
          .margin({ top: Dimens.GAP_SM })

          Column({ space: Dimens.GAP_MD }) {
            this.infoRow(AppStrings.text(TextId.DetailAddress, this.language()), this.nest.address)
            this.infoRow(AppStrings.text(TextId.DetailDeviceId, this.language()), this.nest.deviceId)
            this.infoRow(AppStrings.text(TextId.DetailMode, this.language()),
              workModeText(this.nest.mode, this.language()))
            this.infoRow(AppStrings.text(TextId.DetailUpdated, this.language()),
              formatRelativeTime(this.nest.updatedAt, this.language()))
          }
          .width('100%')
          .padding(Dimens.GAP_MD)
          .borderRadius(Dimens.CARD_RADIUS)
          .backgroundColor(this.scheme().surfaceMuted)
          .margin({ top: Dimens.GAP_MD })

          Text(AppStrings.text(TextId.DetailControl, this.language()))
            .width('100%')
            .fontSize(Dimens.FONT_BODY)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
            .margin({ top: Dimens.GAP_LG, bottom: Dimens.GAP_MD })

          Row({ space: Dimens.GAP_SM }) {
            this.commandButton(TextId.CommandOpenLid, NestCommand.OpenLid, false)
            this.commandButton(TextId.CommandCloseLid, NestCommand.CloseLid, false)
          }
          .width('100%')

          Row({ space: Dimens.GAP_SM }) {
            this.commandButton(TextId.CommandStartCharging, NestCommand.StartCharging, false)
            this.commandButton(TextId.CommandStopCharging, NestCommand.StopCharging, false)
          }
          .width('100%')
          .margin({ top: Dimens.GAP_SM })

          Row() {
            this.commandButton(TextId.CommandEmergencyStop, NestCommand.EmergencyStop, true)
          }
          .width('100%')
          .margin({ top: Dimens.GAP_SM })

          if (this.resultText.length > 0) {
            Text(this.resultText)
              .width('100%')
              .fontSize(Dimens.FONT_SMALL)
              .lineHeight(18)
              .fontColor(this.resultError ? this.scheme().danger : this.scheme().success)
              .padding({ top: Dimens.GAP_SM })
          }

          Text(AppStrings.text(TextId.DetailNote, this.language()))
            .width('100%')
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
            .lineHeight(16)
            .margin({ top: Dimens.GAP_LG, bottom: Dimens.GAP_LG })
        }
        .width('100%')
        .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL,
          bottom: 24 + this.bottomInset })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.scheme().pageBackground)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  @Builder
  infoRow(label: string, value: string) {
    Row() {
      Text(label)
        .width(72)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
      Text(value)
        .fontSize(Dimens.FONT_SMALL)
        .fontColor(this.scheme().textSecondary)
        .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  commandButton(textId: TextId, command: NestCommand, danger: boolean) {
    Row() {
      Text(AppStrings.text(textId, this.language()))
        .fontSize(Dimens.FONT_BODY)
        .fontColor(danger ? this.scheme().danger : this.scheme().textSecondary)
    }
    .layoutWeight(1)
    .height(46)
    .justifyContent(FlexAlign.Center)
    .borderRadius(Dimens.RADIUS_MEDIUM)
    .backgroundColor(danger ? this.scheme().dangerSoft : this.scheme().surface)
    .border({ width: 1, color: danger ? this.scheme().danger : this.scheme().border })
    .onClick(() => this.onCommand(command))
  }
}
