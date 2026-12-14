import { alertTypeText, formatRelativeTime } from '../common/Formatters';
import { AlertRecord, AlertState } from '../model/Alert';
import { Nest } from '../model/Nest';
import { Dimens } from '../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';

/** 首页最新告警：展示最多三条未处理告警，点击进入告警中心。 */
@Component
export struct LatestAlertCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop alerts: AlertRecord[] = [];
  @Prop nests: Nest[] = [];
  onOpen: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private pendingCount(): number {
    let count: number = 0;
    for (const alert of this.alerts) {
      if (alert.state === AlertState.Pending) {
        count += 1;
      }
    }
    return count;
  }

  /** 最近三条未处理告警，按时间倒序。 */
  private pendingAlerts(): AlertRecord[] {
    const result: AlertRecord[] = [];
    for (const alert of this.alerts) {
      if (alert.state === AlertState.Pending) {
        result.push(alert);
      }
    }
    result.sort((left: AlertRecord, right: AlertRecord) => right.time - left.time);
    return result.slice(0, 3);
  }

  private nestNameOf(nestId: string): string {
    for (const nest of this.nests) {
      if (nest.id === nestId) {
        return nest.name;
      }
    }
    return '未知机巢';
  }

  @Builder
  private alertRow(alert: AlertRecord) {
    Row({ space: 10 }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph($r('sys.symbol.exclamationmark_triangle'))
          .fontSize(16)
          .fontColor([this.scheme().danger])
      }
      .width(34)
      .height(34)
      .borderRadius(11)
      .backgroundColor(this.scheme().dangerSoft)

      Column({ space: 3 }) {
        Text(alertTypeText(alert.type))
          .fontSize(Dimens.FONT_BODY)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.nestNameOf(alert.nestId) + ' · 待处理 · ' + formatRelativeTime(alert.time))
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(13)
        .fontColor([this.scheme().textTertiary])
    }
    .width('100%')
    .height(56)
    .onClick(() => this.onOpen())
  }

  @Builder
  private emptyRow() {
    Row({ space: 10 }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph($r('sys.symbol.checkmark_circle'))
          .fontSize(18)
          .fontColor([this.scheme().success])
      }
      .width(34)
      .height(34)
      .borderRadius(11)
      .backgroundColor(this.scheme().successSoft)

      Column({ space: 3 }) {
        Text('暂无未处理告警')
          .fontSize(Dimens.FONT_BODY)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.scheme().textPrimary)
        Text('所有告警均已处理')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Row()
          .width(4)
          .height(17)
          .borderRadius(2)
          .backgroundColor(this.scheme().statusAlarm)
        Text('最新告警')
          .fontSize(Dimens.FONT_TITLE)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
        Blank()
        Text(this.pendingCount() > 0 ? this.pendingCount().toString() + ' 条未处理' : '全部已处理')
          .fontSize(Dimens.FONT_CAPTION)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.pendingCount() > 0 ? this.scheme().danger : this.scheme().success)
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .borderRadius(Dimens.RADIUS_PILL)
          .backgroundColor(this.pendingCount() > 0 ? this.scheme().statusAlarmSoft : this.scheme().successSoft)
      }
      .width('100%')

      if (this.pendingAlerts().length === 0) {
        this.emptyRow()
      } else {
        Column({ space: 11 }) {
          ForEach(this.pendingAlerts(), (alert: AlertRecord) => {
            this.alertRow(alert)
          }, (alert: AlertRecord) => alert.id + '_' + alert.time.toString() + '_' + alert.nestId + '_' +
            alert.state.toString() + '_' + alert.read.toString() + '_' + this.themeMode)
        }
        .width('100%')
      }

      Row()
        .width('100%')
        .height(1)
        .backgroundColor(this.scheme().divider)

      Row({ space: 2 }) {
        Text('查看全部告警')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().danger)
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(11)
          .fontColor([this.scheme().danger])
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .onClick(() => this.onOpen())
    }
    .width('100%')
    .padding(Dimens.CARD_PADDING)
    .borderRadius(Dimens.HOME_CARD_RADIUS)
    .backgroundColor(this.scheme().homeGlass)
    .border({ width: 1, color: this.scheme().homeGlassBorder })
    .shadow({ radius: 16, color: this.scheme().shadow, offsetX: 0, offsetY: 6 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
  }
}