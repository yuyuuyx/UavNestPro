import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';
import { Sparkline } from './Sparkline';

/** 迷你趋势画布高度（vp）。 */
const SPARK_HEIGHT: number = 32;

/**
 * 环境监测卡片中的单个指标。
 *
 * 上方为带柔光底座的图标，中间是平均值与单位，下方是一条同色渐变迷你趋势曲线。
 * 曲线为装饰性示意，四项指标使用不同相位，避免四条曲线完全重合。
 */
@Component
export struct EnvMetricTile {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop symbol: Resource = $r('sys.symbol.thermometer');
  @Prop color: string = '#F97316';
  @Prop value: string = '--';
  @Prop unit: string = '';
  @Prop label: string = '';
  /** 曲线相位，用于区分四项指标的波形。 */
  @Prop phase: number = 0;
  /** 机巢趋势种子；详情页传入后与该机巢地图卡保持一致。 */
  @Prop seed: number = 0;
  /** 曲线基线位置，由读数换算。 */
  @Prop level: number = 0.55;
  /** 没有读数时隐藏趋势线，改为显示 --。 */
  @Prop showSparkline: boolean = true;
  /** 卡片入场完成令牌，驱动趋势线加载。 */
  @Prop chartToken: number = 0;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  /**
   * 把 #RRGGBB 颜色转成带透明度的 rgba，供图标柔光底座使用。
   *
   * @param color 十六进制颜色
   * @param alpha 透明度 0—1
   * @returns CSS 颜色
   */
  private withAlpha(color: string, alpha: number): string {
    if (color.length === 7 && color.charAt(0) === '#') {
      const red: number = Number.parseInt(color.substring(1, 3), 16);
      const green: number = Number.parseInt(color.substring(3, 5), 16);
      const blue: number = Number.parseInt(color.substring(5, 7), 16);
      return 'rgba(' + red.toString() + ', ' + green.toString() + ', ' + blue.toString() + ', ' +
        alpha.toString() + ')';
    }
    return color;
  }

  build() {
    Column({ space: 4 }) {
      Stack({ alignContent: Alignment.Center }) {
        Row()
          .width(30)
          .height(30)
          .borderRadius(15)
          .backgroundColor(this.withAlpha(this.color, 0.10))
        SymbolGlyph(this.symbol)
          .fontSize(19)
          .fontColor([this.color])
      }
      .width(30)
      .height(30)

      Row({ space: 1 }) {
        Text(this.value)
          .fontSize(21)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.value !== '--' && this.unit.length > 0) {
          Text(this.unit)
            .fontSize(11)
            .fontColor(this.scheme().textTertiary)
            .margin({ bottom: 2 })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Bottom)

      Text(this.label)
        .width('100%')
        .fontSize(10)
        .fontColor(this.scheme().textTertiary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      if (this.showSparkline) {
        Sparkline({
          color: this.color,
          phase: this.phase,
          seed: this.seed,
          level: this.level,
          sparkHeight: SPARK_HEIGHT,
          chartToken: this.chartToken,
          autoLoad: this.chartToken <= 0
        })
          .width('100%')
      } else {
        Text('--')
          .width('100%')
          .height(SPARK_HEIGHT)
          .textAlign(TextAlign.Center)
          .fontSize(10)
          .fontColor(this.scheme().textTertiary)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 4, right: 4 })
  }
}