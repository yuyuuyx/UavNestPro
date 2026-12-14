import { AlertLevel, AlertRecord, AlertState } from '../../model/Alert';
import { AppRepository } from '../../data/AppRepository';
import { AlertScope, AlertStats, AlertTypeSlice, todayStartTime } from '../../viewmodel/AlertStats';
import { alertTypeText, formatClock } from '../../common/Formatters';
import { AlertTrendChart } from '../../components/AlertTrendChart';
import { AlertTypeDonut } from '../../components/AlertTypeDonut';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { Dimens } from '../../theme/Dimens';
import { mediaquery } from '@kit.ArkUI';

/**
 * 告警中心概览。
 *
 * 只展示统计与趋势：四张统计卡分别进入独立的告警记录页；
 * 记录列表、筛选与处理不在本页展开。
 */
@Component
export struct AlertsTab {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageLink('alertRevision') @Watch('onAlertRevisionChanged') alertRevision: number = 0;
  onOpenRecords: (scope: AlertScope) => void = () => {
  };
  /** 打开告警时间轴页面。 */
  onOpenTimeline: () => void = () => {
  };
  /** 当前是否处于选中页签。 */
  @Prop @Watch('onActiveChanged') active: boolean = false;
  /** 本次切换是否播放卡片入场动画；滑动切换时为 false。 */
  @StorageLink('revealAnimate') animateReveal: boolean = true;
  /** 页签切换令牌，变化时触发方向性分段入场。 */
  @Prop @Watch('onRevealTokenChanged') revealToken: number = 0;
  /** 页签切换方向：1 = 从左进入，-1 = 从右进入。 */
  @Prop revealDirection: number = 1;
  @State private wide: boolean = false;
  @State private revealStage: number = 0;
  @State private entranceDirection: number = 1;
  /** 卡片入场完成令牌：趋势图、环形图。 */
  @State private trendToken: number = 0;
  @State private donutToken: number = 0;
  /** 趋势图时间范围（7 / 14 / 30 天）。 */
  @State private trendDays: number = 7;
  @State private trendValues: number[] = [];
  @State private trendLabels: string[] = [];
  private allAlerts: AlertRecord[] = [];
  private revealTimers: number[] = [];
  private hasAppeared: boolean = false;
  @State private statsSnapshot: AlertStats = new AlertStats();
  @State private recentAlerts: AlertRecord[] = [];
  @State private uptimeText: string = '';
  private wideListener: mediaquery.MediaQueryListener = mediaquery.matchMediaSync('(min-width: 600vp)');
  private pollTimer: number = -1;
  private lastSignature: string = '';

  aboutToAppear(): void {
    this.wide = this.wideListener.matches;
    this.wideListener.on('change', this.onWideChange);
    setTimeout(() => {
      this.wide = this.wideListener.matches;
    }, 200);
    this.refreshStats();
    this.updateUptime();
    // 记录页处理 / 删除告警后，概览直接按仓库快照校准，避免停留在旧数字。
    // 轮询常驻：页签被 HDS 缓存时不会再走 aboutToAppear，因此这里不在 disappear 中停止。
    this.pollTimer = setInterval(() => {
      this.updateUptime();
      if (this.signature() !== this.lastSignature) {
        this.refreshStats();
      }
    }, 600);
    if (this.active) {
      this.startReveal(this.revealDirection, 0);
    }
    this.hasAppeared = true;
  }

  private onActiveChanged(): void {
    if (!this.active) {
      this.cancelReveal();
      this.revealStage = 6;
      return;
    }
    if (!this.hasAppeared) {
      return;
    }
    if (!this.animateReveal) {
      this.cancelReveal();
      this.revealStage = 6;
      this.trendToken += 1;
      this.donutToken += 1;
      return;
    }
    setTimeout(() => {
      if (this.active) {
        this.startReveal(this.revealDirection, 40);
      }
    }, 0);
  }

  private cancelReveal(): void {
    for (const timer of this.revealTimers) {
      clearTimeout(timer);
    }
    this.revealTimers = [];
  }

  aboutToDisappear(): void {
    this.wideListener.off('change', this.onWideChange);
    for (const timer of this.revealTimers) {
      clearTimeout(timer);
    }
    this.revealTimers = [];
  }

  private onRevealTokenChanged(): void {
    if (!this.active) {
      return;
    }
    setTimeout(() => {
      if (this.active) {
        this.startReveal(this.revealDirection, 40);
      }
    }, 0);
  }

  private startReveal(direction: number, delay: number): void {
    for (const timer of this.revealTimers) {
      clearTimeout(timer);
    }
    this.revealTimers = [];
    this.entranceDirection = direction;
    this.revealStage = 0;
    for (let index = 1; index <= 6; index += 1) {
      const timer: number = setTimeout(() => {
        this.getUIContext().animateTo({ duration: 300, curve: Curve.FastOutSlowIn }, () => {
          this.revealStage = index;
        });
        if (index === 5) {
          this.revealTimers.push(setTimeout(() => {
            this.trendToken += 1;
          }, 300));
        } else if (index === 6) {
          this.revealTimers.push(setTimeout(() => {
            this.donutToken += 1;
          }, 300));
        }
      }, delay + index * 80);
      this.revealTimers.push(timer);
    }
  }

  private revealOrder(index: number): number {
    return index;
  }

  private revealOpacity(index: number): number {
    return this.revealStage > this.revealOrder(index) ? 1 : 0;
  }

  private revealOffsetX(index: number): number {
    if (this.entranceDirection === 0 || this.revealStage > this.revealOrder(index)) {
      return 0;
    }
    return this.entranceDirection > 0 ? -26 : 26;
  }

  private revealOffsetY(index: number): number {
    if (this.entranceDirection !== 0) {
      return 0;
    }
    return this.revealStage > this.revealOrder(index) ? 0 : 24;
  }

  private revealScale(index: number): number {
    return this.revealStage > this.revealOrder(index) ? 1 : 0.97;
  }

  private onWideChange = (result: mediaquery.MediaQueryResult): void => {
    this.wide = result.matches;
  };

  private padTime(value: number): string {
    return value < 10 ? '0' + value.toString() : value.toString();
  }

  /** 刷新“系统已安全运行”计时。 */
  private updateUptime(): void {
    const start: number = AppRepository.getInstance().getSafeStartTime();
    const total: number = Math.max(0, Math.floor((Date.now() - start) / 1000));
    const days: number = Math.floor(total / 86400);
    const hours: number = Math.floor((total % 86400) / 3600);
    const minutes: number = Math.floor((total % 3600) / 60);
    const seconds: number = total % 60;
    const text: string = days.toString() + '天' + this.padTime(hours) + '时' +
      this.padTime(minutes) + '分' + this.padTime(seconds) + '秒';
    if (text !== this.uptimeText) {
      this.uptimeText = text;
    }
  }

  /** 仓库告警发生变化时立即刷新四张统计卡。 */
  private onAlertRevisionChanged(): void {
    this.refreshStats();
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private sliceColor(index: number): string {
    if (index === 0) {
      return this.scheme().danger;
    }
    if (index === 1) {
      return this.scheme().statAmberAccent;
    }
    if (index === 2) {
      return this.scheme().accent;
    }
    if (index === 3) {
      return this.scheme().textTertiary;
    }
    return this.scheme().success;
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

  private toneAccent(tone: number): string {
    if (tone === 1) {
      return this.scheme().danger;
    }
    if (tone === 2) {
      return this.scheme().statAmberAccent;
    }
    if (tone === 3) {
      return this.scheme().success;
    }
    return this.scheme().accent;
  }

  private toneStart(tone: number): string {
    if (tone === 1) {
      return this.scheme().statRedStart;
    }
    if (tone === 2) {
      return this.scheme().statAmberStart;
    }
    if (tone === 3) {
      return this.scheme().statGreenStart;
    }
    return this.scheme().statBlueStart;
  }

  private toneEnd(tone: number): string {
    if (tone === 1) {
      return this.scheme().statRedEnd;
    }
    if (tone === 2) {
      return this.scheme().statAmberEnd;
    }
    if (tone === 3) {
      return this.scheme().statGreenEnd;
    }
    return this.scheme().statBlueEnd;
  }

  private peakOf(stats: AlertStats): string {
    let peakIndex: number = 0;
    for (let index = 1; index < stats.weekValues.length; index++) {
      if (stats.weekValues[index] > stats.weekValues[peakIndex]) {
        peakIndex = index;
      }
    }
    return stats.weekLabels[peakIndex] + ' · ' + stats.weekValues[peakIndex].toString() + ' 条';
  }

  /**
   * 最近 7 天整体趋势：后半段与前半段告警量比较。
   *
   * @param stats 概览统计
   * @returns 整体上升 / 整体下降 / 整体平稳
   */
  private trendText(stats: AlertStats): string {
    let firstHalf: number = 0;
    let secondHalf: number = 0;
    const count: number = stats.weekValues.length;
    for (let index = 0; index < 3 && index < count; index++) {
      firstHalf += stats.weekValues[index];
    }
    for (let index = count - 3; index < count; index++) {
      if (index >= 0) {
        secondHalf += stats.weekValues[index];
      }
    }
    if (secondHalf > firstHalf) {
      return '整体上升';
    }
    if (secondHalf < firstHalf) {
      return '整体下降';
    }
    return '整体平稳';
  }

  private refreshStats(): void {
    const alerts: AlertRecord[] = AppRepository.getInstance().listAlerts();
    this.statsSnapshot = AlertStats.from(alerts);
    this.recentAlerts = alerts.slice(0, 5);
    this.allAlerts = alerts;
    this.applyTrendRange();
    this.lastSignature = this.signature();
  }

  private setTrendDays(days: number): void {
    if (this.trendDays === days) {
      return;
    }
    this.trendDays = days;
    this.applyTrendRange();
    this.trendToken += 1;
  }

  /**
   * 按当前时间范围生成趋势序列：7 天按日、14 天按 2 天、30 天按 5 天聚合。
   */
  private applyTrendRange(): void {
    const dayMs: number = 24 * 60 * 60 * 1000;
    const days: number = this.trendDays;
    const bucketDays: number = days === 30 ? 5 : (days === 14 ? 2 : 1);
    const count: number = Math.round(days / bucketDays);
    const values: number[] = [];
    const labels: string[] = [];
    const endBase: number = todayStartTime() + dayMs;
    for (let index = 0; index < count; index++) {
      const start: number = endBase - days * dayMs + index * bucketDays * dayMs;
      const end: number = start + bucketDays * dayMs;
      let total: number = 0;
      for (const alert of this.allAlerts) {
        if (alert.time >= start && alert.time < end) {
          total += 1;
        }
      }
      values.push(total);
      const date: Date = new Date(start);
      if (days === 7) {
        const weekdays: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
        labels.push(weekdays[date.getDay()]);
      } else {
        labels.push((date.getMonth() + 1).toString() + '/' + date.getDate().toString());
      }
    }
    this.trendValues = values;
    this.trendLabels = labels;
  }

  private peakOfSeries(): string {
    if (this.trendValues.length === 0) {
      return '--';
    }
    let peak: number = 0;
    for (let index = 1; index < this.trendValues.length; index++) {
      if (this.trendValues[index] > this.trendValues[peak]) {
        peak = index;
      }
    }
    return this.trendLabels[peak] + ' · ' + this.trendValues[peak].toString() + ' 条';
  }

  private trendOfSeries(): string {
    if (this.trendValues.length < 2) {
      return '整体平稳';
    }
    const half: number = Math.floor(this.trendValues.length / 2);
    let first: number = 0;
    let second: number = 0;
    for (let index = 0; index < half; index++) {
      first += this.trendValues[index];
    }
    for (let index = this.trendValues.length - half; index < this.trendValues.length; index++) {
      second += this.trendValues[index];
    }
    if (second > first) {
      return '整体上升';
    }
    if (second < first) {
      return '整体下降';
    }
    return '整体平稳';
  }

  /**
   * 告警数据指纹：数量 / 未处理 / 已处理发生变化时触发概览刷新。
   *
   * @returns 指纹字符串
   */
  private signature(): string {
    const alerts: AlertRecord[] = AppRepository.getInstance().listAlerts();
    let pending: number = 0;
    for (const alert of alerts) {
      if (alert.state === AlertState.Pending) {
        pending += 1;
      }
    }
    const latest: number = alerts.length > 0 ? alerts[0].time : 0;
    return alerts.length.toString() + '|' + pending.toString() + '|' + latest.toString();
  }

  @Builder
  private statCard(label: string, value: number, hint: string, tone: number, symbol: Resource,
    scope: AlertScope) {
    Column({ space: 6 }) {
      Row() {
        Text(label)
          .fontSize(Dimens.FONT_SMALL)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.scheme().textSecondary)
        Blank()
        Stack({ alignContent: Alignment.Center }) {
          SymbolGlyph(symbol)
            .fontSize(16)
            .fontColor([this.toneAccent(tone)])
        }
        .width(30)
        .height(30)
        .borderRadius(10)
        .backgroundColor(this.scheme().homeChip)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text(value.toString())
        .fontSize(30)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.toneAccent(tone))
        .maxLines(1)
    }
    .width('100%')
    .layoutWeight(1)
    .height(100)
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .accessibilityText(label + '，' + value.toString() + '，' + hint)
    .borderRadius(Dimens.CARD_RADIUS)
    .linearGradient({
      angle: 135,
      colors: [[this.toneStart(tone), 0.0], [this.toneEnd(tone), 1.0]]
    })
    .border({ width: 1, color: this.scheme().homeGlassBorder })
    .shadow({ radius: 14, color: this.scheme().shadow, offsetX: 0, offsetY: 5 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
    .onClick(() => this.onOpenRecords(scope))
  }

  @Builder
  private statsCards(stats: AlertStats) {
    if (this.wide) {
      Row({ space: 10 }) {
        this.statCard('今日告警', stats.todayCount, '今日新增记录', 0, $r('sys.symbol.bell'), AlertScope.Today)
        this.statCard('严重告警', stats.criticalCount, '需要优先处理', 1,
          $r('sys.symbol.exclamationmark_triangle'), AlertScope.Critical)
        this.statCard('待处理', stats.pendingCount, '等待人员确认', 2,
          $r('sys.symbol.arrow_clockwise'), AlertScope.Pending)
        this.statCard('已处理', stats.doneCount, '已完成处置', 3,
          $r('sys.symbol.checkmark_circle'), AlertScope.Done)
      }
      .width('100%')
    } else {
      Column({ space: 10 }) {
        Row({ space: 10 }) {
          this.statCard('今日告警', stats.todayCount, '今日新增记录', 0, $r('sys.symbol.bell'),
            AlertScope.Today)
          this.statCard('严重告警', stats.criticalCount, '需要优先处理', 1,
            $r('sys.symbol.exclamationmark_triangle'), AlertScope.Critical)
        }
        .width('100%')

        Row({ space: 10 }) {
          this.statCard('待处理', stats.pendingCount, '等待人员确认', 2,
            $r('sys.symbol.arrow_clockwise'), AlertScope.Pending)
          this.statCard('已处理', stats.doneCount, '已完成处置', 3,
            $r('sys.symbol.checkmark_circle'), AlertScope.Done)
        }
        .width('100%')
      }
      .width('100%')
    }
  }

  @Builder
  private safeRunRow() {
    Row({ space: 8 }) {
      Row()
        .width(8)
        .height(8)
        .borderRadius(4)
        .backgroundColor(this.scheme().success)
        .shadow({ radius: 6, color: this.scheme().success, offsetX: 0, offsetY: 0 })
      Text('已安全运行')
        .fontSize(13)
        .fontColor(this.scheme().textSecondary)
      Text(this.uptimeText)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().success)
        .maxLines(1)
    }
    .width('100%')
    .padding({ left: 4, right: 4, top: 4, bottom: 4 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private typeQuickCard(stats: AlertStats) {
    Column({ space: 8 }) {
      Row() {
        Text('告警类型')
          .fontSize(Dimens.FONT_TITLE)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
        Blank()
        Text('本周')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Column() {
        ForEach(stats.typeSlices, (slice: AlertTypeSlice, index: number) => {
          Row({ space: 6 }) {
            Row()
              .width(7)
              .height(7)
              .borderRadius(4)
              .backgroundColor(this.sliceColor(index))
            Text(slice.label)
              .fontSize(10)
              .fontColor(this.scheme().textSecondary)
              .maxLines(1)
              .layoutWeight(1)
            Text(slice.count.toString() + ' · ' +
              (stats.totalCount === 0 ? 0 : Math.round(slice.count * 100 / stats.totalCount)).toString() + '%')
              .width(58)
              .textAlign(TextAlign.End)
              .fontSize(9)
              .fontColor(this.scheme().textTertiary)
              .maxLines(1)
          }
          .width('100%')
          .height(22)
          .alignItems(VerticalAlign.Center)
        }, (slice: AlertTypeSlice, index: number) => index.toString() + '_' + slice.count.toString())
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.SpaceEvenly)
    }
    .layoutWeight(1)
    .height(210)
    .padding(12)
    .alignItems(HorizontalAlign.Start)
    .borderRadius(Dimens.CARD_RADIUS)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 10, color: this.scheme().shadow, offsetX: 0, offsetY: 3 })
  }

  @Builder
  private timelinePreviewCard() {
    Column({ space: 8 }) {
      Row() {
        Column({ space: 2 }) {
          Text('时间轴')
            .fontSize(Dimens.FONT_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(13)
          .fontColor([this.scheme().textTertiary])
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.recentAlerts.length === 0) {
        Text('暂无告警事件')
          .fontSize(10)
          .fontColor(this.scheme().textTertiary)
      } else {
        Stack({ alignContent: Alignment.TopStart }) {
          // 一条贯穿所有记录的轴线，避免分段绘制出现断点
          Column()
            .width(1.5)
            .height(this.recentAlerts.length * 28 - 14)
            .backgroundColor(this.scheme().border)
            .margin({ left: 50, top: 14 })

          Column({ space: 0 }) {
            ForEach(this.recentAlerts, (alert: AlertRecord) => {
              Row({ space: 5 }) {
                Text(formatClock(alert.time))
                  .width(42)
                  .fontSize(9)
                  .fontColor(this.scheme().textTertiary)
                  .maxLines(1)
                Column() {
                  Row()
                    .width(6)
                    .height(12)
                    .borderRadius(3)
                    .backgroundColor(this.levelColor(alert))
                }
                .width(7)
                .alignItems(HorizontalAlign.Center)

                Text(alertTypeText(alert.type))
                  .fontSize(10)
                  .fontColor(this.scheme().textSecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
              }
              .width('100%')
              .height(28)
              .alignItems(VerticalAlign.Center)
            }, (alert: AlertRecord) => alert.id + '_' + alert.state.toString())
          }
          .width('100%')
        }
        .width('100%')
        .height(this.recentAlerts.length * 28)
      }
    }
    .layoutWeight(1)
    .height(210)
    .padding(12)
    .alignItems(HorizontalAlign.Start)
    .borderRadius(Dimens.CARD_RADIUS)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 10, color: this.scheme().shadow, offsetX: 0, offsetY: 3 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.975 })
    .onClick(() => this.onOpenTimeline())
  }

  @Builder
  private quickRow(stats: AlertStats) {
    Row({ space: 10 }) {
      this.typeQuickCard(stats)
      this.timelinePreviewCard()
    }
    .width('100%')
    .height(210)
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  private trendCard(stats: AlertStats) {
    Column({ space: 8 }) {
      Row() {
        Column({ space: 3 }) {
          Text('告警趋势')
            .fontSize(Dimens.FONT_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Row({ space: 5 }) {
          Text('近 ' + this.trendDays.toString() + ' 天')
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textSecondary)
          Text('▾')
            .fontSize(10)
            .fontColor(this.scheme().textTertiary)
        }
        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
        .borderRadius(Dimens.RADIUS_SMALL)
        .backgroundColor(this.scheme().surfaceMuted)
        .border({ width: 1, color: this.scheme().border })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
        .bindMenu([
          {
            value: '近 7 天',
            action: () => this.setTrendDays(7)
          },
          {
            value: '近 14 天',
            action: () => this.setTrendDays(14)
          },
          {
            value: '近 30 天',
            action: () => this.setTrendDays(30)
          }
        ], {
          placement: Placement.BottomRight,
          enableArrow: false
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      AlertTrendChart({
        values: this.trendValues,
        labels: this.trendLabels,
        color: this.scheme().accent,
        chartHeight: 176,
        playToken: this.trendToken
      })

      Row({ space: 12 }) {
        Row({ space: 4 }) {
          Row()
            .width(7)
            .height(7)
            .borderRadius(4)
            .backgroundColor(this.scheme().accent)
          Text('告警总量')
            .fontSize(9)
            .fontColor(this.scheme().textTertiary)
        }
        .alignItems(VerticalAlign.Center)

        Blank()

        Text('峰值 ' + this.peakOfSeries())
          .fontSize(9)
          .fontColor(this.scheme().textTertiary)

        Blank()

        Text('趋势 ' + this.trendOfSeries())
          .fontSize(9)
          .fontColor(this.scheme().textTertiary)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding(Dimens.CARD_PADDING)
    .borderRadius(Dimens.CARD_RADIUS)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 12, color: this.scheme().shadow, offsetX: 0, offsetY: 4 })
  }

  @Builder
  private distributionCard(stats: AlertStats) {
    Column({ space: 12 }) {
      Row() {
        Column({ space: 3 }) {
          Text('告警类型分布')
            .fontSize(Dimens.FONT_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text('本周')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      AlertTypeDonut({
        slices: stats.typeSlices,
        total: stats.totalCount,
        playToken: this.donutToken
      })
    }
    .width('100%')
    .height(440)
    .padding(Dimens.CARD_PADDING)
    .alignItems(HorizontalAlign.Start)
    .borderRadius(Dimens.CARD_RADIUS)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 12, color: this.scheme().shadow, offsetX: 0, offsetY: 4 })
  }

  @Builder
  private analysis(stats: AlertStats) {
    Column({ space: 10 }) {
      this.quickRow(stats)
      this.trendCard(stats)
      this.distributionCard(stats)
    }
    .width('100%')
  }

  build() {
    Column({ space: 12 }) {
      Column() {
        this.safeRunRow()
      }
      .width('100%')
      .opacity(this.revealOpacity(0))
      .translate({ x: this.revealOffsetX(0), y: this.revealOffsetY(0) })

      Column() {
        this.statsCards(this.statsSnapshot)
      }
      .width('100%')
      .opacity(this.revealOpacity(1))
      .translate({ x: this.revealOffsetX(1), y: this.revealOffsetY(1) })

      Text('告警分析')
        .width('100%')
        .fontSize(Dimens.FONT_TITLE)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
        .margin({ top: Dimens.GAP_SM })
        .opacity(this.revealOpacity(2))
        .translate({ x: this.revealOffsetX(2), y: this.revealOffsetY(2) })

      Column() {
        this.quickRow(this.statsSnapshot)
      }
      .width('100%')
      .opacity(this.revealOpacity(3))
      .translate({ x: this.revealOffsetX(3), y: this.revealOffsetY(3) })

      Column() {
        this.trendCard(this.statsSnapshot)
      }
      .width('100%')
      .opacity(this.revealOpacity(4))
      .translate({ x: this.revealOffsetX(4), y: this.revealOffsetY(4) })

      Column() {
        this.distributionCard(this.statsSnapshot)
      }
      .width('100%')
      .opacity(this.revealOpacity(5))
      .translate({ x: this.revealOffsetX(5), y: this.revealOffsetY(5) })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ bottom: 130 })
  }
}