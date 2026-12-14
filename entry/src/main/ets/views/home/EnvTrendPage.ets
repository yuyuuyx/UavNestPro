import { EnvHistory, EnvPoint } from '../../viewmodel/EnvHistory';
import { HomeSummary } from '../../viewmodel/HomeSummary';
import { Nest } from '../../model/Nest';
import { Dimens } from '../../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { PageScaffold } from '../../components/PageScaffold';
import { TrendChart } from '../../components/TrendChart';

/** 环境趋势页：平均温度 / 湿度 / 光照 / 烟雾浓度 / 电量的 24 小时曲线。 */
@Component
export struct EnvTrendPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop @Watch('refresh') nests: Nest[] = [];
  onBack: () => void = () => {
  };

  @State private points: EnvPoint[] = [];
  @State private summaryData: HomeSummary = new HomeSummary();

  aboutToAppear(): void {
    this.refresh();
  }

  private refresh(): void {
    const summary: HomeSummary = HomeSummary.from(this.nests, []);
    this.summaryData = summary;
    this.points = EnvHistory.points(
      summary.averageTemperatureValue,
      summary.averageHumidityValue,
      summary.averageIlluminanceValue,
      summary.averageSmokeValue,
      summary.averageBatteryValue
    );
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private times(): number[] {
    const result: number[] = [];
    for (const point of this.points) {
      result.push(point.time);
    }
    return result;
  }

  /**
   * 取某一项指标的时间序列。
   *
   * @param index 0 温度 / 1 湿度 / 2 光照 / 3 烟雾 / 4 电量
   * @returns 数值序列
   */
  private series(index: number): number[] {
    const result: number[] = [];
    for (const point of this.points) {
      if (index === 0) {
        result.push(point.temperature);
      } else if (index === 1) {
        result.push(point.humidity);
      } else if (index === 2) {
        result.push(point.illuminance);
      } else if (index === 3) {
        result.push(point.smoke);
      } else {
        result.push(point.battery);
      }
    }
    return result;
  }

  private maxOf(values: number[]): number {
    let maxValue: number = values.length === 0 ? 0 : values[0];
    for (const value of values) {
      maxValue = Math.max(maxValue, value);
    }
    return maxValue;
  }

  private minOf(values: number[]): number {
    let minValue: number = values.length === 0 ? 0 : values[0];
    for (const value of values) {
      minValue = Math.min(minValue, value);
    }
    return minValue;
  }

  private thresholdFor(index: number): number {
    if (index === 0) {
      return 40;
    }
    if (index === 3) {
      return 50;
    }
    return 0;
  }

  private statusOf(index: number): string {
    const threshold: number = this.thresholdFor(index);
    if (threshold <= 0) {
      return '正常';
    }
    return this.maxOf(this.series(index)) >= threshold ? '异常' : '正常';
  }

  private displayValue(value: number, unit: string): string {
    const text: string = unit === '℃' ? value.toFixed(1) : Math.round(value).toString();
    return text + unit;
  }

  /**
   * 24 小时趋势卡。
   *
   * @param title 指标名称
   * @param shortName 最高 / 最低统计里的简称
   * @param averageLabel 平均值标签
   * @param unit 单位
   * @param average 平均读数
   * @param symbol 图标
   * @param color 曲线与平均值的强调色
   * @param softColor 图标底座颜色
   * @param fillStart 渐变填充起点
   * @param fillEnd 渐变填充终点
   * @param threshold 阈值（0 表示无）
   * @param index 指标序号
   */
  @Builder
  private trendCard(title: string, shortName: string, averageLabel: string, unit: string, average: string,
    symbol: Resource, color: string, softColor: string, fillStart: string, fillEnd: string, threshold: number,
    index: number) {
    Column({ space: 10 }) {
      Row({ space: 12 }) {
        Stack({ alignContent: Alignment.Center }) {
          SymbolGlyph(symbol)
            .fontSize(20)
            .fontColor([color])
        }
        .width(44)
        .height(44)
        .borderRadius(14)
        .backgroundColor(softColor)

        Column({ space: 2 }) {
          Text(title)
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
          Text('过去 24 小时')
            .fontSize(11)
            .fontColor(this.scheme().textTertiary)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Column({ space: 1 }) {
          Text(average + unit)
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(color)
            .maxLines(1)
          Text(averageLabel)
            .fontSize(10)
            .fontColor(this.scheme().textTertiary)
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%')

      TrendChart({
        values: this.series(index),
        times: this.times(),
        color: color,
        unit: unit,
        fillStart: fillStart,
        fillEnd: fillEnd,
        threshold: threshold,
        chartHeight: 210
      })

      Row({ space: 8 }) {
        this.statItem('最高' + shortName, this.displayValue(this.maxOf(this.series(index)), unit),
          HorizontalAlign.Start)
        this.statItem('最低' + shortName, this.displayValue(this.minOf(this.series(index)), unit),
          HorizontalAlign.Center)
        Column({ space: 4 }) {
          Text('数据状态')
            .fontSize(10)
            .fontColor(this.scheme().textTertiary)
          Text(this.statusOf(index))
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.statusOf(index) === '异常' ? this.scheme().danger : this.scheme().success)
            .padding({ left: 10, right: 10, top: 3, bottom: 3 })
            .borderRadius(10)
            .backgroundColor(this.statusOf(index) === '异常' ? this.scheme().dangerSoft :
              this.scheme().successSoft)
        }
        .alignItems(HorizontalAlign.End)
        .layoutWeight(1)
      }
      .width('100%')
    }
    .width('100%')
    .padding(Dimens.CARD_PADDING)
    .borderRadius(Dimens.CARD_RADIUS)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 12, color: this.scheme().shadow, offsetX: 0, offsetY: 4 })
  }

  @Builder
  private statItem(label: string, value: string, align: HorizontalAlign) {
    Column({ space: 4 }) {
      Text(label)
        .fontSize(10)
        .fontColor(this.scheme().textTertiary)
      Text(value)
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
        .maxLines(1)
    }
    .alignItems(align)
    .layoutWeight(1)
  }

  @Builder
  private pageContent() {
    Column({ space: 14 }) {
      this.trendCard('温度', '温度', '平均温度', '℃', this.summaryData.averageTemperature,
        $r('sys.symbol.thermometer'), '#F97316', 'rgba(249, 115, 22, 0.12)',
        'rgba(249, 115, 22, 0.22)', 'rgba(249, 115, 22, 0.01)', 40, 0)
      this.trendCard('湿度', '湿度', '平均湿度', '%', this.summaryData.averageHumidity,
        $r('sys.symbol.drop'), this.scheme().statBlueAccent, 'rgba(37, 99, 235, 0.10)',
        'rgba(37, 99, 235, 0.20)', 'rgba(37, 99, 235, 0.01)', 0, 1)
      this.trendCard('光照', '光照', '平均光照', 'lx', this.summaryData.averageIlluminance,
        $r('sys.symbol.lightbulb'), this.scheme().statAmberAccent, 'rgba(245, 158, 11, 0.14)',
        'rgba(245, 158, 11, 0.20)', 'rgba(245, 158, 11, 0.01)', 0, 2)
      this.trendCard('烟雾浓度', '烟雾', '平均烟雾浓度', '', this.summaryData.averageSmoke,
        $r('sys.symbol.smoke_fill'), this.scheme().sensorViolet, 'rgba(124, 58, 237, 0.12)',
        'rgba(124, 58, 237, 0.20)', 'rgba(124, 58, 237, 0.01)', 50, 3)
      this.trendCard('电量', '电量', '平均电量', '%', this.summaryData.averageBattery,
        $r('sys.symbol.battery_75percent'), this.scheme().statGreenAccent, 'rgba(16, 185, 129, 0.12)',
        'rgba(16, 185, 129, 0.20)', 'rgba(16, 185, 129, 0.01)', 0, 4)
    }
    .width('100%')
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL })
  }

  build() {
    PageScaffold({
      pageTitle: '环境趋势',
      pageSubtitle: (this.summaryData.total - this.summaryData.offline).toString() + ' 台在线机巢平均',
      showBack: true,
      onBack: () => this.onBack(),
      contentBottomSpace: 24,
      content: this.pageContent.bind(this)
    })
  }
}