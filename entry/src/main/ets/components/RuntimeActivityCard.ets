import { alertTypeText, formatClock } from '../common/Formatters';
import { AlertRecord, AlertState } from '../model/Alert';
import { ChargingState, Nest, NestStatus } from '../model/Nest';
import { Dimens } from '../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';

/** 运行事件类型。 */
enum RuntimeKind {
  Online = 0,
  Alert = 1,
  Charging = 2,
  Offline = 3,
  Sync = 4
}

/** 首页运行动态条目。 */
class RuntimeEvent {
  id: string;
  title: string;
  detail: string;
  time: number;
  kind: RuntimeKind;

  constructor(id: string, title: string, detail: string, time: number, kind: RuntimeKind) {
    this.id = id;
    this.title = title;
    this.detail = detail;
    this.time = time;
    this.kind = kind;
  }
}

/**
 * 首页实时系统运行动态。
 *
 * 从机巢状态、未处理告警与最近一次数据同步时间生成运行事件，按时间倒序展示最多三条。
 */
@Component
export struct RuntimeActivityCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop nests: Nest[] = [];
  @Prop alerts: AlertRecord[] = [];
  /** 最近一次数据同步时间；为 0 时退回机巢更新时间。 */
  @Prop lastSyncAt: number = 0;
  onViewAll: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private colorOf(kind: RuntimeKind): string {
    const scheme: ColorScheme = this.scheme();
    if (kind === RuntimeKind.Online) {
      return scheme.statusOnline;
    }
    if (kind === RuntimeKind.Alert) {
      return scheme.statusAlarm;
    }
    if (kind === RuntimeKind.Charging) {
      return scheme.statusCharging;
    }
    if (kind === RuntimeKind.Offline) {
      return scheme.statusOffline;
    }
    return scheme.accent;
  }

  private softColorOf(kind: RuntimeKind): string {
    const scheme: ColorScheme = this.scheme();
    if (kind === RuntimeKind.Online) {
      return scheme.statusOnlineSoft;
    }
    if (kind === RuntimeKind.Alert) {
      return scheme.statusAlarmSoft;
    }
    if (kind === RuntimeKind.Charging) {
      return scheme.statusChargingSoft;
    }
    if (kind === RuntimeKind.Offline) {
      return scheme.statusOfflineSoft;
    }
    return scheme.accentSoft;
  }

  private symbolOf(kind: RuntimeKind): Resource {
    if (kind === RuntimeKind.Online) {
      return $r('sys.symbol.checkmark_circle');
    }
    if (kind === RuntimeKind.Charging) {
      return $r('sys.symbol.bolt');
    }
    if (kind === RuntimeKind.Sync) {
      return $r('sys.symbol.arrow_clockwise');
    }
    return $r('sys.symbol.exclamationmark_triangle');
  }

  private suffixOf(nest: Nest): string {
    if (nest.deviceId.length >= 2) {
      return nest.deviceId.slice(-2);
    }
    if (nest.name.length >= 2) {
      return nest.name.slice(-2);
    }
    return '--';
  }

  private findNest(nestId: string): Nest | null {
    for (const nest of this.nests) {
      if (nest.id === nestId) {
        return nest;
      }
    }
    return null;
  }

  private latestNest(status: NestStatus): Nest | null {
    let latest: Nest | null = null;
    for (const nest of this.nests) {
      if (nest.status !== status) {
        continue;
      }
      if (latest === null || nest.updatedAt > latest.updatedAt) {
        latest = nest;
      }
    }
    return latest;
  }

  private latestAlert(): AlertRecord | null {
    let latest: AlertRecord | null = null;
    for (const alert of this.alerts) {
      if (alert.state !== AlertState.Pending) {
        continue;
      }
      if (latest === null || alert.time > latest.time) {
        latest = alert;
      }
    }
    return latest;
  }

  /** 最早一条机巢更新时间，作为缺少同步时间时的兜底。 */
  private earliestUpdate(): number {
    let earliest: number = 0;
    for (const nest of this.nests) {
      if (nest.updatedAt <= 0) {
        continue;
      }
      if (earliest === 0 || nest.updatedAt < earliest) {
        earliest = nest.updatedAt;
      }
    }
    return earliest;
  }

  private events(): RuntimeEvent[] {
    const items: RuntimeEvent[] = [];

    const online: Nest | null = this.latestNest(NestStatus.Online);
    if (online !== null) {
      items.push(new RuntimeEvent(
        'online_' + online.id,
        '机巢 ' + this.suffixOf(online) + ' 上线成功',
        '设备在线，环境数据持续上报',
        online.updatedAt,
        RuntimeKind.Online
      ));
    }

    const alert: AlertRecord | null = this.latestAlert();
    if (alert !== null) {
      const nest: Nest | null = this.findNest(alert.nestId);
      const suffix: string = nest !== null ? this.suffixOf(nest) : '--';
      items.push(new RuntimeEvent(
        'alert_' + alert.id,
        '机巢 ' + suffix + ' 环境异常',
        alertTypeText(alert.type) + '，请及时检查',
        alert.time,
        RuntimeKind.Alert
      ));
    } else {
      const charging: Nest | null = this.latestNest(NestStatus.Charging);
      if (charging !== null) {
        const battery: string = charging.charging === ChargingState.Charging && charging.battery !== null ?
          '，电量 ' + Math.round(charging.battery).toString() + '%' : '';
        items.push(new RuntimeEvent(
          'charging_' + charging.id,
          '机巢 ' + this.suffixOf(charging) + ' 进入充电',
          '设备正在充电' + battery,
          charging.updatedAt,
          RuntimeKind.Charging
        ));
      } else {
        const offline: Nest | null = this.latestNest(NestStatus.Offline);
        if (offline !== null) {
          items.push(new RuntimeEvent(
            'offline_' + offline.id,
            '机巢 ' + this.suffixOf(offline) + ' 已离线',
            '设备离线，等待重新连接',
            offline.updatedAt,
            RuntimeKind.Offline
          ));
        }
      }
    }

    const syncTime: number = this.lastSyncAt > 0 ? this.lastSyncAt : this.earliestUpdate();
    if (syncTime > 0) {
      items.push(new RuntimeEvent(
        'sync',
        '系统数据同步完成',
        '设备状态及环境数据更新成功',
        syncTime,
        RuntimeKind.Sync
      ));
    }

    items.sort((left: RuntimeEvent, right: RuntimeEvent) => right.time - left.time);
    return items.slice(0, 3);
  }

  @Builder
  private eventRow(event: RuntimeEvent) {
    Row({ space: 11 }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph(this.symbolOf(event.kind))
          .fontSize(15)
          .fontColor([this.colorOf(event.kind)])
      }
      .width(30)
      .height(30)
      .borderRadius(10)
      .backgroundColor(this.softColorOf(event.kind))

      Column({ space: 4 }) {
        Text(event.title)
          .fontSize(Dimens.FONT_BODY)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(event.detail)
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text(formatClock(event.time))
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .maxLines(1)
    }
    .width('100%')
    .height(54)
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 6 }) {
        Row()
          .width(4)
          .height(17)
          .borderRadius(2)
          .backgroundColor(this.scheme().accent)
        Text('实时运行动态')
          .fontSize(Dimens.FONT_TITLE)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
        Blank()
        Text('实时更新')
          .fontSize(Dimens.FONT_CAPTION)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.scheme().success)
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .borderRadius(Dimens.RADIUS_PILL)
          .backgroundColor(this.scheme().successSoft)
      }
      .width('100%')

      if (this.events().length === 0) {
        Text('暂无运行记录')
          .width('100%')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textTertiary)
          .textAlign(TextAlign.Center)
          .padding({ top: 8, bottom: 8 })
      } else {
        Column({ space: 13 }) {
          ForEach(this.events(), (event: RuntimeEvent) => {
            this.eventRow(event)
          }, (event: RuntimeEvent) => event.id + '_' + event.time.toString() + '_' + event.title + '_' +
            this.themeMode)
        }
        .width('100%')
      }

      Row()
        .width('100%')
        .height(1)
        .backgroundColor(this.scheme().divider)

      Row({ space: 4 }) {
        Text('查看全部运行记录')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textTertiary)
        Text('→')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textTertiary)
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .padding(Dimens.CARD_PADDING)
    .borderRadius(Dimens.HOME_CARD_RADIUS)
    .backgroundColor(this.scheme().homeGlass)
    .border({ width: 1, color: this.scheme().homeGlassBorder })
    .shadow({ radius: 16, color: this.scheme().shadow, offsetX: 0, offsetY: 6 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
    .onClick(() => this.onViewAll())
  }
}