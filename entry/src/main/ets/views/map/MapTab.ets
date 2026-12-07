import {
  formatReading,
  lidText
} from '../../common/Formatters';
import { AppStrings, Language, languageOf } from '../../localization/AppStrings';
import { TextId } from '../../localization/TextId';
import { Nest, NestStatus } from '../../model/Nest';
import { MapMarker, projectNests } from '../../viewmodel/MapProjection';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { statusStyleOf } from '../../theme/StatusStyles';
import { StatusChip } from '../../components/StatusChip';

/** 地图页：内置示意地图，标记按经纬度归一化排布。 */
@Component
export struct MapTab {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop nests: Nest[] = [];
  onOpenDetail: (nestId: string) => void = () => {
  };
  onToast: (message: string) => void = () => {
  };

  @State private selectedId: string = '';

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private language(): Language {
    return languageOf(this.languageCode);
  }

  private selectedNest(): Nest | null {
    for (const nest of this.nests) {
      if (nest.id === this.selectedId) {
        return nest;
      }
    }
    return null;
  }

  @Builder
  mapDecoration() {
    Row()
      .width('90%')
      .height(70)
      .borderRadius(40)
      .backgroundColor(this.scheme().mapWater)
      .rotate({ angle: -12 })
      .position({ x: '-15%', y: '58%' })
    Row()
      .width('120%')
      .height(12)
      .backgroundColor(this.scheme().mapRoad)
      .rotate({ angle: 7 })
      .position({ x: '-10%', y: '28%' })
    Row()
      .width('120%')
      .height(9)
      .backgroundColor(this.scheme().mapRoad)
      .rotate({ angle: -5 })
      .position({ x: '-10%', y: '72%' })
    Row()
      .width(11)
      .height('120%')
      .backgroundColor(this.scheme().mapRoad)
      .rotate({ angle: 4 })
      .position({ x: '24%', y: '-10%' })
    Row()
      .width(8)
      .height('120%')
      .backgroundColor(this.scheme().mapRoad)
      .rotate({ angle: -3 })
      .position({ x: '68%', y: '-10%' })
    Row()
      .width('28%')
      .height('18%')
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .backgroundColor(this.scheme().mapPark)
      .position({ x: '8%', y: '8%' })
    Row()
      .width('22%')
      .height('20%')
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .backgroundColor(this.scheme().mapPark)
      .position({ x: '70%', y: '70%' })
  }

  @Builder
  markerItem(marker: MapMarker) {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Row()
          .width(16)
          .height(16)
          .borderRadius(8)
          .backgroundColor(statusStyleOf(marker.nest.status, this.scheme()).foreground)
          .shadow({ radius: 4, color: this.scheme().shadow, offsetX: 0, offsetY: 2 })
        Row()
          .width(5)
          .height(5)
          .borderRadius(3)
          .backgroundColor(Color.White)
      }
      .width(16)
      .height(16)

      Text(marker.nest.name)
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.scheme().textSecondary)
        .textAlign(TextAlign.Center)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 2 })
    }
    .width(110)
    .alignItems(HorizontalAlign.Center)
    .position({ x: marker.leftPercent.toString() + '%', y: marker.topPercent.toString() + '%' })
    .translate({ x: -55, y: -8 })
    .onClick(() => this.selectedId = marker.nest.id)
  }

  @Builder
  mapAction(symbol: Resource, action: () => void) {
    Stack({ alignContent: Alignment.Center }) {
      SymbolGlyph(symbol)
        .fontSize(Dimens.FONT_BODY)
        .fontColor([this.scheme().textSecondary])
    }
    .width(28)
    .height(28)
    .borderRadius(Dimens.RADIUS_SMALL)
    .backgroundColor(this.scheme().surfaceElevated)
    .border({ width: 1, color: this.scheme().border })
    .onClick(action)
  }

  @Builder
  legendItem(status: NestStatus, label: string) {
    Row({ space: Dimens.GAP_XS }) {
      Row()
        .width(6)
        .height(6)
        .borderRadius(3)
        .backgroundColor(statusStyleOf(status, this.scheme()).foreground)
      Text(label)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
    }
  }

  build() {
    Column() {
      Stack({ alignContent: Alignment.Bottom }) {
        Stack({ alignContent: Alignment.TopStart }) {
          this.mapDecoration()

          ForEach(projectNests(this.nests), (marker: MapMarker) => {
            this.markerItem(marker)
          }, (marker: MapMarker) => marker.nest.id + '_' + marker.nest.status.toString() + '_' +
            marker.leftPercent.toString() + '_' + marker.topPercent.toString())

          Column({ space: 6 }) {
            this.mapAction($r('sys.symbol.location_up'), () =>
            this.onToast(AppStrings.text(TextId.MapRecenter, this.language())))
            this.mapAction($r('sys.symbol.plus'), () =>
            this.onToast(AppStrings.text(TextId.MapZoomIn, this.language())))
            this.mapAction($r('sys.symbol.minus'), () =>
            this.onToast(AppStrings.text(TextId.MapZoomOut, this.language())))
          }
          .position({ x: '86%', y: 10 })
        }
        .width('100%')
        .height('100%')
        .clip(true)

        if (this.selectedNest() !== null) {
          this.popup(this.selectedNest() as Nest)
        }
      }
      .width('100%')
      .height(Dimens.MAP_HEIGHT)
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .border({ width: 1, color: this.scheme().border })
      .backgroundColor(this.scheme().mapLand)
      .margin({ top: Dimens.GAP_MD })

      Row() {
        this.legendItem(NestStatus.Online, AppStrings.text(TextId.MapLegendOnline, this.language()))
        this.legendItem(NestStatus.Alarm, AppStrings.text(TextId.MapLegendAlarm, this.language()))
        this.legendItem(NestStatus.Charging, AppStrings.text(TextId.MapLegendCharging, this.language()))
        this.legendItem(NestStatus.Offline, AppStrings.text(TextId.MapLegendOffline, this.language()))
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .margin({ top: Dimens.GAP_MD, bottom: Dimens.GAP_LG })

      Text(AppStrings.text(TextId.MapNearby, this.language()))
        .width('100%')
        .fontSize(Dimens.FONT_SMALL)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textSecondary)
        .margin({ bottom: Dimens.GAP_SM })

      Column({ space: Dimens.GAP_SM }) {
        ForEach(this.nests, (nest: Nest) => {
          Row() {
            Column() {
              Text(nest.name)
                .fontSize(Dimens.FONT_SMALL)
                .fontColor(this.scheme().textSecondary)
              Text(nest.address)
                .fontSize(Dimens.FONT_CAPTION)
                .fontColor(this.scheme().textTertiary)
                .margin({ top: 3 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            StatusChip({ status: nest.status })
          }
          .width('100%')
          .padding({ left: Dimens.GAP_MD, right: Dimens.GAP_MD, top: 10, bottom: 10 })
          .borderRadius(Dimens.RADIUS_SMALL)
          .backgroundColor(this.scheme().surface)
          .border({ width: 1, color: this.scheme().border })
          .onClick(() => this.selectedId = nest.id)
        }, (nest: Nest) => 'nearby_' + nest.id + '_' + nest.status.toString())
      }
      .width('100%')

      Text(AppStrings.text(TextId.MapNote, this.language()))
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .textAlign(TextAlign.Center)
        .lineHeight(16)
        .margin({ top: Dimens.GAP_MD })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  popup(nest: Nest) {
    Column() {
      Row() {
        Text(nest.name)
          .fontSize(Dimens.FONT_SMALL)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .layoutWeight(1)
        StatusChip({ status: nest.status })
      }
      .width('100%')

      Text(nest.address + ' · ' + formatReading(nest.temperature, 1) + '℃ · ' +
        AppStrings.text(TextId.DetailSensorLid, this.language()) + ' ' + lidText(nest.lid, this.language()))
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: 5 })

      Row() {
        Text(AppStrings.text(TextId.MapViewDetail, this.language()))
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().onAccent)
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(8)
          .backgroundColor(this.scheme().accent)
          .onClick(() => this.onOpenDetail(nest.id))
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .margin({ top: Dimens.GAP_SM })
    }
    .width('100%')
    .padding(Dimens.GAP_MD)
    .borderRadius(Dimens.RADIUS_MEDIUM)
    .backgroundColor(this.scheme().overlay)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 16, color: this.scheme().shadow, offsetX: 0, offsetY: 6 })
    .margin({ left: 10, right: 10, bottom: 10 })
  }
}
