import { AppRepository, SelfCheckResult } from '../../data/AppRepository';
import { AlertState } from '../../model/Alert';
import { AppButton, ButtonKind } from '../../components/AppButton';
import { AppIconButton } from '../../components/AppIconButton';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { Dimens } from '../../theme/Dimens';

/** 「告警记录」在检查清单中的位置。 */
const ALERT_ITEM_INDEX: number = 4;

/** 自检阶段。 */
enum SelfCheckPhase {
  Running = 0,
  Done = 1,
  Failed = 2
}

/** 单项检查状态。 */
enum CheckState {
  Pending = 0,
  Checking = 1,
  Ok = 2,
  Failed = 3,
  Abnormal = 4
}

/** 自检项定义。 */
class SelfCheckItem {
  title: string = '';
  description: string = '';

  constructor(title: string, description: string) {
    this.title = title;
    this.description = description;
  }
}

/**
 * 一键自检进度窗口。
 *
 * 参考桌面安全软件的检查窗口：左上角 X 关闭，标题下方显示整体进度条与逐项检查结果；
 * 检测过程中可随时取消，取消后显示「检测失败」，也可以重新检测。
 */
@Component
export struct SelfCheckDialog {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  /** 关闭窗口（左上角 X 或完成后点「完成」）。 */
  onClose: () => void = () => {
  };
  /** 自检完成回调，用于刷新首页数据与日志。 */
  onFinished: () => void = () => {
  };
  /** 查看详情（跳转告警中心）。 */
  onView: () => void = () => {
  };

  @State private phase: SelfCheckPhase = SelfCheckPhase.Running;
  @State private progress: number = 0;
  @State private states: CheckState[] = [];
  @State private resultText: string = '';
  @State private failedAt: number = 0;
  @State private deviceCount: number = 0;
  @State private alarmCount: number = 0;
  @State private pendingCount: number = 0;
  @State private abnormalCount: number = 0;
  /** 「告警记录」检查完成后是否已经发现问题（用于进度条转红）。 */
  @State private issueFound: boolean = false;

  private items: SelfCheckItem[] = [];
  private timer: number = -1;

  aboutToAppear(): void {
    this.items = SelfCheckDialog.buildItems();
    this.start();
  }

  aboutToDisappear(): void {
    this.stopTimer();
  }

  /**
   * 自检项清单。
   *
   * @returns 检查项
   */
  private static buildItems(): SelfCheckItem[] {
    const items: SelfCheckItem[] = [];
    items.push(new SelfCheckItem('设备连接', '检查机巢在线状态与心跳'));
    items.push(new SelfCheckItem('机巢档案', '检查名称、坐标与设备编码'));
    items.push(new SelfCheckItem('环境传感器', '检查温度、湿度、光照与烟雾'));
    items.push(new SelfCheckItem('安防传感器', '检查水浸、门磁与人体红外'));
    items.push(new SelfCheckItem('告警记录', '检查未处理告警与告警状态'));
    items.push(new SelfCheckItem('阈值配置', '检查温度、烟雾与倾角阈值'));
    items.push(new SelfCheckItem('数据存储', '检查机巢、告警与日志持久化'));
    items.push(new SelfCheckItem('设备接入', '检查 MQTT 配置与链路状态'));
    return items;
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private stopTimer(): void {
    if (this.timer !== -1) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  /** 开始或重新开始检测。 */
  private start(): void {
    this.stopTimer();
    this.phase = SelfCheckPhase.Running;
    this.progress = 0;
    this.failedAt = 0;
    this.resultText = '';
    this.deviceCount = 0;
    this.alarmCount = 0;
    this.pendingCount = this.countPendingAlerts();
    this.abnormalCount = this.pendingCount > 0 ? 1 : 0;
    this.issueFound = false;
    const initial: CheckState[] = [];
    for (let index = 0; index < this.items.length; index++) {
      initial.push(CheckState.Pending);
    }
    this.states = initial;
    this.timer = setInterval(() => this.advance(), 120);
  }

  /**
   * 统计未处理告警数量。
   *
   * @returns 未处理告警条数
   */
  private countPendingAlerts(): number {
    let pending: number = 0;
    for (const alert of AppRepository.getInstance().listAlerts()) {
      if (alert.state === AlertState.Pending) {
        pending += 1;
      }
    }
    return pending;
  }

  /** 推进进度并刷新逐项状态。 */
  private advance(): void {
    if (this.phase !== SelfCheckPhase.Running) {
      return;
    }
    const next: number = Math.min(100, this.progress + 2);
    this.progress = next;
    // 到达 100% 直接进入完成态，避免先渲染一帧“全部正常”再切成异常
    if (next >= 100) {
      this.finish();
      return;
    }
    const total: number = this.items.length;
    const finished: number = Math.floor(next * total / 100);
    if (finished > ALERT_ITEM_INDEX && this.pendingCount > 0) {
      // 告警项检查完成即视为“发现问题”，进度条立即转红
      this.issueFound = true;
    }
    const states: CheckState[] = [];
    for (let index = 0; index < total; index++) {
      if (index < finished) {
        // 「告警记录」检查完成时就按未处理告警显示异常，不等整体检测结束
        states.push(index === ALERT_ITEM_INDEX && this.pendingCount > 0 ?
          CheckState.Abnormal : CheckState.Ok);
      } else if (index === finished) {
        states.push(CheckState.Checking);
      } else {
        states.push(CheckState.Pending);
      }
    }
    this.states = states;
  }

  /** 检测完成：写入自检日志，未处理告警在「告警记录」项显示异常。 */
  private finish(): void {
    this.stopTimer();
    const result: SelfCheckResult = AppRepository.getInstance().runSelfCheck();
    this.deviceCount = result.deviceCount;
    this.alarmCount = result.alarmCount;
    this.pendingCount = this.countPendingAlerts();
    this.abnormalCount = this.pendingCount > 0 ? 1 : 0;
    this.issueFound = this.pendingCount > 0;
    const states: CheckState[] = [];
    for (let index = 0; index < this.items.length; index++) {
      states.push(index === ALERT_ITEM_INDEX && this.pendingCount > 0 ? CheckState.Abnormal : CheckState.Ok);
    }
    this.states = states;
    this.resultText = '共检查 ' + this.deviceCount.toString() + ' 台设备 · ' +
      this.alarmCount.toString() + ' 台告警 · ' + this.pendingCount.toString() + ' 条未处理';
    this.phase = SelfCheckPhase.Done;
    this.onFinished();
  }

  /** 随时取消：保留已完成的项，当前项标记为取消，整体显示检测失败。 */
  private cancel(): void {
    if (this.phase !== SelfCheckPhase.Running) {
      return;
    }
    this.stopTimer();
    this.failedAt = this.progress;
    const states: CheckState[] = [];
    for (const state of this.states) {
      states.push(state === CheckState.Checking ? CheckState.Failed : state);
    }
    this.states = states;
    this.phase = SelfCheckPhase.Failed;
  }

  private headline(): string {
    if (this.phase === SelfCheckPhase.Done) {
      return this.abnormalCount > 0 ? '自检完成，发现异常' : '自检完成';
    }
    if (this.phase === SelfCheckPhase.Failed) {
      return '检测失败';
    }
    return '正在全面检查机巢，请稍候…';
  }

  private subtitle(): string {
    if (this.phase === SelfCheckPhase.Done) {
      return this.resultText;
    }
    if (this.phase === SelfCheckPhase.Failed) {
      return '检测已取消，已完成 ' + this.failedAt.toString() + '%';
    }
    return '扫描中，已扫描 ' + this.progress.toString() + '%';
  }

  private progressColor(): string {
    if (this.phase === SelfCheckPhase.Done) {
      return this.abnormalCount > 0 ? this.scheme().danger : this.scheme().success;
    }
    if (this.phase === SelfCheckPhase.Failed) {
      // 主动取消沿用黄色警示，与「已取消」标签保持一致
      return this.scheme().warning;
    }
    return this.issueFound ? this.scheme().danger : this.scheme().accent;
  }

  private title(): string {
    if (this.phase === SelfCheckPhase.Done) {
      return '自检完成';
    }
    if (this.phase === SelfCheckPhase.Failed) {
      return '自检失败';
    }
    return '机巢安全自检';
  }

  private headerSubtitle(): string {
    if (this.phase === SelfCheckPhase.Done) {
      return this.abnormalCount > 0 ? '发现 ' + this.pendingCount.toString() + ' 条未处理告警，请及时处理' :
        '全部检查项正常';
    }
    if (this.phase === SelfCheckPhase.Failed) {
      return '检测已取消，可重新检测';
    }
    return '设备、传感器与告警全面检查';
  }

  @Builder
  private itemStatus(index: number) {
    if (index < this.states.length && this.states[index] === CheckState.Ok) {
      Row({ space: 5 }) {
        SymbolGlyph($r('sys.symbol.checkmark_circle'))
          .fontSize(13)
          .fontColor([this.scheme().success])
        Text('正常')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().success)
      }
      .alignItems(VerticalAlign.Center)
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
      .borderRadius(Dimens.RADIUS_SMALL)
      .backgroundColor(this.scheme().successSoft)
    } else if (index < this.states.length && this.states[index] === CheckState.Abnormal) {
      Row({ space: 5 }) {
        SymbolGlyph($r('sys.symbol.exclamationmark_triangle'))
          .fontSize(13)
          .fontColor([this.scheme().danger])
        Text('异常')
          .fontSize(Dimens.FONT_SMALL)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.scheme().danger)
      }
      .alignItems(VerticalAlign.Center)
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
      .borderRadius(Dimens.RADIUS_SMALL)
      .backgroundColor(this.scheme().dangerSoft)
    } else if (index < this.states.length && this.states[index] === CheckState.Checking) {
      Row({ space: 5 }) {
        LoadingProgress()
          .width(14)
          .height(14)
          .color(this.scheme().accent)
        Text('检查中…')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().accent)
      }
      .alignItems(VerticalAlign.Center)
    } else if (index < this.states.length && this.states[index] === CheckState.Failed) {
      Text('已取消')
        .fontSize(Dimens.FONT_SMALL)
        .fontColor(this.scheme().warning)
        .padding({ left: 8, right: 8, top: 3, bottom: 3 })
        .borderRadius(Dimens.RADIUS_SMALL)
        .backgroundColor(this.scheme().warningSoft)
    } else {
      Text('待检查')
        .fontSize(Dimens.FONT_SMALL)
        .fontColor(this.scheme().textDisabled)
    }
  }

  @Builder
  private itemRow(item: SelfCheckItem, index: number) {
    Row({ space: Dimens.GAP_MD }) {
      Column({ space: 3 }) {
        Text(item.title)
          .fontSize(Dimens.FONT_BODY)
          .fontColor(this.scheme().textPrimary)
        Text(item.description)
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      this.itemStatus(index)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: Dimens.GAP_XL, right: Dimens.GAP_XL, top: 10, bottom: 10 })
  }

  @Builder
  private list() {
    Column() {
      ForEach(this.items, (item: SelfCheckItem, index: number) => {
        this.itemRow(item, index)
        if (index < this.items.length - 1) {
          Divider()
            .strokeWidth(0.5)
            .color(this.scheme().divider)
            .margin({ left: Dimens.GAP_XL, right: Dimens.GAP_XL })
        }
      }, (item: SelfCheckItem, index: number) => item.title + '_' + this.states[index])
    }
    .width('100%')
  }

  @Builder
  private actions() {
    if (this.phase === SelfCheckPhase.Done) {
      Row({ space: Dimens.GAP_SM }) {
        Column() {
          AppButton({
            label: '关闭',
            kind: ButtonKind.Secondary,
            onTap: () => this.onClose()
          })
        }
        .layoutWeight(1)

        Column() {
          AppButton({
            label: '查看',
            kind: ButtonKind.Primary,
            onTap: () => this.onView()
          })
        }
        .layoutWeight(1)
      }
      .width('100%')
    } else if (this.phase === SelfCheckPhase.Failed) {
      Row({ space: Dimens.GAP_SM }) {
        Column() {
          AppButton({
            label: '关闭',
            kind: ButtonKind.Secondary,
            onTap: () => this.onClose()
          })
        }
        .layoutWeight(1)

        Column() {
          AppButton({
            label: '重新检测',
            kind: ButtonKind.Primary,
            onTap: () => this.start()
          })
        }
        .layoutWeight(1)
      }
      .width('100%')
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.scheme().scrim)

      Column() {
        // 标题栏：左上角 X 关闭 + 图标 + 标题
        Row({ space: Dimens.GAP_MD }) {
          AppIconButton({
            symbol: $r('sys.symbol.xmark'),
            buttonSize: 34,
            iconSize: 15,
            onTap: () => this.onClose()
          })

          Stack({ alignContent: Alignment.Center }) {
            SymbolGlyph($r('sys.symbol.gearshape'))
              .fontSize(Dimens.ICON_MEDIUM)
              .fontColor([this.scheme().accent])
          }
          .width(40)
          .height(40)
          .borderRadius(13)
          .backgroundColor(this.scheme().accentSoft)

          Column({ space: 3 }) {
            Text(this.title())
              .fontSize(Dimens.FONT_TITLE)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.scheme().textPrimary)
            Text(this.headerSubtitle())
              .fontSize(Dimens.FONT_CAPTION)
              .fontColor(this.scheme().textTertiary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          if (this.phase === SelfCheckPhase.Done) {
            Text(this.abnormalCount > 0 ? '发现异常' : '全部正常')
              .fontSize(Dimens.FONT_CAPTION)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.abnormalCount > 0 ? this.scheme().danger : this.scheme().success)
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
              .borderRadius(Dimens.RADIUS_PILL)
              .backgroundColor(this.abnormalCount > 0 ? this.scheme().dangerSoft : this.scheme().successSoft)
          } else if (this.phase === SelfCheckPhase.Failed) {
            Text('已取消')
              .fontSize(Dimens.FONT_CAPTION)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.scheme().warning)
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
              .borderRadius(Dimens.RADIUS_PILL)
              .backgroundColor(this.scheme().warningSoft)
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ left: Dimens.GAP_XL, right: Dimens.GAP_XL, top: Dimens.GAP_LG, bottom: Dimens.GAP_MD })

        Divider()
          .strokeWidth(0.5)
          .color(this.scheme().divider)

        // 进度区
        Column({ space: 10 }) {
          Row({ space: Dimens.GAP_SM }) {
            Column({ space: 4 }) {
              Text(this.headline())
                .fontSize(18)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.scheme().textPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(this.subtitle())
                .fontSize(Dimens.FONT_SMALL)
                .fontColor(this.scheme().textTertiary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            if (this.phase === SelfCheckPhase.Running) {
              Text('取消')
                .fontSize(Dimens.FONT_SMALL)
                .fontWeight(FontWeight.Medium)
                .fontColor(Color.White)
                .padding({ left: 16, right: 16, top: 8, bottom: 8 })
                .borderRadius(Dimens.RADIUS_PILL)
                .backgroundColor(this.scheme().statusCharging)
                .onClick(() => this.cancel())
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Stack({ alignContent: Alignment.Start }) {
            Row()
              .width('100%')
              .height(6)
              .borderRadius(3)
              .backgroundColor(this.scheme().surfaceMuted)
            Row()
              .width(this.progress.toString() + '%')
              .height(6)
              .borderRadius(3)
              .backgroundColor(this.progressColor())
          }
          .width('100%')
          .height(6)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ left: Dimens.GAP_XL, right: Dimens.GAP_XL, bottom: Dimens.GAP_MD })

        Divider()
          .strokeWidth(0.5)
          .color(this.scheme().divider)

        // 检查项列表
        Scroll() {
          this.list()
        }
        .width('100%')
        .constraintSize({ maxHeight: 430 })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .friction(Dimens.SCROLL_FRICTION)
        .flingSpeedLimit(Dimens.FLING_SPEED_LIMIT)

        if (this.phase !== SelfCheckPhase.Running) {
          Divider()
            .strokeWidth(0.5)
            .color(this.scheme().divider)
          Column() {
            this.actions()
          }
          .width('100%')
          .padding({ left: Dimens.GAP_XL, right: Dimens.GAP_XL, top: Dimens.GAP_MD, bottom: Dimens.GAP_XL })
        }
      }
      .width('92%')
      .constraintSize({ maxWidth: 680 })
      .borderRadius(24)
      .backgroundColor(this.scheme().surface)
      .border({ width: 1, color: this.scheme().border })
      .shadow({ radius: 32, color: this.scheme().shadow, offsetX: 0, offsetY: 12 })
      .clip(true)
    }
    .width('100%')
    .height('100%')
  }
}