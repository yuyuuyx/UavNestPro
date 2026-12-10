import {
  chargingText,
  formatBattery,
  formatCoordinate,
  formatReading,
  formatRelativeTime,
  lidText,
  statusText,
  workModeText
} from '../../common/Formatters';
import { NestCommand } from '../../model/Command';
import { ChargingState, LidState, Nest } from '../../model/Nest';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { AppIconButton } from '../../components/AppIconButton';
import { NestSceneView } from '../../components/NestSceneView';
import { PageScaffold } from '../../components/PageScaffold';
import { SensorTile } from '../../components/SensorTile';
import { StatusChip } from '../../components/StatusChip';
import { NestSceneController } from '../../viewmodel/NestSceneController';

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
  @Prop nest: Nest = new Nest();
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

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  build() {
    PageScaffold({
      contentBottomSpace: 24,
      pageTitle: this.nest.name,
      pageSubtitle: statusText(this.nest.status) + ' · ' + this.nest.deviceId + ' · ' +
        workModeText(this.nest.mode),
      showBack: true,
      onBack: () => this.onClose(),
      onScrollStart: () => {
        this.scrolling = true;
      },
      onScrollStop: () => {
        this.scrolling = false;
      },
      content: this.pageContent.bind(this)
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

          Text(this.nest.deviceId + ' · ' + workModeText(this.nest.mode) + ' · ' +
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
  @Builder
  pageContent() {
    Column() {
      // ---------- 三维白模 ----------
      Column() {
        Row() {
          Column({ space: 2 }) {
            Text('三维状态')
              .fontSize(Dimens.FONT_BODY)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.scheme().textPrimary)
            Text('产品白模 · 舱盖 / 升降台 / 起降实时联动')
              .fontSize(Dimens.FONT_CAPTION)
              .fontColor(this.scheme().textTertiary)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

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
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ left: Dimens.GAP_LG, right: Dimens.GAP_MD, top: Dimens.GAP_MD, bottom: Dimens.GAP_SM })

        NestSceneView({
          lid: this.nest.lid,
          charging: this.nest.charging === ChargingState.Charging,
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

      // ---------- 对应模型的按钮 ----------
      Text('三维控制')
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
        this.actionButton('起飞', NestCommand.Takeoff, ActionKind.Accent)
        this.actionButton('降落', NestCommand.Land, ActionKind.Primary)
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

      // ---------- 环境读数 ----------
      Row() {
        Text('环境读数')
          .fontSize(Dimens.FONT_BODY)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
        Blank()
        Text('全部传感器 ›')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().accent)
          .padding({ left: 8, top: 4, bottom: 4 })
          .onClick(() => this.onOpenSensors())
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: Dimens.GAP_XL, bottom: Dimens.GAP_MD })

      Row({ space: Dimens.GAP_SM }) {
        SensorTile({
          symbol: $r('sys.symbol.thermometer'),
          label: '温度',
          value: formatReading(this.nest.temperature, 1),
          unit: '℃',
          accent: this.scheme().statusAlarm
        })
        SensorTile({
          symbol: $r('sys.symbol.drop'),
          label: '湿度',
          value: formatReading(this.nest.humidity),
          unit: '%',
          accent: this.scheme().accent
        })
      }
      .width('100%')

      Row({ space: Dimens.GAP_SM }) {
        SensorTile({
          symbol: $r('sys.symbol.lightbulb'),
          label: '光照',
          value: formatReading(this.nest.illuminance),
          unit: 'lx',
          accent: this.scheme().statusCharging
        })
        SensorTile({
          symbol: this.nest.lid === LidState.Open ? $r('sys.symbol.doors_and_windows_open') :
            $r('sys.symbol.doors_and_windows_closed'),
          label: '舱盖',
          value: lidText(this.nest.lid),
          accent: this.scheme().info
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_SM })

      Row({ space: Dimens.GAP_SM }) {
        SensorTile({
          symbol: $r('sys.symbol.bolt'),
          label: '充电 · ' + formatBattery(this.nest.battery),
          value: chargingText(this.nest.charging),
          accent: this.scheme().statusOnline
        })
        SensorTile({
          symbol: $r('sys.symbol.location_up'),
          label: '坐标',
          value: formatCoordinate(this.nest.longitude) + ', ' + formatCoordinate(this.nest.latitude),
          accent: this.scheme().sensorViolet,
          smallValue: true
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_SM })

      Column({ space: Dimens.GAP_MD }) {
        this.infoRow('安装地址', this.nest.address)
        this.infoRow('设备编号', this.nest.deviceId)
        this.infoRow('运行模式', workModeText(this.nest.mode))
        this.infoRow('更新时间', formatRelativeTime(this.nest.updatedAt))
      }
      .width('100%')
      .padding(Dimens.GAP_MD)
      .borderRadius(Dimens.CARD_RADIUS)
      .backgroundColor(this.scheme().surfaceMuted)
      .margin({ top: Dimens.GAP_MD })

      Text('指令通过 MQTT 下发，设备回执后自动刷新状态；三维画面由本地指令驱动，用于呈现舱盖与起降过程')
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .lineHeight(16)
        .margin({ top: Dimens.GAP_LG, bottom: Dimens.GAP_LG })
    }
    .width('100%')
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL })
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

  @Builder
  infoRow(label: string, value: string) {
    Row() {
      Text(label)
        .width(72)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
      Text(value)
        .fontSize(Dimens.FONT_SMALL)
        .fontColor(this.scheme().textSecondary)
        .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }
}
