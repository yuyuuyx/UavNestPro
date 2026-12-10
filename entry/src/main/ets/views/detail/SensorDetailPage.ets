import { formatRelativeTime } from '../../common/Formatters';
import { ChargingState, LidState, Nest } from '../../model/Nest';
import { AppRepository } from '../../data/AppRepository';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { Dimens } from '../../theme/Dimens';
import { AppIconButton } from '../../components/AppIconButton';
import { PageScaffold } from '../../components/PageScaffold';
import { HdsNavigationMenuItemOptions } from '@kit.UIDesignKit';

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
      nest.doorMagnet + '|' + nest.pir + '|' + nest.lid + '|' + nest.charging;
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
    return row;
  }

  /** 环境类传感器。 */
  private environmentRows(): SensorRow[] {
    const nest: Nest = this.current();
    const rows: SensorRow[] = [];
    const temp: number | null = nest.temperature;
    rows.push(this.row('温度', this.num(temp, 1), '℃',
      '上限 ' + nest.tempHigh.toFixed(0) + ' ℃ · 回差 ' + nest.tempHysteresis.toFixed(0) + ' ℃',
      temp !== null && temp > nest.tempHigh, temp === null));

    const humidity: number | null = nest.humidity;
    rows.push(this.row('湿度', this.num(humidity, 0), '%RH', '量程 0—100 %RH', false, humidity === null));

    const lux: number | null = nest.illuminance;
    rows.push(this.row('光照', this.num(lux, 0), 'lx', '辅助照明参考', false, lux === null));

    const smoke: number | null = nest.smoke;
    rows.push(this.row('烟雾浓度', this.num(smoke, 0), '',
      '阈值 ' + nest.smokeLimit.toFixed(0) + '（量纲与固件一致）',
      smoke !== null && smoke > nest.smokeLimit, smoke === null));
    return rows;
  }

  /** 安防类传感器。 */
  private securityRows(): SensorRow[] {
    const nest: Nest = this.current();
    const rows: SensorRow[] = [];
    const leak: boolean | null = nest.waterLeak;
    const leakRow: SensorRow = this.row('水浸状态', leak === null ? '--' : (leak ? '报警' : '正常'), '',
      nest.waterEnabled ? '使能开启 · 触发即告警' : '使能关闭',
      leak === true && nest.waterEnabled, leak === null);
    leakRow.showState = false;
    rows.push(leakRow);

    const door: boolean | null = nest.doorMagnet;
    const doorRow: SensorRow = this.row('门磁状态', door === null ? '--' : (door ? '打开' : '闭合'), '',
      '舱盖闭合为正常', false, door === null);
    doorRow.showState = false;
    rows.push(doorRow);

    const pir: boolean | null = nest.pir;
    const pirRow: SensorRow = this.row('人体红外', pir === null ? '--' : (pir ? '有人' : '无人'), '',
      '检测到人体即告警', pir === true, pir === null);
    pirRow.showState = false;
    rows.push(pirRow);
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

  /** 运行状态类。 */
  private runtimeRows(): SensorRow[] {
    const nest: Nest = this.current();
    const rows: SensorRow[] = [];
    rows.push(this.row('舱盖', nest.lid === LidState.Open ? '开启' : '关闭', '',
      '与门磁状态联动', false, false));
    rows.push(this.row('充电', nest.charging === ChargingState.Charging ? '充电中' : '空闲', '',
      '继电器回路通断', false, false));
    return rows;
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

  @Builder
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
      pageTitle: '传感器详情',
      pageSubtitle: this.current().name + ' · ' + this.linkText,
      showBack: true,
      onBack: () => this.onBack(),
      hasHeaderOverlay: true,
      headerOverlay: this.headerOverlay.bind(this),
      content: this.pageContent.bind(this)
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
          Text('传感器详情')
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

  /** 页面内容：四组传感器读数。 */
  @Builder
  pageContent() {
    Column() {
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
      .margin({ bottom: Dimens.GAP_MD })

      this.group('环境监测', this.environmentRows())
      this.group('安防监测', this.securityRows())
      this.group('姿态与倾斜', this.attitudeRows())
      this.group('运行状态', this.runtimeRows())

      Text('数据每 ' + this.current().reportPeriod.toString() +
        ' 秒由开发板上报；未上报字段显示“--”，不做默认值填充')
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .lineHeight(16)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: Dimens.GAP_LG })
    }
    .width('100%')
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL })
  }

  @Builder
  group(title: string, rows: SensorRow[]) {
    Column() {
      Text(title)
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ bottom: Dimens.GAP_SM })

      Column() {
        ForEach(rows, (row: SensorRow, index: number) => {
          this.sensorRow(row)
          if (index < rows.length - 1) {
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
