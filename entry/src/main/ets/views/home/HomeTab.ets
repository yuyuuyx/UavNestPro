
import { AlertRecord } from '../../model/Alert';
import { Nest, NestStatus } from '../../model/Nest';
import { HomeSummary } from '../../viewmodel/HomeSummary';
import { countByStatus, filterNests, HomeFilter } from '../../viewmodel/NestFilter';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { DeviceStatusCard } from '../../components/DeviceStatusCard';
import { EmptyState } from '../../components/EmptyState';
import { EnvOverviewCard } from '../../components/EnvOverviewCard';
import { FilterChip } from '../../components/FilterChip';
import { HomeBanner } from '../../components/HomeBanner';
import { HomeStatCard, StatTone } from '../../components/HomeStatCard';
import { LatestAlertCard } from '../../components/LatestAlertCard';
import { NestCard } from '../../components/NestCard';
import { RuntimeActivityCard } from '../../components/RuntimeActivityCard';
import { SearchField } from '../../components/SearchField';
import { SectionHeader } from '../../components/SectionHeader';
import { mediaquery } from '@kit.ArkUI';

/**
 * 首页：Banner、设备运行概况、概览统计、快捷操作、环境监测与最新告警。
 *
 * 默认首页只展示监控大屏内容；进入搜索或多选删除时，才临时展示机巢设备列表，
 * 以保证标题栏「更多」菜单里的搜索、多选删除等功能仍然可用。
 */
@Component
export struct HomeTab {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop nests: Nest[] = [];
  @Prop alerts: AlertRecord[] = [];
  @Prop selectMode: boolean = false;
  @Prop selectedIds: string[] = [];
  @Prop searchMode: boolean = false;
  @Prop query: string = '';
  @Prop canManage: boolean = false;
  /** 最近一次数据同步时间，用于「实时运行动态」。 */
  @Prop lastSyncAt: number = 0;
  /** 当前是否处于选中页签。 */
  @Prop @Watch('onActiveChanged') active: boolean = true;
  /** 本次切换是否播放卡片入场动画；滑动切换时为 false。 */
  @StorageLink('revealAnimate') animateReveal: boolean = true;
  /** 页签切换令牌，变化时触发方向性分段入场。 */
  @Prop @Watch('onRevealTokenChanged') revealToken: number = 0;
  /** 页签切换方向：1 = 从左进入，-1 = 从右进入。 */
  @Prop revealDirection: number = 1;

  onQueryChange: (value: string) => void = () => {
  };
  onCloseSearch: () => void = () => {
  };
  onAdd: () => void = () => {
  };
  onOpen: (nestId: string) => void = () => {
  };
  onToggleSelect: (nestId: string) => void = () => {
  };
  onLongPress: (nestId: string) => void = () => {
  };
  onOpenAlerts: () => void = () => {
  };
  onOpenLogs: () => void = () => {
  };
  onOpenTrend: () => void = () => {
  };
  onOpenNotice: () => void = () => {
  };
  onOpenStatFilter: (filter: HomeFilter) => void = () => {
  };

  @State private filter: HomeFilter = HomeFilter.All;
  @State private wide: boolean = false;
  /** 冷启动首页卡片自上而下的分段入场进度。 */
  @State private revealStage: number = 0;
  /** 0 = 冷启动纵向；1 = 左到右；-1 = 右到左。 */
  @State private entranceDirection: number = 0;
  /** 卡片入场完成令牌：设备概况条、环境趋势线。 */
  @State private deviceToken: number = 0;
  @State private envToken: number = 0;
  private revealTimers: number[] = [];
  private hasAppeared: boolean = false;

  private wideListener: mediaquery.MediaQueryListener = mediaquery.matchMediaSync('(min-width: 600vp)');

  aboutToAppear(): void {
    this.wide = this.wideListener.matches;
    this.wideListener.on('change', this.onWideChange);
    setTimeout(() => {
      this.wide = this.wideListener.matches;
    }, 200);
    if (this.active) {
      this.startReveal(0, 350);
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
      this.deviceToken += 1;
      this.envToken += 1;
      return;
    }
    setTimeout(() => {
      if (this.active) {
        this.startReveal(this.revealDirection, 60);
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
        this.startReveal(this.revealDirection, 60);
      }
    }, 0);
  }

  private startReveal(direction: number, initialDelay: number): void {
    for (const timer of this.revealTimers) {
      clearTimeout(timer);
    }
    this.revealTimers = [];
    this.entranceDirection = direction;
    this.revealStage = 0;
    const step: number = direction === 0 ? 120 : 80;
    for (let index = 1; index <= 6; index += 1) {
      const timer: number = setTimeout(() => {
        this.getUIContext().animateTo({ duration: 320, curve: Curve.FastOutSlowIn }, () => {
          this.revealStage = index;
        });
        if (index === 2) {
          this.revealTimers.push(setTimeout(() => {
            this.deviceToken += 1;
          }, 320));
        } else if (index === 4) {
          this.revealTimers.push(setTimeout(() => {
            this.envToken += 1;
          }, 320));
        }
      }, initialDelay + index * step);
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
    if (this.entranceDirection === 0) {
      return 0;
    }
    const visible: boolean = this.revealStage > this.revealOrder(index);
    if (visible) {
      return 0;
    }
    return this.entranceDirection > 0 ? -26 : 26;
  }

  private revealOffsetY(index: number): number {
    if (this.entranceDirection !== 0) {
      return 0;
    }
    return this.revealStage > index ? 0 : 24;
  }

  private revealScale(index: number): number {
    return this.revealStage > this.revealOrder(index) ? 1 : 0.97;
  }

  private onWideChange = (result: mediaquery.MediaQueryResult): void => {
    this.wide = result.matches;
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private summary(): HomeSummary {
    return HomeSummary.from(this.nests, this.alerts);
  }

  private visibleNests(): Nest[] {
    return filterNests(this.nests, this.filter, this.query);
  }

  private isSelected(nestId: string): boolean {
    return this.selectedIds.includes(nestId);
  }

  private readingKey(nest: Nest): string {
    const numberText: (value: number | null) => string = (value: number | null): string =>
      value === null ? '-' : value.toFixed(1);
    return numberText(nest.temperature) + ',' + numberText(nest.humidity) + ',' +
      numberText(nest.illuminance) + ',' + numberText(nest.smoke) + ',' + numberText(nest.tiltX) + ',' +
      (nest.waterLeak === null ? '-' : (nest.waterLeak ? '1' : '0')) + ',' +
      (nest.pir === null ? '-' : (nest.pir ? '1' : '0')) + ',' +
      (nest.doorMagnet === null ? '-' : (nest.doorMagnet ? '1' : '0'));
  }

  /**
   * 单张统计卡：点击进入对应状态的设备列表。
   *
   * @param filter 对应状态筛选
   * @param symbol 图标
   * @param value 数值
   * @param label 名称
   * @param tone 语义色调，卡片内部按当前主题取渐变与强调色
   */
  @Builder
  private statCard(filter: HomeFilter, symbol: Resource, value: string, label: string, tone: StatTone) {
    HomeStatCard({
      symbol: symbol,
      value: value,
      label: label,
      tone: tone,
      onTap: () => this.onOpenStatFilter(filter)
    })
  }

  @Builder
  private statRow() {
    Row({ space: Dimens.GAP_SM }) {
      this.statCard(HomeFilter.Online, $r('sys.symbol.checkmark_circle'), this.summary().online.toString(),
        '在线运行', StatTone.Green)
      this.statCard(HomeFilter.Alarm, $r('sys.symbol.exclamationmark_triangle'), this.summary().alarm.toString(),
        '告警设备', StatTone.Red)
      this.statCard(HomeFilter.Charging, $r('sys.symbol.bolt'), this.summary().charging.toString(), '充电中',
        StatTone.Amber)
      this.statCard(HomeFilter.Offline, $r('sys.symbol.wifi_slash'), this.summary().offline.toString(),
        '离线设备', StatTone.Gray)
    }
    .width('100%')
  }

  @Builder
  private stats() {
    if (this.wide) {
      this.statRow()
    } else {
      Column({ space: Dimens.GAP_SM }) {
        Row({ space: Dimens.GAP_SM }) {
          this.statCard(HomeFilter.Online, $r('sys.symbol.checkmark_circle'), this.summary().online.toString(),
            '在线运行', StatTone.Green)
          this.statCard(HomeFilter.Alarm, $r('sys.symbol.exclamationmark_triangle'),
            this.summary().alarm.toString(), '告警设备', StatTone.Red)
        }
        Row({ space: Dimens.GAP_SM }) {
          this.statCard(HomeFilter.Charging, $r('sys.symbol.bolt'), this.summary().charging.toString(),
            '充电中', StatTone.Amber)
          this.statCard(HomeFilter.Offline, $r('sys.symbol.wifi_slash'), this.summary().offline.toString(),
            '离线设备', StatTone.Gray)
        }
      }
      .width('100%')
    }
  }

  /**
   * 监控大屏内容。
   *
   * 顺序：Banner 轮播 → 设备运行概况 → 四张统计卡 → 环境数据分析 → 最新告警 → 实时运行动态。
   */
  @Builder
  private dashboard() {
    Column({ space: Dimens.HOME_SECTION_GAP }) {
      HomeBanner({
        bannerHeight: this.wide ? Dimens.HOME_BANNER_WIDE : Dimens.HOME_BANNER_NARROW,
        onLearnMore: (index: number) => this.onOpenNotice()
      })
        .opacity(this.revealOpacity(0))
        .translate({ x: this.revealOffsetX(0), y: this.revealOffsetY(0) })

      DeviceStatusCard({
        online: this.summary().online,
        alarm: this.summary().alarm,
        charging: this.summary().charging,
        offline: this.summary().offline,
        onTap: (filter: HomeFilter) => this.onOpenStatFilter(filter),
        playToken: this.deviceToken
      })
        .opacity(this.revealOpacity(1))
        .translate({ x: this.revealOffsetX(1), y: this.revealOffsetY(1) })

      Column() {
        this.stats()
      }
      .width('100%')
      .opacity(this.revealOpacity(2))
      .translate({ x: this.revealOffsetX(2), y: this.revealOffsetY(2) })

      EnvOverviewCard({
        averageTemperature: this.summary().averageTemperature,
        averageHumidity: this.summary().averageHumidity,
        averageIlluminance: this.summary().averageIlluminance,
        averageSmoke: this.summary().averageSmoke,
        onOpenTrend: () => this.onOpenTrend(),
        chartToken: this.envToken
      })
        .opacity(this.revealOpacity(3))
        .translate({ x: this.revealOffsetX(3), y: this.revealOffsetY(3) })

      LatestAlertCard({
        alerts: this.alerts,
        nests: this.nests,
        onOpen: () => this.onOpenAlerts()
      })
        .opacity(this.revealOpacity(4))
        .translate({ x: this.revealOffsetX(4), y: this.revealOffsetY(4) })

      RuntimeActivityCard({
        nests: this.nests,
        alerts: this.alerts,
        lastSyncAt: this.lastSyncAt,
        onViewAll: () => this.onOpenLogs()
      })
        .opacity(this.revealOpacity(5))
        .translate({ x: this.revealOffsetX(5), y: this.revealOffsetY(5) })
    }
    .width('100%')
  }

  /**
   * 机巢设备列表。
   *
   * 仅在搜索或多选删除时展示，默认首页不再占用列表位置。
   */
  @Builder
  private deviceList() {
    Row({ space: 18 }) {
      FilterChip({
        label: '全部',
        count: this.nests.length,
        active: this.filter === HomeFilter.All,
        onTap: () => this.filter = HomeFilter.All
      })
      FilterChip({
        label: '在线',
        count: countByStatus(this.nests, NestStatus.Online),
        active: this.filter === HomeFilter.Online,
        onTap: () => this.filter = HomeFilter.Online
      })
      FilterChip({
        label: '告警',
        count: countByStatus(this.nests, NestStatus.Alarm),
        active: this.filter === HomeFilter.Alarm,
        onTap: () => this.filter = HomeFilter.Alarm
      })
      FilterChip({
        label: '充电中',
        count: countByStatus(this.nests, NestStatus.Charging),
        active: this.filter === HomeFilter.Charging,
        onTap: () => this.filter = HomeFilter.Charging
      })
    }
    .width('100%')

    SectionHeader({
      title: this.searchMode ? '搜索结果' : '机巢设备',
      countText: '共 ' + this.visibleNests().length.toString() + ' 台',
      actionLabel: this.canManage ? '添加' : '',
      onAction: () => this.onAdd()
    })

    if (this.visibleNests().length === 0) {
      EmptyState({
        message: this.searchMode ? '没有找到匹配的机巢' : '暂无符合条件的机巢',
        symbol: $r('sys.symbol.house')
      })
    } else {
      Column({ space: 10 }) {
        ForEach(this.visibleNests(), (nest: Nest) => {
          NestCard({
            nest: nest,
            selectMode: this.selectMode,
            selected: this.isSelected(nest.id),
            onOpen: () => this.onOpen(nest.id),
            onToggleSelect: () => this.onToggleSelect(nest.id),
            onLongPress: () => this.onLongPress(nest.id)
          })
        }, (nest: Nest) => nest.id + '_' + nest.status.toString() + '_' + nest.updatedAt.toString() + '_' +
          nest.lid.toString() + '_' + nest.charging.toString() + '_' + nest.mode.toString() +
          '_' + this.readingKey(nest) + '_' +
          (this.isSelected(nest.id) ? '_selected' : ''))
      }
      .width('100%')
    }

    Text(this.selectMode ? '点击卡片选择，右上角垃圾桶删除' : '长按卡片可删除 · 点击查看详情')
      .width('100%')
      .textAlign(TextAlign.Center)
      .fontSize(Dimens.FONT_CAPTION)
      .fontColor(this.scheme().textTertiary)
      .margin({ top: Dimens.GAP_LG })
  }

  build() {
    Column({ space: Dimens.GAP_MD }) {
      if (!this.selectMode && !this.searchMode) {
        this.dashboard()
      }

      if (this.searchMode) {
        Row({ space: Dimens.GAP_SM }) {
          SearchField({
            value: this.query,
            placeholder: '搜索机巢名称、编号或地址',
            autoFocus: true,
            onValueChange: (value: string) => this.onQueryChange(value)
          })
            .layoutWeight(1)
          Text('取消')
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().accent)
            .onClick(() => this.onCloseSearch())
        }
        .width('100%')
      }

      if (this.selectMode || this.searchMode) {
        this.deviceList()
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: 8 })
    .linearGradient({
      angle: 180,
      colors: [[this.scheme().homeBackgroundTop, 0.0], [this.scheme().homeBackgroundBottom, 1.0]]
    })
  }
}