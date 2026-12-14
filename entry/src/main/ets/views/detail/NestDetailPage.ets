import {
  formatCoordinate,
  formatReading,
  formatRelativeTime,
  statusText,
  workModeText
} from '../../common/Formatters';
import { NestCommand } from '../../model/Command';
import { metricLevel, nestSeed } from '../../common/NestTrend';
import { nestPhoto } from '../../common/NestPhotos';
import { AlertLevel, AlertRecord, AlertState, AlertType } from '../../model/Alert';
import { ChargingState, Nest, NestStatus } from '../../model/Nest';
import { HistoryPoint } from '../../model/NestHistory';
import { AppRepository } from '../../data/AppRepository';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { AppIconButton } from '../../components/AppIconButton';
import { EnvMetricTile } from '../../components/EnvMetricTile';
import { NestAlertCard } from '../../components/NestAlertCard';
import { NestSceneView } from '../../components/NestSceneView';
import { PageScaffold } from '../../components/PageScaffold';
import { StatusChip } from '../../components/StatusChip';
import { NestSceneController } from '../../viewmodel/NestSceneController';
import { AmapMapView } from '../map/AmapMapView';

/** 环境监测卡片类型。 */
enum MetricKind {
  /** 温度。 */
  Temperature = 0,
  /** 湿度。 */
  Humidity = 1,
  /** 光照。 */
  Illuminance = 2,
  /** 电池。 */
  Battery = 3,
  /** 烟雾浓度。 */
  Smoke = 4
}

/** 安装信息行类型。 */
enum InfoKind {
  /** 安装地址。 */
  Address = 0,
  /** 坐标。 */
  Coordinate = 1,
  /** 设备编号。 */
  DeviceId = 2,
  /** 运行模式。 */
  Mode = 3,
  /** 更新时间。 */
  UpdatedAt = 4
}

/** 远程按钮样式。 */
enum ActionKind {
  /** 普通：描边 + 次要文字色。 */
  Normal = 0,
  /** 强调：浅色底 + 强调色文字。 */
  Accent = 1,
  /** 主操作：强调色填充。 */
  Primary = 2,
  /** 危险：危险色描边。 */
  Danger = 3
}

/** 机巢详情全屏页。 */
@Component
export struct NestDetailPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop @Watch('onNestChanged') nest: Nest = new Nest();
  @Prop resultText: string = '';
  @Prop resultError: boolean = false;
  /** 已受理的指令令牌（指令 + 时间戳），变化时驱动三维动画。 */
  @Prop @Watch('onIssuedChanged') issued: string = '';
  onClose: () => void = () => {
  };
  onCommand: (command: NestCommand) => void = () => {
  };

  /** 打开全部传感器详情。 */
  onOpenSensors: () => void = () => {
  };

  /** 三维视图操作句柄。 */
  private sceneController: NestSceneController = new NestSceneController();

  /** 页面是否正在滚动：滚动期间暂停三维重绘，保证滑动跟手。 */
  @State private scrolling: boolean = false;

  /** 三维视图自动旋转开关。 */
  @State private autoRotate: boolean = true;

  /**
   * 实时数据版本号。
   *
   * 页面读数直接从仓库读取，仓库是普通单例、不受 ArkUI 观察；每次父组件推来新的
   * nest 快照时递增该状态，读取读数的方法同时读它，把读数的 UI 节点挂到状态上，
   * 遥测到达后才能就地刷新，而不是等退出重进。
   */
  @State private dataTick: number = 0;

  /** 地图卡只展示当前机巢，坐标不变时不重建标记。 */
  @State private mapNests: Nest[] = [];
  private mapLatitude: number = 0;
  private mapLongitude: number = 0;

  aboutToAppear(): void {
    this.mapLatitude = this.nest.latitude;
    this.mapLongitude = this.nest.longitude;
    this.mapNests = [this.nest];
  }

  /**
   * 机巢坐标变化时更新地图卡；普通遥测刷新不重建地图。
   */
  onNestChanged(): void {
    // 父组件每次同步都会推来新的快照，这里递增版本号驱动读数刷新
    this.dataTick = this.dataTick + 1;
    if (this.nest.latitude === this.mapLatitude && this.nest.longitude === this.mapLongitude) {
      return;
    }
    this.mapLatitude = this.nest.latitude;
    this.mapLongitude = this.nest.longitude;
    this.mapNests = [this.nest];
  }

  /**
   * 当前告警列表：全部未处理告警按时间倒序；机巢处于告警状态但没有记录时，
   * 按烟雾 / 温度读数生成一条临时告警，保证详情页始终能看到告警卡。
   *
   * @returns 展示用告警列表
   */
  private displayAlerts(): AlertRecord[] {
    const tick: number = this.dataTick;
    if (tick < 0) {
      return [];
    }
    const result: AlertRecord[] = [];
    for (const alert of AppRepository.getInstance().listAlerts()) {
      if (alert.nestId !== this.nest.id || alert.state === AlertState.Done) {
        continue;
      }
      result.push(alert);
    }
    if (result.length === 0 && this.nest.status === NestStatus.Alarm) {
      result.push(this.syntheticAlert());
    }
    result.sort((first: AlertRecord, second: AlertRecord): number => second.time - first.time);
    return result;
  }

  /**
   * 无告警记录时按机巢读数合成告警。
   *
   * @returns 临时告警
   */
  private syntheticAlert(): AlertRecord {
    const alert: AlertRecord = new AlertRecord();
    alert.nestId = this.nest.id;
    alert.level = AlertLevel.Critical;
    alert.state = AlertState.Pending;
    alert.time = this.nest.updatedAt;
    if (this.nest.smoke !== null && this.nest.smoke > this.nest.smokeLimit) {
      alert.type = AlertType.Smoke;
      alert.value = this.nest.smoke;
      alert.threshold = this.nest.smokeLimit;
    } else if (this.nest.temperature !== null && this.nest.temperature > this.nest.tempHigh) {
      alert.type = AlertType.Temperature;
      alert.value = this.nest.temperature;
      alert.threshold = this.nest.tempHigh;
      alert.unit = '℃';
    } else {
      alert.type = AlertType.Tilt;
      alert.binary = true;
      alert.value = 1;
      alert.threshold = 1;
    }
    return alert;
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  /** 01 的开发板最新读数；没有上报时返回 null，页面显示 --。 */
  private linkedPoint(): HistoryPoint | null {
    // 读一次版本号，让调用方（Text / 指标卡）挂到 dataTick 上，遥测到达即刷新
    const tick: number = this.dataTick;
    if (tick < 0 || this.nest.id !== 'n1') {
      return null;
    }
    return AppRepository.getInstance().latestLinkedReading();
  }

  /**
   * 取某个环境指标的最新读数。
   *
   * 01 优先用开发板最近一次上报，其它机巢用仓库快照；未上报返回 null。
   *
   * @param kind 指标类型
   * @returns 读数
   */
  private metricValue(kind: MetricKind): number | null {
    const point: HistoryPoint | null = this.linkedPoint();
    if (this.nest.id === 'n1') {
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
      if (kind === MetricKind.Smoke) {
        return point.smoke;
      }
      return point.battery;
    }
    if (kind === MetricKind.Temperature) {
      return this.nest.temperature;
    }
    if (kind === MetricKind.Humidity) {
      return this.nest.humidity;
    }
    if (kind === MetricKind.Illuminance) {
      return this.nest.illuminance;
    }
    if (kind === MetricKind.Smoke) {
      return this.nest.smoke;
    }
    return this.nest.battery;
  }

  /**
   * 指标曲线基线量程。
   *
   * @param kind 指标类型
   * @returns 量程上限
   */
  private metricMax(kind: MetricKind): number {
    if (kind === MetricKind.Temperature) {
      return 45;
    }
    if (kind === MetricKind.Illuminance) {
      return 2000;
    }
    return 100;
  }

  /**
   * 指标展示小数位。
   *
   * @param kind 指标类型
   * @returns 小数位
   */
  private metricDigits(kind: MetricKind): number {
    return kind === MetricKind.Temperature ? 1 : 0;
  }

  private levelFor(value: number | null, max: number): number {
    return value === null ? 0.05 : metricLevel(value, max);
  }

  /** 01 且没有任何开发板数据：详情页读数与状态时间显示 --。 */
  private noLinkedData(): boolean {
    return this.nest.id === 'n1' && this.linkedPoint() === null;
  }

  /**
   * 安装信息行的展示值。
   *
   * @param kind 信息类型
   * @returns 展示文本
   */
  private infoValue(kind: InfoKind): string {
    if (kind === InfoKind.Address) {
      return this.nest.address;
    }
    if (kind === InfoKind.Coordinate) {
      return formatCoordinate(this.nest.longitude) + ', ' + formatCoordinate(this.nest.latitude);
    }
    if (kind === InfoKind.DeviceId) {
      return this.nest.deviceId;
    }
    if (kind === InfoKind.Mode) {
      return this.noLinkedData() ? '--' : workModeText(this.nest.mode);
    }
    return this.noLinkedData() ? '--' : formatRelativeTime(this.nest.updatedAt);
  }

  build() {
    PageScaffold({
      contentBottomSpace: 24,
      pageTitle: this.nest.name,
      pageSubtitle: this.noLinkedData()
        ? statusText(this.nest.status) + ' · ' + this.nest.deviceId + ' · 暂无实时数据'
        : statusText(this.nest.status) + ' · ' + this.nest.deviceId + ' · ' + workModeText(this.nest.mode),
      showBack: true,
      onBack: () => this.onClose(),
      onScrollStart: () => {
        this.scrolling = true;
      },
      onScrollStop: () => {
        this.scrolling = false;
      },
      content: () => {
        this.pageContent();
      }
    })
  }

  /** 标题栏：返回、机巢信息与状态徽标。 */
  @Builder
  pageHeader() {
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

          Text(this.noLinkedData()
            ? this.nest.deviceId + ' · 暂无实时数据'
            : this.nest.deviceId + ' · ' + workModeText(this.nest.mode) + ' · ' +
              formatRelativeTime(this.nest.updatedAt))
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
      .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL, top: 8, bottom: 10 })
  }

  /** 页面内容：三维白模、远程控制与环境读数。 */
  @LocalBuilder
  pageContent() {
    Column() {
      // ---------- 三维白模 ----------
      Column() {
        Row() {
          Column({ space: 2 }) {
            Text('状态')
              .fontSize(Dimens.FONT_BODY)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.scheme().textPrimary)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Row({ space: 6 }) {
            Text('复位视角')
              .fontSize(Dimens.FONT_CAPTION)
              .fontColor(this.scheme().textSecondary)
              .padding({ left: 12, right: 12, top: 7, bottom: 7 })
              .borderRadius(Dimens.RADIUS_PILL)
              .backgroundColor(this.scheme().surfaceMuted)
              .border({ width: 1, color: this.scheme().border })
              .onClick(() => {
                if (this.sceneController.ready) {
                  this.sceneController.resetView();
                }
              })

            Text('自动旋转')
              .fontSize(Dimens.FONT_CAPTION)
              .fontColor(this.autoRotate ? this.scheme().accent : this.scheme().textTertiary)
              .padding({ left: 12, right: 12, top: 7, bottom: 7 })
              .borderRadius(Dimens.RADIUS_PILL)
              .backgroundColor(this.autoRotate ? this.scheme().accentSoft : this.scheme().surfaceMuted)
              .border({ width: 1, color: this.autoRotate ? this.scheme().accentSoft : this.scheme().border })
              .onClick(() => {
                this.autoRotate = !this.autoRotate;
              })
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ left: Dimens.GAP_LG, right: Dimens.GAP_MD, top: Dimens.GAP_MD, bottom: Dimens.GAP_SM })

        NestSceneView({
          lid: this.nest.lid,
          charging: this.nest.charging === ChargingState.Charging,
          offline: this.nest.status === NestStatus.Offline,
          alert: this.nest.status === NestStatus.Alarm,
          noData: this.noLinkedData(),
          photo: nestPhoto(this.nest.id),
          controller: this.sceneController,
          paused: this.scrolling,
          autoRotate: this.autoRotate,
          onAutoRotateChange: (enabled: boolean) => {
            this.autoRotate = enabled;
          },
          stageHeight: 292
        })
      }
      .width('100%')
      .borderRadius(Dimens.CARD_RADIUS)
      .backgroundColor(this.scheme().surface)
      .border({ width: 1, color: this.scheme().border })
      .clip(true)

      // ---------- 告警卡：未处理告警并排显示 ----------
      if (this.displayAlerts().length > 0) {
        Row({ space: 8 }) {
          ForEach(this.displayAlerts(), (alert: AlertRecord) => {
            NestAlertCard({
              alert: alert,
              nestName: this.nest.name
            })
              .layoutWeight(1)
          }, (alert: AlertRecord) => (alert.id.length > 0 ? alert.id :
            alert.type + '_' + alert.time.toString()) + '_' + alert.state.toString() + '_' + alert.value.toString() +
            '_' + alert.threshold.toString())
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
        .margin({ top: Dimens.GAP_MD })
      }

      // ---------- 设备位置地图 ----------
      Stack({ alignContent: Alignment.TopStart }) {
        AmapMapView({
          nests: this.mapNests,
          selectedId: this.nest.id,
          scrollGesturesEnabled: false
        })
          .width('100%')
          .height(180)

        Row({ space: 4 }) {
          SymbolGlyph($r('sys.symbol.location_up_fill'))
            .fontSize(11)
            .fontColor([this.scheme().accent])
          Text('设备位置')
            .fontSize(10)
            .fontColor(this.scheme().textSecondary)
        }
        .padding({ left: 9, right: 11, top: 5, bottom: 5 })
        .borderRadius(Dimens.RADIUS_PILL)
        .backgroundColor(this.scheme().surface)
        .border({ width: 1, color: this.scheme().border })
        .margin({ left: 12, top: 12 })
        .hitTestBehavior(HitTestMode.None)
      }
      .width('100%')
      .height(180)
      .borderRadius(Dimens.CARD_RADIUS)
      .clip(true)
      .border({ width: 1, color: this.scheme().border })
      .margin({ top: Dimens.GAP_MD })

      // ---------- 对应模型的按钮 ----------
      Text('控制')
        .width('100%')
        .fontSize(Dimens.FONT_BODY)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
        .margin({ top: Dimens.GAP_XL, bottom: Dimens.GAP_MD })

      Row({ space: Dimens.GAP_SM }) {
        this.actionButton('开舱', NestCommand.OpenLid, ActionKind.Normal)
        this.actionButton('关舱', NestCommand.CloseLid, ActionKind.Normal)
      }
      .width('100%')

      Row({ space: Dimens.GAP_SM }) {
        this.actionButton('起飞', NestCommand.Takeoff, ActionKind.Normal)
        this.actionButton('降落', NestCommand.Land, ActionKind.Normal)
      }
      .width('100%')
      .margin({ top: Dimens.GAP_SM })

      // ---------- 充电与安全 ----------
      Text('充电与安全')
        .width('100%')
        .fontSize(Dimens.FONT_BODY)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
        .margin({ top: Dimens.GAP_LG, bottom: Dimens.GAP_MD })

      Row({ space: Dimens.GAP_SM }) {
        this.actionButton('开始充电', NestCommand.StartCharging, ActionKind.Normal)
        this.actionButton('停止充电', NestCommand.StopCharging, ActionKind.Normal)
      }
      .width('100%')

      Row() {
        this.actionButton('急停', NestCommand.EmergencyStop, ActionKind.Danger)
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

      // ---------- 环境监测 ----------
      Text('环境监测')
        .width('100%')
        .fontSize(Dimens.FONT_BODY)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
        .margin({ top: Dimens.GAP_XL, bottom: Dimens.GAP_MD })

      Row({ space: Dimens.GAP_SM }) {
        this.metricCard($r('sys.symbol.thermometer'), '#F97316', '℃', '温度', 0.5, MetricKind.Temperature)
        this.metricCard($r('sys.symbol.drop'), this.scheme().statBlueAccent, '%', '湿度', 2.3, MetricKind.Humidity)
      }
      .width('100%')

      Row({ space: Dimens.GAP_SM }) {
        this.metricCard($r('sys.symbol.lightbulb'), this.scheme().statAmberAccent, 'lx', '光照', 4.1,
          MetricKind.Illuminance)
        this.metricCard($r('sys.symbol.battery_75percent'), this.scheme().statGreenAccent, '%', '电池', 5.5,
          MetricKind.Battery)
      }
      .width('100%')
      .margin({ top: Dimens.GAP_SM })

      Row({ space: Dimens.GAP_SM }) {
        this.metricCard($r('sys.symbol.smoke_fill'), this.scheme().sensorViolet, '', '烟雾浓度', 6.7,
          MetricKind.Smoke)
        this.sensorEntryCard()
      }
      .width('100%')
      .margin({ top: Dimens.GAP_SM })

      Column({ space: Dimens.GAP_MD }) {
        this.infoRow('安装地址', InfoKind.Address)
        this.infoRow('坐标', InfoKind.Coordinate)
        this.infoRow('设备编号', InfoKind.DeviceId)
        this.infoRow('运行模式', InfoKind.Mode)
        this.infoRow('更新时间', InfoKind.UpdatedAt)
      }
      .width('100%')
      .padding(Dimens.GAP_MD)
      .borderRadius(Dimens.CARD_RADIUS)
      .backgroundColor(this.scheme().surfaceMuted)
      .margin({ top: Dimens.GAP_MD })
    }
    .width('100%')
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL })
  }

  /**
   * 环境监测指标卡：复用首页环境指标样式（图标、数值、标签、迷你趋势）。
   *
   * 数值在卡片内部读取，卡片才会随 dataTick 一起刷新；如果把数值作为参数传进来，
   * 参数是构建时快照，遥测到达后不会变化。
   *
   * @param symbol 图标
   * @param color 强调色
   * @param unit 单位
   * @param label 指标名
   * @param phase 曲线相位
   * @param kind 指标类型
   */
  @LocalBuilder
  private metricCard(symbol: Resource, color: string, unit: string, label: string,
    phase: number, kind: MetricKind) {
    Column() {
      EnvMetricTile({
        symbol: symbol,
        color: color,
        value: formatReading(this.metricValue(kind), this.metricDigits(kind)),
        unit: unit,
        label: label,
        phase: phase,
        seed: nestSeed(this.nest.id),
        level: this.levelFor(this.metricValue(kind), this.metricMax(kind)),
        showSparkline: this.metricValue(kind) !== null
      })
    }
    .layoutWeight(1)
    .height(136)
    .padding({ left: 10, right: 10, top: 8, bottom: 8 })
    .borderRadius(16)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
  }

  /**
   * 第六张卡：设置按钮，进入全部传感器。
   */
  @Builder
  private sensorEntryCard() {
    Column({ space: 6 }) {
      Stack({ alignContent: Alignment.Center }) {
        Row()
          .width(44)
          .height(44)
          .borderRadius(14)
          .backgroundColor(this.scheme().accentSoft)
        SymbolGlyph($r('sys.symbol.gearshape'))
          .fontSize(21)
          .fontColor([this.scheme().accent])
      }
      .width(44)
      .height(44)

      Text('全部传感器')
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)

      Text('查看全部')
        .fontSize(10)
        .fontColor(this.scheme().textTertiary)
    }
    .layoutWeight(1)
    .height(136)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .borderRadius(16)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .onClick(() => this.onOpenSensors())
  }

  /**
   * 远程按钮：同时驱动三维演示与真实指令。
   *
   * @param label 按钮文案
   * @param command 指令
   * @param kind 样式
   */
  @Builder
  actionButton(label: string, command: NestCommand, kind: ActionKind) {
    Row() {
      Text(label)
        .fontSize(Dimens.FONT_BODY)
        .fontWeight(kind === ActionKind.Primary ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(this.actionTextColor(kind))
    }
    .layoutWeight(1)
    .height(46)
    .justifyContent(FlexAlign.Center)
    .borderRadius(Dimens.RADIUS_MEDIUM)
    .backgroundColor(this.actionBackground(kind))
    .border({ width: kind === ActionKind.Primary ? 0 : 1, color: this.actionBorderColor(kind) })
    .onClick(() => this.onCommand(command))
  }

  /**
   * 指令被受理后驱动三维动画。
   *
   * 只有页面外层的权限校验、AUTO 模式确认都通过、真正下发时才会回调到这里，
   * 因此取消确认不会出现「画面动了、指令没发」的错位。
   */
  onIssuedChanged(): void {
    const token: string = this.issued;
    if (token.length === 0) {
      return;
    }
    const separator: number = token.indexOf(':');
    const command: string = separator < 0 ? token : token.substring(0, separator);
    if (command === NestCommand.OpenLid) {
      this.sceneController.openHatch();
    } else if (command === NestCommand.CloseLid) {
      this.sceneController.closeHatch();
    } else if (command === NestCommand.Takeoff) {
      this.sceneController.takeoff();
    } else if (command === NestCommand.Land) {
      this.sceneController.land();
    } else if (command === NestCommand.StartCharging) {
      this.sceneController.startCharging();
    } else if (command === NestCommand.StopCharging) {
      this.sceneController.stopCharging();
    } else if (command === NestCommand.EmergencyStop) {
      this.sceneController.emergencyStop();
    }
  }

  private actionTextColor(kind: ActionKind): string {
    if (kind === ActionKind.Primary) {
      return this.scheme().onAccent;
    }
    if (kind === ActionKind.Accent) {
      return this.scheme().accent;
    }
    if (kind === ActionKind.Danger) {
      return this.scheme().danger;
    }
    return this.scheme().textSecondary;
  }

  private actionBackground(kind: ActionKind): string {
    if (kind === ActionKind.Primary) {
      return this.scheme().accent;
    }
    if (kind === ActionKind.Accent) {
      return this.scheme().accentSoft;
    }
    if (kind === ActionKind.Danger) {
      return this.scheme().dangerSoft;
    }
    return this.scheme().surface;
  }

  private actionBorderColor(kind: ActionKind): string {
    if (kind === ActionKind.Accent) {
      return this.scheme().accentSoft;
    }
    if (kind === ActionKind.Danger) {
      return this.scheme().danger;
    }
    return this.scheme().border;
  }

  @LocalBuilder
  infoRow(label: string, kind: InfoKind) {
    Row() {
      Text(label)
        .width(72)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
      Text(this.infoValue(kind))
        .fontSize(Dimens.FONT_SMALL)
        .fontColor(this.scheme().textSecondary)
        .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }
}
