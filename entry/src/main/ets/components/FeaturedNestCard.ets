import { formatBattery, formatReading } from '../common/Formatters';
import { ChargingState, Nest } from '../model/Nest';
import { Dimens } from '../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';
import { MiniMetric } from './MiniMetric';
import { NestSceneView } from './NestSceneView';
import { StatusChip } from './StatusChip';

/** 首页重点机巢卡。 */
@Component
export struct FeaturedNestCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop nest: Nest = new Nest();
  onOpen: () => void = () => {
  };
  onViewAll: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    Column({ space: 10 }) {
      Row() {
        Row({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.house'))
            .fontSize(16)
            .fontColor([this.scheme().accent])
          Text('重点机巢')
            .fontSize(Dimens.FONT_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
        }
        Blank()
        Row({ space: 2 }) {
          Text('查看全部')
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
          SymbolGlyph($r('sys.symbol.chevron_right'))
            .fontSize(11)
            .fontColor([this.scheme().textTertiary])
        }
        .onClick(() => this.onViewAll())
      }
      .width('100%')

      Stack({ alignContent: Alignment.TopEnd }) {
        NestSceneView({
          lid: this.nest.lid,
          charging: this.nest.charging === ChargingState.Charging,
          stageHeight: Dimens.HOME_FEATURED_MEDIA,
          autoRotate: true
        })
          .width('100%')
          .height(Dimens.HOME_FEATURED_MEDIA)

        StatusChip({ status: this.nest.status })
          .margin({ top: 10, right: 10 })
      }
      .width('100%')
      .height(Dimens.HOME_FEATURED_MEDIA)
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .backgroundColor(this.scheme().surfaceMuted)
      .clip(true)
      .onClick(() => this.onOpen())

      Column({ space: 3 }) {
        Row({ space: 8 }) {
          Text(this.nest.name)
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          SymbolGlyph($r('sys.symbol.chevron_right'))
            .fontSize(14)
            .fontColor([this.scheme().textTertiary])
        }
        .width('100%')

        Row({ space: 4 }) {
          SymbolGlyph($r('sys.symbol.location_up'))
            .fontSize(11)
            .fontColor([this.scheme().textTertiary])
          Text(this.nest.address)
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .onClick(() => this.onOpen())

      Row({ space: 6 }) {
        MiniMetric({
          value: formatReading(this.nest.temperature, 1),
          unit: '℃',
          label: '温度'
        })
        MiniMetric({
          value: formatReading(this.nest.humidity),
          unit: '%',
          label: '湿度'
        })
        MiniMetric({
          value: formatReading(this.nest.illuminance),
          unit: 'lx',
          label: '光照'
        })
        MiniMetric({
          value: formatBattery(this.nest.battery),
          unit: '',
          label: '电池'
        })
      }
      .width('100%')
    }
    .width('100%')
    .padding(Dimens.CARD_PADDING)
    .borderRadius(Dimens.HOME_CARD_RADIUS)
    .backgroundColor(this.scheme().homeGlass)
    .border({ width: 1, color: this.scheme().homeGlassBorder })
    .shadow({ radius: 16, color: this.scheme().shadow, offsetX: 0, offsetY: 6 })
  }
}