import { AlertRecord } from '../../model/Alert';
import { Nest, NestStatus } from '../../model/Nest';
import { HomeSummary } from '../../viewmodel/HomeSummary';
import { countByStatus, filterNests, HomeFilter } from '../../viewmodel/NestFilter';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { EmptyState } from '../../components/EmptyState';
import { EnvOverviewCard } from '../../components/EnvOverviewCard';
import { FeaturedNestCard } from '../../components/FeaturedNestCard';
import { FilterChip } from '../../components/FilterChip';
import { HomeBanner } from '../../components/HomeBanner';
import { HomeStatCard } from '../../components/HomeStatCard';
import { NestCard } from '../../components/NestCard';
import { QuickActionButton } from '../../components/QuickActionButton';
import { SearchField } from '../../components/SearchField';
import { SectionHeader } from '../../components/SectionHeader';
import { mediaquery } from '@kit.ArkUI';

/** 首页：Banner、概览统计、环境与重点机巢、设备列表。 */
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
  onSelfCheck: () => void = () => {
  };
  onRefresh: () => void = () => {
  };
  onViewAll: () => void = () => {
  };

  @State private filter: HomeFilter = HomeFilter.All;
  @State private wide: boolean = false;

  private wideListener: mediaquery.MediaQueryListener = mediaquery.matchMediaSync('(min-width: 600vp)');

  aboutToAppear(): void {
    this.wide = this.wideListener.matches;
    this.wideListener.on('change', this.onWideChange);
    setTimeout(() => {
      this.wide = this.wideListener.matches;
    }, 200);
  }

  aboutToDisappear(): void {
    this.wideListener.off('change', this.onWideChange);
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

  /** 重点机巢：告警优先，其次在线，最后取第一台。 */
  private featured(): Nest | null {
    if (this.nests.length === 0) {
      return null;
    }
    for (const nest of this.nests) {
      if (nest.status === NestStatus.Alarm) {
        return nest;
      }
    }
    for (const nest of this.nests) {
      if (nest.status === NestStatus.Online) {
        return nest;
      }
    }
    return this.nests[0];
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

  @Builder
  private statRow() {
    Row({ space: Dimens.GAP_SM }) {
      HomeStatCard({
        symbol: $r('sys.symbol.house'),
        value: this.summary().total.toString(),
        label: '设备总数',
        accent: '#2563EB',
        gradientStart: this.scheme().statBlueStart,
        gradientEnd: this.scheme().statBlueEnd
      })
      HomeStatCard({
        symbol: $r('sys.symbol.checkmark_circle'),
        value: this.summary().online.toString(),
        label: '在线运行',
        accent: '#16A34A',
        gradientStart: this.scheme().statGreenStart,
        gradientEnd: this.scheme().statGreenEnd
      })
      HomeStatCard({
        symbol: $r('sys.symbol.exclamationmark_triangle'),
        value: this.summary().alarm.toString(),
        label: '告警设备',
        accent: '#EF4444',
        gradientStart: this.scheme().statRedStart,
        gradientEnd: this.scheme().statRedEnd
      })
      HomeStatCard({
        symbol: $r('sys.symbol.bolt'),
        value: this.summary().charging.toString(),
        label: '充电中',
        accent: '#F59E0B',
        gradientStart: this.scheme().statAmberStart,
        gradientEnd: this.scheme().statAmberEnd
      })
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
          HomeStatCard({
            symbol: $r('sys.symbol.house'),
            value: this.summary().total.toString(),
            label: '设备总数',
            accent: '#2563EB',
            gradientStart: this.scheme().statBlueStart,
            gradientEnd: this.scheme().statBlueEnd
          })
          HomeStatCard({
            symbol: $r('sys.symbol.checkmark_circle'),
            value: this.summary().online.toString(),
            label: '在线运行',
            accent: '#16A34A',
            gradientStart: this.scheme().statGreenStart,
            gradientEnd: this.scheme().statGreenEnd
          })
        }
        Row({ space: Dimens.GAP_SM }) {
          HomeStatCard({
            symbol: $r('sys.symbol.exclamationmark_triangle'),
            value: this.summary().alarm.toString(),
            label: '告警设备',
            accent: '#EF4444',
            gradientStart: this.scheme().statRedStart,
            gradientEnd: this.scheme().statRedEnd
          })
          HomeStatCard({
            symbol: $r('sys.symbol.bolt'),
            value: this.summary().charging.toString(),
            label: '充电中',
            accent: '#F59E0B',
            gradientStart: this.scheme().statAmberStart,
            gradientEnd: this.scheme().statAmberEnd
          })
        }
      }
      .width('100%')
    }
  }

  @Builder
  private hero() {
    Column({ space: Dimens.HOME_SECTION_GAP }) {
      HomeBanner({
        bannerHeight: this.wide ? Dimens.HOME_BANNER_WIDE : Dimens.HOME_BANNER_NARROW,
        onLearnMore: (index: number) => {
          const nest: Nest | null = this.featured();
          if (nest !== null) {
            this.onOpen(nest.id);
          }
        }
      })

      this.stats()

      Row({ space: Dimens.GAP_SM }) {
        QuickActionButton({
          symbol: $r('sys.symbol.checkmark_circle'),
          label: '一键自检',
          primary: true,
          onTap: () => this.onSelfCheck()
        })
        QuickActionButton({
          symbol: $r('sys.symbol.arrow_clockwise'),
          label: '刷新状态',
          onTap: () => this.onRefresh()
        })
      }
      .width('100%')

      if (this.wide) {
        Row({ space: Dimens.HOME_SECTION_GAP }) {
          EnvOverviewCard({
            nests: this.nests,
            averageTemperature: this.summary().averageTemperature,
            averageHumidity: this.summary().averageHumidity,
            averageIlluminance: this.summary().averageIlluminance,
            onDetail: () => {
              const nest: Nest | null = this.featured();
              if (nest !== null) {
                this.onOpen(nest.id);
              }
            }
          })
            .layoutWeight(3)

          FeaturedNestCard({
            nest: this.featured() ?? new Nest(),
            onOpen: () => {
              const nest: Nest | null = this.featured();
              if (nest !== null) {
                this.onOpen(nest.id);
              }
            },
            onViewAll: () => this.onViewAll()
          })
            .layoutWeight(2)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
      } else {
        EnvOverviewCard({
          nests: this.nests,
          averageTemperature: this.summary().averageTemperature,
          averageHumidity: this.summary().averageHumidity,
          averageIlluminance: this.summary().averageIlluminance,
          onDetail: () => {
            const nest: Nest | null = this.featured();
            if (nest !== null) {
              this.onOpen(nest.id);
            }
          }
        })
        FeaturedNestCard({
          nest: this.featured() ?? new Nest(),
          onOpen: () => {
            const nest: Nest | null = this.featured();
            if (nest !== null) {
              this.onOpen(nest.id);
            }
          },
          onViewAll: () => this.onViewAll()
        })
      }

    }
    .width('100%')
  }

  build() {
    Column({ space: Dimens.GAP_MD }) {
      if (!this.selectMode && !this.searchMode) {
        this.hero()
      }

      if (this.searchMode) {
        Row({ space: Dimens.GAP_SM }) {
          SearchField({
            value: this.query,
            placeholder: '搜索机巢名称、编号或地址',
            onValueChange: (value: string) => this.onQueryChange(value)
          })
          Text('取消')
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().accent)
            .onClick(() => this.onCloseSearch())
        }
        .width('100%')
      }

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
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: 8 })
    .linearGradient({
      angle: 180,
      colors: [[this.scheme().homeBackgroundTop, 0.0], [this.scheme().homeBackgroundBottom, 1.0]]
    })
  }
}