import { curves } from '@kit.ArkUI';
import { formatBattery, formatReading } from '../common/Formatters';
import { nestPhoto } from '../common/NestPhotos';
import { metricLevel, nestSeed } from '../common/NestTrend';
import { AppRepository } from '../data/AppRepository';
import { HistoryPoint } from '../model/NestHistory';
import { Nest } from '../model/Nest';
import { StatusChip } from './StatusChip';
import { Dimens } from '../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';
import { Sparkline } from './Sparkline';

/** 卡片上的四项环境指标。 */
enum MetricKind {
  /** 温度。 */
  Temperature = 0,
  /** 湿度。 */
  Humidity = 1,
  /** 光照。 */
  Illuminance = 2,
  /** 烟雾浓度。 */
  Smoke = 3
}

/** 地图页 / 设备列表的机巢卡：实拍图、名称、状态、地址、设备编码与四项实时指标。 */
@Component
export struct NearbyNestCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop nest: Nest = new Nest();
  /** 距离文案；全屏堆叠卡按距离排序时显示。 */
  @Prop distanceText: string = '';
  onOpen: () => void = () => {
  };

  /**
   * 机巢数据版本号。
   *
   * 列表用机巢 ID 作为 ForEach 键，卡片不再随每次遥测重建，否则 Sparkline 会
   * 重新播放入场动画；读数改由版本号驱动，卡片内部就地刷新。
   */
  @StorageProp('dataRevision') @Watch('onDataRevisionChanged') private dataRevision: number = 0;

  /** 当前卡片展示的机巢快照；随版本号从仓库重新取。 */
  @State private snapshot: Nest = new Nest();

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  /**
   * 取仓库里该机巢的最新快照；找不到时退回创建卡片时传入的对象。
   *
   * @returns 机巢快照
   */
  private loadSnapshot(): Nest {
    const latest: Nest | null = AppRepository.getInstance().findNest(this.nest.id);
    return latest === null ? this.nest : latest;
  }

  private onDataRevisionChanged(): void {
    this.snapshot = this.loadSnapshot();
  }

  /** 01 的开发板最新读数；没有上报时返回 null。 */
  private linkedPoint(): HistoryPoint | null {
    const tick: number = this.dataRevision;
    if (tick < 0 || this.snapshot.id !== 'n1') {
      return null;
    }
    return AppRepository.getInstance().latestLinkedReading();
  }

  /**
   * 取某项指标的最新读数。
   *
   * @param kind 指标类型
   * @returns 读数
   */
  private metricValue(kind: MetricKind): number | null {
    const point: HistoryPoint | null = this.linkedPoint();
    if (this.snapshot.id === 'n1') {
      if (point === null) {
        return null;
      }
      if (kind === MetricKind.Temperature) {
        return point.temperature;
      }
      if (kind === MetricKind.Humidity) {
        return point.humidity;
      }
      if (kind === MetricKind.Illuminance) {
        return point.illuminance;
      }
      return point.smoke;
    }
    if (kind === MetricKind.Temperature) {
      return this.snapshot.temperature;
    }
    if (kind === MetricKind.Humidity) {
      return this.snapshot.humidity;
    }
    if (kind === MetricKind.Illuminance) {
      return this.snapshot.illuminance;
    }
    return this.snapshot.smoke;
  }

  private metricMax(kind: MetricKind): number {
    if (kind === MetricKind.Temperature) {
      return 45;
    }
    if (kind === MetricKind.Illuminance) {
      return 2000;
    }
    return 100;
  }

  private metricDigits(kind: MetricKind): number {
    return kind === MetricKind.Temperature ? 1 : 0;
  }

  private metricText(kind: MetricKind): string {
    return formatReading(this.metricValue(kind), this.metricDigits(kind));
  }

  private metricUnit(kind: MetricKind): string {
    if (kind === MetricKind.Temperature) {
      return '℃';
    }
    if (kind === MetricKind.Humidity) {
      return '%';
    }
    if (kind === MetricKind.Illuminance) {
      return 'lx';
    }
    return '';
  }

  private batteryValue(): number | null {
    return this.snapshot.battery;
  }

  private levelFor(value: number | null, max: number): number {
    return value === null ? 0.05 : metricLevel(value, max);
  }

  /** 卡片入场完成令牌，驱动四个指标图标依次弹出。 */
  @Prop @Watch('onPlayTokenChanged') playToken: number = 0;
  @State private iconStage: number = 0;
  private iconTimers: number[] = [];

  aboutToAppear(): void {
    this.snapshot = this.loadSnapshot();
    if (this.playToken > 0) {
      this.startIconReveal();
    }
  }

  aboutToDisappear(): void {
    for (const timer of this.iconTimers) {
      clearTimeout(timer);
    }
    this.iconTimers = [];
  }

  private onPlayTokenChanged(): void {
    if (this.playToken > 0) {
      this.startIconReveal();
    }
  }

  private startIconReveal(): void {
    if (AppStorage.get<boolean>('instantCharts') === true) {
      this.iconStage = 4;
      return;
    }
    for (const timer of this.iconTimers) {
      clearTimeout(timer);
    }
    this.iconTimers = [];
    this.iconStage = 0;
    for (let index = 1; index <= 4; index += 1) {
      const timer: number = setTimeout(() => {
        this.getUIContext().animateTo({ duration: 300, curve: curves.springMotion(0.45, 0.68) }, () => {
          this.iconStage = index;
        });
      }, index * 110);
      this.iconTimers.push(timer);
    }
  }

  private iconVisible(index: number): boolean {
    return this.iconStage > index;
  }

  /**
   * 单个指标块：图标 + 读数 + 迷你趋势。
   *
   * 读数在块内部读取：卡片用 ID 作为 ForEach 键后不会重建，数值必须挂到
   * snapshot 状态上才会随遥测刷新。
   *
   * @param symbol 图标
   * @param color 强调色
   * @param softColor 图标底座颜色
   * @param label 指标名
   * @param phase 曲线相位
   * @param kind 指标类型
   * @param index 入场序号
   */
  @LocalBuilder
  private metric(symbol: Resource, color: string, softColor: string, label: string,
    phase: number, kind: MetricKind, index: number) {
    Row({ space: 9 }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph(symbol)
          .fontSize(15)
          .fontColor([color])
      }
      .width(30)
      .height(30)
      .borderRadius(10)
      .backgroundColor(softColor)
      .opacity(this.iconVisible(index) ? 1 : 0)
      .scale({ x: this.iconVisible(index) ? 1 : 0.55, y: this.iconVisible(index) ? 1 : 0.55 })

      Column({ space: 2 }) {
        Text(label)
          .fontSize(9)
          .fontColor(this.scheme().textTertiary)
          .maxLines(1)

        Row({ space: 1 }) {
          Text(this.metricText(kind))
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.metricUnit(kind).length > 0) {
            Text(this.metricUnit(kind))
              .fontSize(9)
              .fontColor(this.scheme().textTertiary)
              .margin({ bottom: 1 })
          }
        }
        .alignItems(VerticalAlign.Bottom)
      }
      .alignItems(HorizontalAlign.Start)

      Row() {
        if (this.metricValue(kind) !== null) {
          Sparkline({
            color: color,
            phase: phase,
            seed: nestSeed(this.nest.id),
            level: this.levelFor(this.metricValue(kind), this.metricMax(kind)),
            sparkHeight: 28,
            autoLoad: true
          })
            .width('100%')
        } else {
          Text('--')
            .width('100%')
            .textAlign(TextAlign.Center)
            .fontSize(10)
            .fontColor(this.scheme().textTertiary)
        }
      }
      .layoutWeight(1)
      .height(28)
      .margin({ left: 2 })
    }
    .layoutWeight(1)
    .padding({ left: 8, right: 8, top: 9, bottom: 9 })
    .borderRadius(12)
    .backgroundColor(this.scheme().surfaceMuted)
  }

  /**
   * 电量颜色：低电量红、偏低琥珀、正常绿。
   *
   * @returns 电量强调色
   */
  private batteryColor(): string {
    const battery: number | null = this.batteryValue();
    if (battery === null) {
      return this.scheme().textTertiary;
    }
    if (battery <= 20) {
      return this.scheme().danger;
    }
    if (battery <= 50) {
      return this.scheme().statAmberAccent;
    }
    return this.scheme().success;
  }

  build() {
    Column({ space: 10 }) {
      Row({ space: 12 }) {
        Image(nestPhoto(this.nest.id))
          .width(116)
          .height(84)
          .borderRadius(14)
          .objectFit(ImageFit.Cover)
          .clip(true)
          .border({ width: 1, color: this.scheme().border })

        Row({ space: 10 }) {
          Column({ space: 4 }) {
            Text(this.snapshot.name)
              .width('100%')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.scheme().textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            Row({ space: 4 }) {
              SymbolGlyph($r('sys.symbol.location_up_fill'))
                .fontSize(10)
                .fontColor([this.scheme().textTertiary])
              Text(this.snapshot.address)
                .fontSize(10)
                .fontColor(this.scheme().textTertiary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
              if (this.distanceText.length > 0) {
                Text(this.distanceText)
                  .fontSize(9)
                  .fontColor(this.scheme().accent)
                  .margin({ left: 4 })
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Row({ space: 4 }) {
              SymbolGlyph($r('sys.symbol.qrcode'))
                .fontSize(10)
                .fontColor([this.scheme().textTertiary])
              Text('设备编码  ' + this.snapshot.deviceId)
                .fontSize(9)
                .fontColor(this.scheme().textTertiary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Column({ space: 4 }) {
            StatusChip({ status: this.snapshot.status })
            Row({ space: 4 }) {
              SymbolGlyph($r('sys.symbol.battery_75percent'))
                .fontSize(11)
                .fontColor([this.batteryColor()])
              Text(formatBattery(this.batteryValue()))
                .fontSize(9)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.scheme().textSecondary)
            }
            .padding({ left: 6, right: 6, top: 3, bottom: 3 })
            .borderRadius(Dimens.RADIUS_PILL)
            .backgroundColor(this.scheme().surfaceMuted)
            .border({ width: 1, color: this.scheme().border })
          }
          .alignItems(HorizontalAlign.End)
        }
        .layoutWeight(1)
        .alignItems(VerticalAlign.Center)

        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(14)
          .fontColor([this.scheme().textTertiary])
      }
      .width('100%')

      Row({ space: 8 }) {
        this.metric($r('sys.symbol.thermometer'), '#F97316', 'rgba(249, 115, 22, 0.12)',
          '温度', 0.5, MetricKind.Temperature, 0)
        this.metric($r('sys.symbol.drop'), this.scheme().statBlueAccent, 'rgba(37, 99, 235, 0.10)',
          '湿度', 2.3, MetricKind.Humidity, 1)
      }
      .width('100%')

      Row({ space: 8 }) {
        this.metric($r('sys.symbol.lightbulb'), this.scheme().statAmberAccent, 'rgba(245, 158, 11, 0.14)',
          '光照', 4.1, MetricKind.Illuminance, 2)
        this.metric($r('sys.symbol.smoke_fill'), this.scheme().sensorViolet, 'rgba(124, 58, 237, 0.12)',
          '烟雾浓度', 5.5, MetricKind.Smoke, 3)
      }
      .width('100%')
    }
    .width('100%')
    .padding(Dimens.CARD_PADDING)
    .borderRadius(18)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 16, color: this.scheme().shadow, offsetX: 0, offsetY: 6 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.975 })
    .onClick(() => this.onOpen())
  }
}