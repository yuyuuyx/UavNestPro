import { Dimens } from '../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';
import { EnvMetricTile } from './EnvMetricTile';

/**
 * 首页环境监测。
 *
 * 2×2 展示平均温度 / 湿度 / 光照 / 烟雾浓度四项指标，每项带一条同色迷你趋势；
 * 右上角标注平均值口径，点击整张卡片进入环境趋势详情页。
 */
@Component
export struct EnvOverviewCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop averageTemperature: string = '--';
  @Prop averageHumidity: string = '--';
  @Prop averageIlluminance: string = '--';
  @Prop averageSmoke: string = '--';
  /** 卡片入场完成令牌，驱动四条迷你趋势线加载。 */
  @Prop chartToken: number = 0;
  onOpenTrend: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  @Builder
  private columnDivider() {
    Row()
      .width(1)
      .height(62)
      .backgroundColor(this.scheme().border)
      .margin({ left: 2, right: 2, top: 6 })
  }

  @Builder
  private rowDivider() {
    Row()
      .width('100%')
      .height(1)
      .backgroundColor(this.scheme().border)
      .margin({ top: 10, bottom: 10 })
  }

  build() {
    Column() {
      Row() {
        Row({ space: 8 }) {
          Row()
            .width(4)
            .height(17)
            .borderRadius(2)
            .backgroundColor(this.scheme().statAmberAccent)
          Text('环境监测')
            .fontSize(Dimens.FONT_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
        }

        Blank()

        Row({ space: 2 }) {
          SymbolGlyph($r('sys.symbol.chevron_right'))
            .fontSize(11)
            .fontColor([this.scheme().textTertiary])
        }
      }
      .width('100%')

      Column() {
        Row() {
          EnvMetricTile({
            symbol: $r('sys.symbol.thermometer'),
            color: this.scheme().envTempAccent,
            value: this.averageTemperature,
            unit: '℃',
            label: '平均温度',
            phase: 0.5,
            chartToken: this.chartToken
          })
            .layoutWeight(1)

          this.columnDivider()

          EnvMetricTile({
            symbol: $r('sys.symbol.drop'),
            color: this.scheme().envHumidityAccent,
            value: this.averageHumidity,
            unit: '%',
            label: '平均湿度',
            phase: 2.3,
            chartToken: this.chartToken
          })
            .layoutWeight(1)
        }
        .width('100%')

        this.rowDivider()

        Row() {
          EnvMetricTile({
            symbol: $r('sys.symbol.sun_max_fill'),
            color: this.scheme().envLightAccent,
            value: this.averageIlluminance,
            unit: 'lx',
            label: '平均光照',
            phase: 4.1,
            chartToken: this.chartToken
          })
            .layoutWeight(1)

          this.columnDivider()

          EnvMetricTile({
            symbol: $r('sys.symbol.smoke_fill'),
            color: this.scheme().sensorViolet,
            value: this.averageSmoke,
            unit: '',
            label: '平均烟雾浓度',
            phase: 5.6,
            chartToken: this.chartToken
          })
            .layoutWeight(1)
        }
        .width('100%')
      }
      .width('100%')
      .margin({ top: 16 })
    }
    .width('100%')
    .padding(Dimens.CARD_PADDING)
    .alignItems(HorizontalAlign.Start)
    .borderRadius(Dimens.HOME_CARD_RADIUS)
    .linearGradient({
      angle: 160,
      colors: [[this.scheme().envCardStart, 0.0], [this.scheme().envCardEnd, 1.0]]
    })
    .border({ width: 1, color: this.scheme().homeGlassBorder })
    .shadow({ radius: 16, color: this.scheme().shadow, offsetX: 0, offsetY: 6 })
    .accessibilityText('环境监测平均值，点击查看趋势')
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.975 })
    .onClick(() => this.onOpenTrend())
  }
}