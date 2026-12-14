import { formatRelativeTime } from '../../common/Formatters';
import { ChargingState, LidState, Nest, NestStatus, WorkMode } from '../../model/Nest';
import { AppRepository } from '../../data/AppRepository';
import { EnvHistory, EnvPoint } from '../../viewmodel/EnvHistory';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { Dimens } from '../../theme/Dimens';
import { AppIconButton } from '../../components/AppIconButton';
import { PageScaffold } from '../../components/PageScaffold';
import { TrendChart } from '../../components/TrendChart';
import { HdsNavigationMenuItemOptions } from '@kit.UIDesignKit';

/** 传感器分组类型。 */
enum RowGroupKind {
  /** 安防监测。 */
  Security = 0,
  /** 运行状态。 */
  Runtime = 1
}

/** 一行传感器读数。 */
class SensorRow {
  /** 指标名。 */
  name: string = '';
  /** 当前值。 */
  value: string = '';
  /** 单位。 */
  unit: string = '';
  /** 阈值说明。 */
  threshold: string = '';
  /** 状态文案。 */
  state: string = '正常';
  /** 是否超阈值。 */
  exceeded: boolean = false;
  /** 是否未上报。 */
  missing: boolean = false;
  /** 是否展示右侧状态徽标；开关量取值本身已说明状态时不展示。 */
  showState: boolean = true;
}

/**
 * 传感器详情页。
 *
 * 以列表形式展示八类传感数据（温湿度、光照、烟雾、水浸、六轴倾角、门磁、人体红外）与
 * 各自阈值，超阈值项用警示色标注；数据来自设备属性上报，未上报字段显示“--”。
 */
@Component
export struct SensorDetailPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  /** 数据指纹变化时自增，触发本页重绘（页面只建一次，不会重新入场）。 */
  @State private snapshotTick: number = 0;
  /** 当前机巢 ID；数据直接从仓库读。 */
  @Prop nestId: string = '';
  /** 设备接入状态文案，显示在标题下方。 */
  @Prop linkText: string = '未连接';

  private pollTimer: number = -1;
  private lastSignature: string = '';

  onBack: () => void = () => {
  };

  onRefresh: () => void = () => {
  };

  aboutToAppear(): void {
    this.lastSignature = this.signature();
    let ticks: number = 0;
    // 仓库数据由 MQTT 回调写入：按 1 秒比对指纹，变化才重绘；每 15 秒兜底重绘一次，
    // 让“最后更新 x 分钟前”这类相对时间不至于停在打开时的那一刻。
    this.pollTimer = setInterval(() => {
      ticks += 1;
      const signature: string = this.signature();
      if (signature !== this.lastSignature || ticks % 15 === 0) {
        this.lastSignature = signature;
        this.snapshotTick = this.snapshotTick + 1;
      }
    }, 1000);
  }

  aboutToDisappear(): void {
    if (this.pollTimer >= 0) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  /**
   * 取当前机巢的最新快照。
   *
   * @returns 机巢；不存在时返回空对象
   */
  private current(): Nest {
    // 读一次刷新令牌：页面读数来自普通单例仓库，只有挂到 @State 上才能在轮询后重绘
    const tick: number = this.snapshotTick;
    if (tick < 0) {
      return new Nest();
    }
    const nest: Nest | null = AppRepository.getInstance().findNest(this.nestId);
    return nest === null ? new Nest() : nest;
  }

  /**
   * 数据指纹：任一读数变化都会改变，用来判断是否需要重绘。
   *
   * @returns 指纹字符串
   */
  private signature(): string {
    const nest: Nest = this.current();
    return nest.updatedAt.toString() + '|' + nest.temperature + '|' + nest.humidity + '|' +
      nest.illuminance + '|' + nest.smoke + '|' + nest.tiltX + '|' + nest.waterLeak + '|' +
      nest.doorMagnet + '|' + nest.pir + '|' + nest.lid + '|' + nest.charging + '|' + nest.status + '|' +
      nest.mode;
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  /**
   * 数值格式化。
   *
   * @param value 数值
   * @param digits 小数位
   * @returns 文本，未上报返回 --
   */
  private num(value: number | null, digits: number): string {
    return value === null ? '--' : value.toFixed(digits);
  }

  /**
   * 构造一行读数。
   */
  private row(name: string, value: string, unit: string, threshold: string,
    exceeded: boolean, missing: boolean = false): SensorRow {
    const row: SensorRow = new SensorRow();
    row.name = name;
    row.value = value;
    row.unit = unit;
    row.threshold = threshold;
    row.exceeded = exceeded && !missing;
    row.missing = missing;
    row.state = missing ? '未上报' : (row.exceeded ? '超阈值' : (exceeded ? '' : '正常'));
    if (row.state.length === 0) {
      row.state = '正常';
    }
    if (this.linkedNoData()) {
      // 01 没有任何开发板数据时，安防 / 姿态读数也显示 --
      row.value = '--';
      row.exceeded = false;
      row.missing = true;
      row.state = '未上报';
    }
    return row;
  }

  /** 安防类传感器。 */
  private securityRows(): SensorRow[] {
    const nest: Nest = this.current();
    const rows: SensorRow[] = [];
    const leak: boolean | null = nest.waterLeak;
    const leakRow: SensorRow = this.row('水浸状态', leak === null ? '--' : (leak ? '告警' : '正常'), '',
      nest.waterEnabled ? '使能开启 · 触发即告警' : '使能关闭',
      leak === true && nest.waterEnabled, leak === null);
    leakRow.showState = false;
    rows.push(leakRow);

    const door: boolean | null = nest.doorMagnet;
    const doorRow: SensorRow = this.row('门磁状态', door === null ? '--' : (door ? '打开' : '闭合'), '',
      '门磁闭合为正常', false, door === null);
    doorRow.showState = false;
    rows.push(doorRow);

    const pir: boolean | null = nest.pir;
    const pirRow: SensorRow = this.row('人体红外', pir === null ? '--' : (pir ? '有人' : '无人'), '',
      '检测到人体即告警', pir === true, pir === null);
    pirRow.showState = false;
    rows.push(pirRow);
    return rows;
  }

  /**
   * 构造一行运行状态：只展示名称 / 值 / 说明，不套用传感器“未上报”规则。
   *
   * @param name 名称
   * @param value 值文案
   * @param hint 说明
   * @returns 状态行
   */
  private stateRow(name: string, value: string, hint: string): SensorRow {
    const row: SensorRow = new SensorRow();
    row.name = name;
    row.value = value;
    row.threshold = hint;
    row.state = '';
    row.showState = false;
    return row;
  }

  /** 运行状态：在线、充电、模式、舱盖、倾角与设备编码。 */
  private runtimeRows(): SensorRow[] {
    const nest: Nest = this.current();
    const rows: SensorRow[] = [];
    const online: boolean = nest.status !== NestStatus.Offline;
    rows.push(this.stateRow('在线状态', online ? '在线' : '离线',
      online ? '设备已连接，数据按上报刷新' : '设备离线，保留最后一次快照'));

    const charging: boolean = nest.charging === ChargingState.Charging;
    rows.push(this.stateRow('充电状态', charging ? '充电中' : '空闲',
      charging ? '正在为电池充电' : '当前未充电'));

    const manual: boolean = nest.mode === WorkMode.Manual;
    rows.push(this.stateRow('运行模式', manual ? '手动' : '自动', 'AUTO 自动 / MANUAL 手动'));

    const open: boolean = nest.lid === LidState.Open;
    rows.push(this.stateRow('舱盖状态', open ? '开启' : '关闭', '开舱 / 关舱'));

    // 倾角并入运行状态；三轴都有读数时仍按 X / Y / Z + 合矢量展开
    const tilts: SensorRow[] = this.attitudeRows();
    for (const tiltRow of tilts) {
      rows.push(tiltRow);
    }

    rows.push(this.stateRow('设备编码', nest.deviceId.length > 0 ? nest.deviceId : '--', '设备接入编码'));
    return rows;
  }

  /** 姿态类传感器。 */
  private attitudeRows(): SensorRow[] {
    const nest: Nest = this.current();
    const rows: SensorRow[] = [];
    const limit: number = nest.tiltLimit;
    const x: number | null = nest.tiltX;
    const y: number | null = nest.tiltY;
    const z: number | null = nest.tiltZ;

    // 固件可能只上报单轴倾角：此时只展示一行，避免三行“--”干扰判断
    if (y === null && z === null) {
      rows.push(this.row('倾角', this.num(x, 1), '°', '阈值 ±' + limit.toFixed(0) + ' °',
        x !== null && Math.abs(x) > limit, x === null));
      return rows;
    }

    rows.push(this.row('倾角 X', this.num(x, 1), '°', '阈值 ±' + limit.toFixed(0) + ' °',
      x !== null && Math.abs(x) > limit, x === null));
    rows.push(this.row('倾角 Y', this.num(y, 1), '°', '阈值 ±' + limit.toFixed(0) + ' °',
      y !== null && Math.abs(y) > limit, y === null));
    rows.push(this.row('倾角 Z', this.num(z, 1), '°', '阈值 ±' + limit.toFixed(0) + ' °',
      z !== null && Math.abs(z) > limit, z === null));

    let total: string = '--';
    let totalExceeded: boolean = false;
    if (x !== null && y !== null && z !== null) {
      const magnitude: number = Math.sqrt(x * x + y * y + z * z);
      total = magnitude.toFixed(1);
      totalExceeded = magnitude > limit;
    }
    rows.push(this.row('合矢量', total, '°', '三轴合成 · 阈值 ' + limit.toFixed(0) + ' °',
      totalExceeded, x === null || y === null || z === null));
    return rows;
  }

  /** 当前设备的环境趋势点，复用首页环境趋势页的演示曲线生成方式。
   *
   * @returns 24 小时趋势点
   */
  private trendPoints(): EnvPoint[] {
    const nest: Nest = this.current();
    return EnvHistory.pointsFor(nest, AppRepository.getInstance().linkedHistory());
  }

  /** 趋势卡说明：01 有真实开发板历史时明确标注，没有历史时提示暂无数据。 */
  private historyNote(): string {
    const nest: Nest = this.current();
    if (nest.id === 'n1') {
      return AppRepository.getInstance().hasLinkedReadings()
        ? '基于开发板最近 24 小时上报数据。' : '暂无开发板上报数据。';
    }
    return '按当前读数生成的 24 小时演示趋势。';
  }

  /** 01 没有开发板实时 / 历史数据：整页读数显示 --。 */
  private linkedNoData(): boolean {
    const tick: number = this.snapshotTick;
    if (tick < 0) {
      return true;
    }
    return this.nestId === 'n1' && !AppRepository.getInstance().hasLinkedReadings();
  }

  /** 01 没有开发板历史时，当前值显示 --，不回退到预置演示值。 */
  private currentNum(value: number | null, digits: number): string {
    if (this.linkedNoData()) {
      return '--';
    }
    return this.num(value, digits);
  }

  /**
   * 趋势卡右上角的当前值文本。
   *
   * @param index 0 温度 / 1 湿度 / 2 光照 / 3 烟雾 / 4 电量
   * @returns 展示文本
   */
  private currentText(index: number): string {
    const nest: Nest = this.current();
    if (index === 0) {
      return this.currentNum(nest.temperature, 1);
    }
    if (index === 1) {
      return this.currentNum(nest.humidity, 0);
    }
    if (index === 2) {
      return this.currentNum(nest.illuminance, 0);
    }
    if (index === 3) {
      return this.currentNum(nest.smoke, 0);
    }
    return this.currentNum(nest.battery, 0);
  }

  /**
   * 取某一项指标的时间序列。
   *
   * @param points 趋势点
   * @param index 0 温度 / 1 湿度 / 2 光照 / 3 烟雾 / 4 电量
   * @returns 数值序列
   */
  private series(points: EnvPoint[], index: number): number[] {
    const result: number[] = [];
    for (const point of points) {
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

  private times(points: EnvPoint[]): number[] {
    const result: number[] = [];
    for (const point of points) {
      result.push(point.time);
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

  private displayValue(value: number, unit: string): string {
    return (unit === '℃' ? value.toFixed(1) : Math.round(value).toString()) + unit;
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

  private statusOf(values: number[], threshold: number): string {
    if (threshold <= 0) {
      return '正常';
    }
    return this.maxOf(values) >= threshold ? '异常' : '正常';
  }

  /**
   * 24 小时趋势卡，视觉与首页环境趋势页一致。
   *
   * 趋势点与当前值都在卡片内部读取：页面读数来自普通单例仓库，只有读一次
   * snapshotTick，卡片内的 UI 节点才会挂到刷新令牌上随轮询重绘。
   *
   * @param title 指标名称
   * @param shortName 最高 / 最低统计简称
   * @param unit 单位
   * @param symbol 图标
   * @param color 曲线与数值强调色
   * @param softColor 图标底座颜色
   * @param fillStart 渐变起点
   * @param fillEnd 渐变终点
   * @param threshold 阈值（0 表示无）
   * @param index 指标序号
   */
  @LocalBuilder
  private trendCard(title: string, shortName: string, unit: string,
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
          Text(this.currentText(index) === '--' ? '--' : this.currentText(index) + unit)
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(color)
            .maxLines(1)
          Text('当前值')
            .fontSize(10)
            .fontColor(this.scheme().textTertiary)
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%')

      Text(this.historyNote())
        .width('100%')
        .fontSize(11)
        .fontColor(this.scheme().textSecondary)

      if (this.trendPoints().length === 0) {
        Column({ space: 6 }) {
          Text('--')
            .fontSize(30)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textTertiary)
          Text('暂无开发板上报数据')
            .fontSize(11)
            .fontColor(this.scheme().textTertiary)
        }
        .width('100%')
        .height(170)
        .justifyContent(FlexAlign.Center)
        .borderRadius(12)
        .backgroundColor(this.scheme().surfaceMuted)
      } else {
        TrendChart({
          values: this.series(this.trendPoints(), index),
          times: this.times(this.trendPoints()),
          color: color,
          unit: unit,
          fillStart: fillStart,
          fillEnd: fillEnd,
          threshold: threshold,
          chartHeight: 170
        })

        Row({ space: 8 }) {
          this.statItem('最高' + shortName, unit, index, true, HorizontalAlign.Start)
          this.statItem('最低' + shortName, unit, index, false, HorizontalAlign.Center)
          Column({ space: 4 }) {
            Text('数据状态')
              .fontSize(10)
              .fontColor(this.scheme().textTertiary)
            Text(this.statusOf(this.series(this.trendPoints(), index), threshold))
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.statusOf(this.series(this.trendPoints(), index), threshold) === '异常' ?
                this.scheme().danger : this.scheme().success)
              .padding({ left: 10, right: 10, top: 3, bottom: 3 })
              .borderRadius(10)
              .backgroundColor(this.statusOf(this.series(this.trendPoints(), index), threshold) === '异常' ?
                this.scheme().dangerSoft : this.scheme().successSoft)
          }
          .alignItems(HorizontalAlign.End)
          .layoutWeight(1)
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding(Dimens.CARD_PADDING)
    .borderRadius(Dimens.CARD_RADIUS)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 12, color: this.scheme().shadow, offsetX: 0, offsetY: 4 })
  }

  @LocalBuilder
  private statItem(label: string, unit: string, index: number, useMax: boolean, align: HorizontalAlign) {
    Column({ space: 4 }) {
      Text(label)
        .fontSize(10)
        .fontColor(this.scheme().textTertiary)
      Text(this.statValue(index, useMax, unit))
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
        .maxLines(1)
    }
    .alignItems(align)
    .layoutWeight(1)
  }

  /**
   * 趋势统计值：最高 / 最低。
   *
   * @param index 指标序号
   * @param useMax true 取最高，false 取最低
   * @param unit 单位
   * @returns 展示文本
   */
  private statValue(index: number, useMax: boolean, unit: string): string {
    const values: number[] = this.series(this.trendPoints(), index);
    return this.displayValue(useMax ? this.maxOf(values) : this.minOf(values), unit);
  }

  private refreshMenu(): HdsNavigationMenuItemOptions[] {
    const item: HdsNavigationMenuItemOptions = {
      content: {
        icon: ('sys.symbol.arrow_clockwise'),
        action: () => this.onRefresh()
      }
    };
    return [item];
  }

  @LocalBuilder
  headerOverlay() {
    Row() {
      AppIconButton({
        symbol: $r('sys.symbol.arrow_clockwise'),
        buttonSize: Dimens.HEADER_ACTION_SIZE,
        iconSize: Dimens.FONT_TITLE,
        onTap: () => this.onRefresh()
      })
    }
    .width('100%')
    .height(56)
    .justifyContent(FlexAlign.End)
    .alignItems(VerticalAlign.Center)
    .padding({ right: Dimens.PAGE_HORIZONTAL })
  }

  build() {
    PageScaffold({
      contentBottomSpace: 24,
      pageTitle: '全部传感器',
      pageSubtitle: this.current().name + ' · ' + this.linkText,
      showBack: true,
      onBack: () => this.onBack(),
      hasHeaderOverlay: true,
      headerOverlay: () => {
        this.headerOverlay();
      },
      content: () => {
        this.pageContent();
      }
    })
  }

  /** 标题栏：返回、标题、设备状态与刷新。 */
  @Builder
  pageHeader() {
    Row({ space: Dimens.GAP_MD }) {
        AppIconButton({
          symbol: $r('sys.symbol.chevron_left'),
          buttonSize: 40,
          iconSize: 20,
          onTap: () => this.onBack()
        })
        Column({ space: 3 }) {
          Text('全部传感器')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
          Text(this.current().name + ' · ' + this.linkText)
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        AppIconButton({
          symbol: $r('sys.symbol.arrow_clockwise'),
          buttonSize: Dimens.HEADER_ACTION_SIZE,
          iconSize: Dimens.FONT_TITLE,
          onTap: () => this.onRefresh()
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({
        left: Dimens.PAGE_HORIZONTAL,
        right: Dimens.PAGE_HORIZONTAL,
        top: 8,
        bottom: 10
      })
  }

  /** 页面内容：环境趋势与其余传感器。 */
  @LocalBuilder
  pageContent() {
    Column({ space: 14 }) {
      Row() {
        Text('最后更新 ' + formatRelativeTime(this.current().updatedAt))
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
        Blank()
        Text('超阈值项显示为红色')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
      }
      .width('100%')

      Text('环境趋势')
        .width('100%')
        .fontSize(Dimens.FONT_BODY)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
        .margin({ top: Dimens.GAP_SM })

      this.trendCard('温度', '温度', '℃',
        $r('sys.symbol.thermometer'), '#F97316', 'rgba(249, 115, 22, 0.12)',
        'rgba(249, 115, 22, 0.22)', 'rgba(249, 115, 22, 0.01)', 40, 0)
      this.trendCard('湿度', '湿度', '%',
        $r('sys.symbol.drop'), this.scheme().statBlueAccent, 'rgba(37, 99, 235, 0.10)',
        'rgba(37, 99, 235, 0.20)', 'rgba(37, 99, 235, 0.01)', 0, 1)
      this.trendCard('光照', '光照', 'lx',
        $r('sys.symbol.lightbulb'), this.scheme().statAmberAccent, 'rgba(245, 158, 11, 0.14)',
        'rgba(245, 158, 11, 0.20)', 'rgba(245, 158, 11, 0.01)', 0, 2)
      this.trendCard('烟雾浓度', '烟雾', '',
        $r('sys.symbol.smoke_fill'), this.scheme().sensorViolet, 'rgba(124, 58, 237, 0.12)',
        'rgba(124, 58, 237, 0.20)', 'rgba(124, 58, 237, 0.01)', 50, 3)
      this.trendCard('电量', '电量', '%',
        $r('sys.symbol.battery_75percent'), this.scheme().statGreenAccent, 'rgba(16, 185, 129, 0.12)',
        'rgba(16, 185, 129, 0.20)', 'rgba(16, 185, 129, 0.01)', 0, 4)

      this.group('安防监测', RowGroupKind.Security)
      this.group('运行状态', RowGroupKind.Runtime)

      Text(this.current().id === 'n1'
        ? '数据每 ' + this.current().reportPeriod.toString() + ' 秒由开发板上报；未上报字段显示“--”，不做默认值填充'
        : '本地演示机巢数据，可在“我的 → 修改机巢数据”中修改')
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .lineHeight(16)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: Dimens.GAP_LG })
    }
    .width('100%')
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL })
  }

  @LocalBuilder
  private group(title: string, kind: RowGroupKind) {
    Column() {
      Text(title)
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ bottom: Dimens.GAP_SM })

      Column() {
        ForEach(this.rowsOf(kind), (row: SensorRow, index: number) => {
          this.sensorRow(row)
          if (index < this.rowsOf(kind).length - 1) {
            Divider()
              .color(this.scheme().divider)
              .strokeWidth(0.5)
              .margin({ left: Dimens.GAP_LG, right: Dimens.GAP_LG })
          }
        }, (row: SensorRow) => this.snapshotTick.toString() + '|' + row.name + '|' + row.value + '|' + row.state + '|' +
          (row.exceeded ? '1' : '0'))
      }
      .width('100%')
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .backgroundColor(this.scheme().surface)
      .border({ width: 1, color: this.scheme().border })
      .clip(true)
      .margin({ bottom: Dimens.GAP_LG })
    }
    .width('100%')
  }

  /**
   * 取当前分组的最新行数据。
   *
   * @param kind 分组类型
   * @returns 行数据
   */
  private rowsOf(kind: RowGroupKind): SensorRow[] {
    return kind === RowGroupKind.Security ? this.securityRows() : this.runtimeRows();
  }

  @Builder
  sensorRow(row: SensorRow) {
    Row({ space: Dimens.GAP_MD }) {
      Column({ space: 3 }) {
        Text(row.name)
          .fontSize(Dimens.FONT_BODY)
          .fontColor(row.exceeded ? this.scheme().danger : this.scheme().textPrimary)
        Text(row.threshold)
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Row({ space: 4 }) {
        Text(row.value)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(row.exceeded ? this.scheme().danger :
            (row.missing ? this.scheme().textDisabled : this.scheme().textPrimary))
        Text(row.unit)
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textTertiary)
      }
      .alignItems(VerticalAlign.Bottom)

      if (row.showState) {
        Text(row.state)
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(row.exceeded ? this.scheme().danger :
            (row.missing ? this.scheme().textDisabled : this.scheme().success))
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .borderRadius(Dimens.RADIUS_SMALL)
          .backgroundColor(row.exceeded ? this.scheme().dangerSoft :
            (row.missing ? this.scheme().surfaceMuted : this.scheme().successSoft))
      }
    }
    .width('100%')
    .padding({ left: Dimens.GAP_LG, right: Dimens.GAP_LG, top: 12, bottom: 12 })
    .alignItems(VerticalAlign.Center)
    .backgroundColor(row.exceeded ? this.scheme().dangerSoft : Color.Transparent)
  }
}
