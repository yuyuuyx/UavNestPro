import { AlertLevel, AlertRecord, AlertState } from '../../model/Alert';
import { Nest } from '../../model/Nest';
import { alertTypeText, formatClock } from '../../common/Formatters';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { Dimens } from '../../theme/Dimens';
import { EmptyState } from '../../components/EmptyState';
import { PageScaffold } from '../../components/PageScaffold';

/** 时间轴按天分组。 */
class TimelineGroup {
  key: string = '';
  label: string = '';
  alerts: AlertRecord[] = [];
}

/**
 * 告警时间轴页。
 *
 * 按日期倒序分组展示告警，左侧为时间，右侧为告警卡片；点击卡片进入对应机巢详情。
 */
@Component
export struct AlertTimelinePage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop alerts: AlertRecord[] = [];
  @Prop nests: Nest[] = [];

  onBack: () => void = () => {
  };
  onOpenNest: (nestId: string) => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private nestNameOf(nestId: string): string {
    for (const nest of this.nests) {
      if (nest.id === nestId) {
        return nest.name;
      }
    }
    return nestId;
  }

  private levelColor(alert: AlertRecord): string {
    if (alert.level === AlertLevel.Critical) {
      return this.scheme().danger;
    }
    if (alert.level === AlertLevel.Warning) {
      return this.scheme().statAmberAccent;
    }
    return this.scheme().accent;
  }

  private levelBackground(alert: AlertRecord): string {
    if (alert.level === AlertLevel.Critical) {
      return this.scheme().dangerSoft;
    }
    if (alert.level === AlertLevel.Warning) {
      return this.scheme().warningSoft;
    }
    return this.scheme().accentSoft;
  }

  private levelText(alert: AlertRecord): string {
    if (alert.level === AlertLevel.Critical) {
      return '严重';
    }
    if (alert.level === AlertLevel.Warning) {
      return '警告';
    }
    return '提示';
  }

  private dayStart(time: number): number {
    const date: Date = new Date(time);
    return new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime();
  }

  private dateKey(time: number): string {
    const date: Date = new Date(time);
    return date.getFullYear().toString() + '-' + (date.getMonth() + 1).toString() + '-' +
      date.getDate().toString();
  }

  private dateLabel(time: number): string {
    const date: Date = new Date(time);
    const day: number = this.dayStart(time);
    const now: Date = new Date();
    const today: number = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
    const monthDay: string = (date.getMonth() + 1).toString() + '月' + date.getDate().toString() + '日';
    if (day === today) {
      return '今天 · ' + monthDay;
    }
    if (day === today - 86400000) {
      return '昨天 · ' + monthDay;
    }
    return monthDay;
  }

  /** 按时间倒序、按天分组。 */
  private groups(): TimelineGroup[] {
    const source: AlertRecord[] = this.alerts.slice();
    source.sort((left: AlertRecord, right: AlertRecord) => right.time - left.time);
    const groups: TimelineGroup[] = [];
    for (const alert of source) {
      const key: string = this.dateKey(alert.time);
      let group: TimelineGroup | null = groups.length > 0 ? groups[groups.length - 1] : null;
      if (group === null || group.key !== key) {
        group = new TimelineGroup();
        group.key = key;
        group.label = this.dateLabel(alert.time);
        groups.push(group);
      }
      group.alerts.push(alert);
    }
    return groups;
  }

  private handlerText(alert: AlertRecord): string {
    return alert.handledBy.length > 0 ? alert.handledBy : '系统';
  }

  @Builder
  private timelineItem(alert: AlertRecord) {
    Row({ space: 8 }) {
      Text(formatClock(alert.time))
        .width(44)
        .fontSize(10)
        .fontColor(this.scheme().textTertiary)
        .textAlign(TextAlign.End)
        .margin({ top: 12 })

      Column() {
        Row()
          .width(10)
          .height(26)
          .borderRadius(5)
          .backgroundColor(this.levelColor(alert))
          .margin({ top: 4 })
        Column()
          .width(2)
          .height(58)
          .backgroundColor(this.scheme().border)
          .margin({ top: 2 })
      }
      .width(12)
      .alignItems(HorizontalAlign.Center)

      Column({ space: 5 }) {
        Row() {
          Text('机巢' + alertTypeText(alert.type))
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.scheme().textPrimary)
            .maxLines(1)
            .layoutWeight(1)
          Text(this.levelText(alert))
            .fontSize(9)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.levelColor(alert))
            .padding({ left: 7, right: 7, top: 2, bottom: 2 })
            .borderRadius(Dimens.RADIUS_PILL)
            .backgroundColor(this.levelBackground(alert))
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Text(this.nestNameOf(alert.nestId))
          .width('100%')
          .textAlign(TextAlign.Start)
          .fontSize(11)
          .fontColor(this.scheme().textTertiary)
          .maxLines(1)

        Row({ space: 6 }) {
          Text(alert.state === AlertState.Done ? '已处理' : '待处理')
            .fontSize(9)
            .fontColor(alert.state === AlertState.Done ? this.scheme().success : this.scheme().warning)
            .padding({ left: 7, right: 7, top: 2, bottom: 2 })
            .borderRadius(Dimens.RADIUS_PILL)
            .backgroundColor(alert.state === AlertState.Done ? this.scheme().successSoft :
              this.scheme().warningSoft)
          if (alert.state === AlertState.Done) {
            Text('处理人：' + this.handlerText(alert))
              .fontSize(10)
              .fontColor(this.scheme().textTertiary)
              .maxLines(1)
              .layoutWeight(1)
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
      .layoutWeight(1)
      .padding(11)
      .margin({ bottom: 10 })
      .borderRadius(14)
      .backgroundColor(this.scheme().surface)
      .border({ width: 1, color: this.scheme().border })
      .onClick(() => this.onOpenNest(alert.nestId))
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  private pageContent() {
    Column({ space: 16 }) {
      if (this.groups().length === 0) {
        EmptyState({
          message: '暂无告警时间轴记录',
          symbol: $r('sys.symbol.bell')
        })
      } else {
        ForEach(this.groups(), (group: TimelineGroup) => {
          Column({ space: 8 }) {
            Row() {
              Text(group.label)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.scheme().textSecondary)
              Blank()
              Text(group.alerts.length.toString() + ' 条')
                .fontSize(10)
                .fontColor(this.scheme().textTertiary)
            }
            .width('100%')
            .padding({ left: 4, right: 4 })
            .alignItems(VerticalAlign.Center)

            ForEach(group.alerts, (alert: AlertRecord) => {
              this.timelineItem(alert)
            }, (alert: AlertRecord) => alert.id + '_' + alert.state.toString() + '_' + alert.handledBy)
          }
          .width('100%')
        }, (group: TimelineGroup) => group.key)
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 6, bottom: 24 })
  }

  build() {
    PageScaffold({
      pageTitle: '告警时间轴',
      pageSubtitle: this.alerts.length.toString() + ' 条',
      showBack: true,
      onBack: () => this.onBack(),
      contentBottomSpace: 24,
      content: this.pageContent.bind(this)
    })
  }
}